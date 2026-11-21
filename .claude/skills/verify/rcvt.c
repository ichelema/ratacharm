// rcvt: runs a command on a pty, acts as its terminal with libghostty-vt 1.x and drives it
// like a user (keys, mouse, paste, resize, signals), printing the screen.
//
// Usage: rcvt [-c COLS] [-r ROWS] [-t SECONDS] [-w SECONDS] [-m] [-i SCRIPT] -- command [args...]
//   -c, -r  terminal size (default 80x24)
//   -t      total time limit (default 30): then SIGKILL to the command's process group
//   -w      timeout of each `wait` action (default 10)
//   -m      mute terminal: answers no query (DA1, cursor position, ...)
//   -i FILE script of actions, one per line, run in order once the command has started.
//           Blank lines and lines starting with # are ignored. The whole script is parsed
//           before the command starts: an error is `rcvt: FILE:LINE: message` and exit 2.
//           Output keeps flowing into the terminal (and query replies back) during actions.
//           When the script ends rcvt runs until the command exits or the time limit hits.
//
// Actions (TEXT is the rest of the line after one space; it accepts the escapes \\ \n \r \t
// \e \xHH, everything else is literal UTF-8):
//   wait TEXT          feed output until the screen text (as the snapshot shows it) contains
//                      TEXT; on timeout (-w) print a `wait failed: TEXT` snapshot and skip
//                      the rest of the script
//   idle MS            feed output until nothing arrives for MS milliseconds
//   sleep MS           feed output for MS milliseconds
//   key SPEC [N]       press and release N times (default 1) through the key encoder.
//                      SPEC is [ctrl+][alt+][shift+][super+]NAME, NAME is one character or
//                      enter tab backspace escape|esc space up down left right home end
//                      page_up page_down insert delete f1..f12
//   send TEXT          write TEXT's bytes to the pty as they are
//   paste TEXT         paste TEXT (bracketed when the app enabled mode 2004)
//   click X Y [BTN]    mouse press + release on cell (X, Y), 0-based; BTN left|middle|right
//   press X Y [BTN]    mouse press only
//   release X Y [BTN]  mouse release only
//   move X Y           mouse motion (a drag while a button is pressed)
//   drag X1 Y1 X2 Y2 [BTN]   press at 1, motion to 2, release at 2
//   scroll up|down X Y [N]   mouse wheel N times (default 1)
//   resize COLS ROWS   TIOCSWINSZ on the pty + resize the terminal
//   signal NAME        kill the command with SIGNAME (TERM INT HUP QUIT KILL CONT STOP TSTP
//                      WINCH USR1 USR2 ALRM ABRT)
//   hangup             close the pty master, like a closed terminal window; later input
//                      actions are skipped with a note on stderr
//   snapshot LABEL     drain output until 200 ms of quiet, then print a snapshot
//   cell X Y           print the text and style (as stored) of cell (X, Y)
// Keys and mouse go through libghostty-vt's encoders configured from the terminal state, so
// the bytes are those Ghostty would send for the modes the app enabled (no mouse bytes when
// mouse tracking is off, \eOA vs \e[A with DECCKM, ...).
//
// Output: "=== pid N", a "=== snapshot LABEL" for every snapshot action and a final one
// (`end` or `time limit`), then "=== exit ...". A snapshot has the cursor line (position
// from 0, visibility of mode 25, active screen, replies written to the command), the
// modes line (DEC private modes that are on, tty state of the pty: raw, cooked, cbreak
// or closed) and the screen rows, numbered from 0. Exit status: 0 if the command exits
// with 0, 124 on the time limit, 1 otherwise, 2 on usage or script errors.
#define _GNU_SOURCE
#include <ctype.h>
#include <errno.h>
#include <fcntl.h>
#include <getopt.h>
#include <poll.h>
#include <pty.h>
#include <signal.h>
#include <stdarg.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/ioctl.h>
#include <sys/wait.h>
#include <termios.h>
#include <time.h>
#include <unistd.h>

#include <ghostty/vt.h>

#define CELL_W 10u // fixed cell size in pixels given to the mouse encoder
#define CELL_H 20u

static int master_fd = -1;
static bool mute = false;
static unsigned long replies = 0;
static pid_t pid = -1;
static int cols = 80, rows = 24, wait_limit = 10;
static long long deadline = 0;
static bool exited = false, timed_out = false, eof = false;
static int status = 0;
static GhosttyTerminal terminal;
static GhosttyKeyEncoder key_enc;
static GhosttyMouseEncoder mouse_enc;
static GhosttyMouseButton pressed_button = GHOSTTY_MOUSE_BUTTON_UNKNOWN;

static long long now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (long long)ts.tv_sec * 1000 + ts.tv_nsec / 1000000;
}

static bool running(void) { return !exited && !timed_out; }

// ---------------------------------------------------------------- pty I/O

static bool feed(int wait_ms);

// Writes to the command's pty. The master is non-blocking: when the pty is full, input
// writes keep reading the command's output meanwhile (it may be blocked writing it), while
// terminal replies (made inside vt_write, which is not reentrant) just wait a bit.
static bool write_all(const uint8_t *data, size_t len, bool may_feed) {
  if (master_fd < 0) return false;
  long long give_up = may_feed ? deadline : now_ms() + 1000;
  while (len > 0) {
    ssize_t n = write(master_fd, data, len);
    if (n < 0) {
      if (errno == EINTR) continue;
      if (errno == EAGAIN) {
        if (now_ms() > give_up) {
          fprintf(stderr, "rcvt: write to the pty: timed out\n");
          return false;
        }
        struct pollfd p = {.fd = master_fd, .events = POLLOUT};
        poll(&p, 1, 20);
        if (may_feed) feed(0);
        continue;
      }
      fprintf(stderr, "rcvt: write to the pty: %s\n", strerror(errno));
      return false;
    }
    data += n;
    len -= (size_t)n;
  }
  return true;
}

// The terminal's replies (DA1, cursor position, modes, ...) go back to the command.
static void on_write_pty(GhosttyTerminal t, void *userdata, const uint8_t *data, size_t len) {
  (void)t;
  (void)userdata;
  replies++;
  if (mute) return;
  write_all(data, len, false);
}

// Reads the command's output for at most wait_ms and passes it to the terminal. Returns true
// if bytes were read. At EOF (or EIO) or after hangup there is nothing to read: it sleeps
// wait_ms instead and returns false, with `eof` set.
static bool feed(int wait_ms) {
  if (master_fd < 0 || eof) {
    if (wait_ms > 0) poll(NULL, 0, wait_ms);
    return false;
  }
  struct pollfd p = {.fd = master_fd, .events = POLLIN};
  int rc = poll(&p, 1, wait_ms);
  if (rc < 0) return false;
  if (rc == 0) return false;
  uint8_t buf[65536];
  ssize_t n = read(master_fd, buf, sizeof buf);
  if (n < 0) {
    if (errno != EINTR && errno != EAGAIN) eof = true;
    return false;
  }
  if (n == 0) {
    eof = true;
    return false;
  }
  ghostty_terminal_vt_write(terminal, buf, (size_t)n);
  return true;
}

// One step of the main loop: time limit, feed, child status.
static bool step(int wait_ms) {
  if (!running()) return false;
  if (now_ms() > deadline) {
    timed_out = true;
    kill(-pid, SIGKILL);
    return false;
  }
  bool got = feed(wait_ms);
  if (waitpid(pid, &status, WNOHANG) == pid) exited = true;
  return got;
}

// Passes the output to the terminal until nothing arrives for quiet_ms.
static void drain(int quiet_ms) {
  while (step(quiet_ms)) {
  }
}

// Passes the output to the terminal for ms milliseconds.
static void pump_for(long ms) {
  long long end = now_ms() + ms;
  while (running()) {
    long long left = end - now_ms();
    if (left <= 0) break;
    step(left > 50 ? 50 : (int)left);
  }
}

// ---------------------------------------------------------------- snapshot

// Plain text of the active screen: rows without trailing spaces, scrollback rows skipped,
// optionally numbered "%3ld|". The caller frees the result.
static char *screen_text(bool numbered, size_t *out_len) {
  GhosttyFormatter formatter;
  if (ghostty_formatter_terminal_new(NULL, &formatter, terminal) != GHOSTTY_SUCCESS) return NULL;
  bool trim = false; // keeps every row: the row number is the cursor's y
  ghostty_formatter_set(formatter, GHOSTTY_FORMATTER_OPT_TRIM, &trim);
  uint8_t *text = NULL;
  size_t len = 0;
  char *result = NULL;
  size_t result_len = 0;
  if (ghostty_formatter_format_alloc(formatter, NULL, &text, &len) == GHOSTTY_SUCCESS) {
    // the formatter writes the scrollback first, then the screen, without the blank rows at
    // the end: scrollback rows get a negative number and are not printed
    size_t scrollback = 0;
    ghostty_terminal_get(terminal, GHOSTTY_TERMINAL_DATA_SCROLLBACK_ROWS, &scrollback);
    long row = -(long)scrollback;
    FILE *f = open_memstream(&result, &result_len);
    if (f) {
      bool first = true;
      size_t start = 0;
      for (size_t i = 0; i <= len; i++) {
        if (i == len || text[i] == '\n') {
          size_t end = i;
          while (end > start && text[end - 1] == ' ') end--;
          if (row >= 0) {
            if (numbered) fprintf(f, "%3ld|%.*s\n", row, (int)(end - start), (const char *)text + start);
            else {
              if (!first) fputc('\n', f);
              fwrite(text + start, 1, end - start, f);
            }
            first = false;
          }
          row++;
          start = i + 1;
        }
      }
      fclose(f);
    }
    ghostty_free(NULL, text, len);
  }
  ghostty_formatter_free(formatter);
  if (out_len) *out_len = result_len;
  return result;
}

static const struct {
  unsigned number;
  const char *name;
} MODES[] = {{1, "1"},       {9, "9"},       {1000, "1000"}, {1002, "1002"}, {1003, "1003"}, {1004, "1004"},
             {1005, "1005"}, {1006, "1006"}, {1015, "1015"}, {1016, "1016"}, {2004, "2004"}};

static void snapshot(const char *label) {
  uint16_t x = 0, y = 0;
  bool visible = false;
  GhosttyTerminalScreen screen = GHOSTTY_TERMINAL_SCREEN_PRIMARY;
  ghostty_terminal_get(terminal, GHOSTTY_TERMINAL_DATA_CURSOR_X, &x);
  ghostty_terminal_get(terminal, GHOSTTY_TERMINAL_DATA_CURSOR_Y, &y);
  ghostty_terminal_get(terminal, GHOSTTY_TERMINAL_DATA_CURSOR_VISIBLE, &visible);
  ghostty_terminal_get(terminal, GHOSTTY_TERMINAL_DATA_ACTIVE_SCREEN, &screen);
  printf("=== snapshot %s\n", label);
  printf("cursor x=%u y=%u visible=%d screen=%s replies=%lu\n", x, y, visible,
         screen == GHOSTTY_TERMINAL_SCREEN_ALTERNATE ? "alternate" : "primary", replies);

  char modes[128] = "";
  for (size_t i = 0; i < sizeof MODES / sizeof MODES[0]; i++) {
    GhosttyTerminalModeConfig mc = {.mode = ghostty_mode_new((uint16_t)MODES[i].number, false)};
    if (ghostty_terminal_get(terminal, GHOSTTY_TERMINAL_DATA_MODE, &mc) == GHOSTTY_SUCCESS && mc.value) {
      if (modes[0]) strcat(modes, ",");
      strcat(modes, MODES[i].name);
    }
  }
  struct termios tio;
  const char *tty = "closed";
  if (master_fd >= 0 && tcgetattr(master_fd, &tio) == 0) {
    if (tio.c_lflag & ICANON) tty = "cooked";
    else if (!(tio.c_lflag & ECHO)) tty = "raw";
    else tty = "cbreak"; // ICANON off but ECHO on: neither raw nor cooked
  }
  printf("modes=%s tty=%s\n", modes[0] ? modes : "-", tty);

  char *text = screen_text(true, NULL);
  if (!text) printf("(screen text not available)\n");
  else fputs(text, stdout);
  free(text);
}

// ---------------------------------------------------------------- script parsing

// the mouse actions (A_CLICK..A_SCROLL) must stay contiguous: run_action tests the range
typedef enum {
  A_WAIT, A_IDLE, A_SLEEP, A_KEY, A_SEND, A_PASTE, A_CLICK, A_PRESS, A_RELEASE, A_MOVE,
  A_DRAG, A_SCROLL, A_RESIZE, A_SIGNAL, A_HANGUP, A_SNAPSHOT, A_CELL
} ActionType;

typedef struct {
  ActionType type;
  int line;
  const char *name;              // action word, for notes
  char *raw;                     // the text as written (wait label, snapshot label)
  char *text;                    // text with the escapes decoded (wait, send, paste)
  size_t len;
  long x, y, x2, y2, n;          // numbers; resize uses x, y; idle/sleep use n (ms)
  GhosttyMouseButton button;
  bool wheel_up;
  GhosttyKey key;                // key action: physical key, mods, text, unshifted codepoint
  GhosttyMods mods, consumed;
  uint32_t cp;
  char utf8[8];
  size_t utf8_len;
  int signo;
} Action;

static bool fail(char *err, size_t cap, const char *fmt, ...) {
  va_list ap;
  va_start(ap, fmt);
  vsnprintf(err, cap, fmt, ap);
  va_end(ap);
  return false;
}

// Decodes the escapes of a text argument into a new buffer.
static bool unescape(const char *in, char **out, size_t *out_len, char *err, size_t cap) {
  char *buf = malloc(strlen(in) + 1);
  size_t n = 0;
  for (const char *p = in; *p; p++) {
    if (*p != '\\') {
      buf[n++] = *p;
      continue;
    }
    p++;
    switch (*p) {
      case '\\': buf[n++] = '\\'; break;
      case 'n': buf[n++] = '\n'; break;
      case 'r': buf[n++] = '\r'; break;
      case 't': buf[n++] = '\t'; break;
      case 'e': buf[n++] = '\033'; break;
      case 'x':
        if (isxdigit((unsigned char)p[1]) && isxdigit((unsigned char)p[2])) {
          char hex[3] = {p[1], p[2], 0};
          buf[n++] = (char)strtol(hex, NULL, 16);
          p += 2;
          break;
        }
        free(buf);
        return fail(err, cap, "\\x needs two hex digits");
      case '\0':
        free(buf);
        return fail(err, cap, "text ends with a lone backslash");
      default:
        free(buf);
        return fail(err, cap, "unknown escape \\%c", *p);
    }
  }
  buf[n] = '\0';
  *out = buf;
  *out_len = n;
  return true;
}

static bool parse_num(const char *tok, long min, long max, long *out, const char *what, char *err, size_t cap) {
  if (!tok) return fail(err, cap, "missing %s", what);
  char *end;
  errno = 0;
  long v = strtol(tok, &end, 10);
  if (*tok == '\0' || *end != '\0' || errno) return fail(err, cap, "%s must be a number: %s", what, tok);
  if (v < min || v > max) return fail(err, cap, "%s out of range (%ld..%ld): %s", what, min, max, tok);
  *out = v;
  return true;
}

static bool parse_button(const char *tok, GhosttyMouseButton *out, char *err, size_t cap) {
  if (!tok) *out = GHOSTTY_MOUSE_BUTTON_LEFT;
  else if (!strcmp(tok, "left")) *out = GHOSTTY_MOUSE_BUTTON_LEFT;
  else if (!strcmp(tok, "middle")) *out = GHOSTTY_MOUSE_BUTTON_MIDDLE;
  else if (!strcmp(tok, "right")) *out = GHOSTTY_MOUSE_BUTTON_RIGHT;
  else return fail(err, cap, "unknown button (left, middle or right): %s", tok);
  return true;
}

static size_t utf8_encode(uint32_t cp, char *out) {
  if (cp < 0x80) { out[0] = (char)cp; return 1; }
  if (cp < 0x800) { out[0] = (char)(0xC0 | cp >> 6); out[1] = (char)(0x80 | (cp & 0x3F)); return 2; }
  if (cp < 0x10000) {
    out[0] = (char)(0xE0 | cp >> 12);
    out[1] = (char)(0x80 | ((cp >> 6) & 0x3F));
    out[2] = (char)(0x80 | (cp & 0x3F));
    return 3;
  }
  out[0] = (char)(0xF0 | cp >> 18);
  out[1] = (char)(0x80 | ((cp >> 12) & 0x3F));
  out[2] = (char)(0x80 | ((cp >> 6) & 0x3F));
  out[3] = (char)(0x80 | (cp & 0x3F));
  return 4;
}

// Decodes the single UTF-8 character that makes up all of s; false if it is not exactly one.
static bool utf8_single(const char *s, uint32_t *cp) {
  const unsigned char *u = (const unsigned char *)s;
  size_t extra;
  uint32_t v;
  if (u[0] == 0) return false;
  if (u[0] < 0x80) { v = u[0]; extra = 0; }
  else if ((u[0] & 0xE0) == 0xC0) { v = u[0] & 0x1F; extra = 1; }
  else if ((u[0] & 0xF0) == 0xE0) { v = u[0] & 0x0F; extra = 2; }
  else if ((u[0] & 0xF8) == 0xF0) { v = u[0] & 0x07; extra = 3; }
  else return false;
  for (size_t i = 1; i <= extra; i++) {
    if ((u[i] & 0xC0) != 0x80) return false;
    v = v << 6 | (u[i] & 0x3F);
  }
  if (u[extra + 1] != 0) return false;
  *cp = v;
  return true;
}

// US layout punctuation and digits: the character without and with shift, and the physical key.
static const struct {
  char base, shifted;
  GhosttyKey key;
} US_KEYS[] = {
    {'`', '~', GHOSTTY_KEY_BACKQUOTE},      {'1', '!', GHOSTTY_KEY_DIGIT_1},
    {'2', '@', GHOSTTY_KEY_DIGIT_2},        {'3', '#', GHOSTTY_KEY_DIGIT_3},
    {'4', '$', GHOSTTY_KEY_DIGIT_4},        {'5', '%', GHOSTTY_KEY_DIGIT_5},
    {'6', '^', GHOSTTY_KEY_DIGIT_6},        {'7', '&', GHOSTTY_KEY_DIGIT_7},
    {'8', '*', GHOSTTY_KEY_DIGIT_8},        {'9', '(', GHOSTTY_KEY_DIGIT_9},
    {'0', ')', GHOSTTY_KEY_DIGIT_0},        {'-', '_', GHOSTTY_KEY_MINUS},
    {'=', '+', GHOSTTY_KEY_EQUAL},          {'[', '{', GHOSTTY_KEY_BRACKET_LEFT},
    {']', '}', GHOSTTY_KEY_BRACKET_RIGHT},  {'\\', '|', GHOSTTY_KEY_BACKSLASH},
    {';', ':', GHOSTTY_KEY_SEMICOLON},      {'\'', '"', GHOSTTY_KEY_QUOTE},
    {',', '<', GHOSTTY_KEY_COMMA},          {'.', '>', GHOSTTY_KEY_PERIOD},
    {'/', '?', GHOSTTY_KEY_SLASH},
};

static const struct {
  const char *name;
  GhosttyKey key;
} NAMED_KEYS[] = {
    {"enter", GHOSTTY_KEY_ENTER},         {"tab", GHOSTTY_KEY_TAB},
    {"backspace", GHOSTTY_KEY_BACKSPACE}, {"escape", GHOSTTY_KEY_ESCAPE},
    {"esc", GHOSTTY_KEY_ESCAPE},          {"up", GHOSTTY_KEY_ARROW_UP},
    {"down", GHOSTTY_KEY_ARROW_DOWN},     {"left", GHOSTTY_KEY_ARROW_LEFT},
    {"right", GHOSTTY_KEY_ARROW_RIGHT},   {"home", GHOSTTY_KEY_HOME},
    {"end", GHOSTTY_KEY_END},             {"page_up", GHOSTTY_KEY_PAGE_UP},
    {"page_down", GHOSTTY_KEY_PAGE_DOWN}, {"insert", GHOSTTY_KEY_INSERT},
    {"delete", GHOSTTY_KEY_DELETE},       {"f1", GHOSTTY_KEY_F1},
    {"f2", GHOSTTY_KEY_F2},               {"f3", GHOSTTY_KEY_F3},
    {"f4", GHOSTTY_KEY_F4},               {"f5", GHOSTTY_KEY_F5},
    {"f6", GHOSTTY_KEY_F6},               {"f7", GHOSTTY_KEY_F7},
    {"f8", GHOSTTY_KEY_F8},               {"f9", GHOSTTY_KEY_F9},
    {"f10", GHOSTTY_KEY_F10},             {"f11", GHOSTTY_KEY_F11},
    {"f12", GHOSTTY_KEY_F12},
};

// SPEC = [ctrl+][alt+][shift+][super+]NAME, modifiers in any order.
static bool parse_key_spec(const char *spec, Action *a, char *err, size_t cap) {
  static const struct {
    const char *prefix;
    GhosttyMods mod;
  } PREFIXES[] = {{"ctrl+", GHOSTTY_MODS_CTRL}, {"alt+", GHOSTTY_MODS_ALT},
                  {"shift+", GHOSTTY_MODS_SHIFT}, {"super+", GHOSTTY_MODS_SUPER}};
  for (bool again = true; again;) {
    again = false;
    for (size_t i = 0; i < sizeof PREFIXES / sizeof PREFIXES[0]; i++) {
      size_t n = strlen(PREFIXES[i].prefix);
      if (!strncmp(spec, PREFIXES[i].prefix, n) && spec[n]) {
        a->mods |= PREFIXES[i].mod;
        spec += n;
        again = true;
        break;
      }
    }
  }
  if (!strcmp(spec, "space")) {
    a->key = GHOSTTY_KEY_SPACE;
    a->cp = ' ';
    a->utf8[0] = ' ';
    a->utf8_len = 1;
    return true;
  }
  for (size_t i = 0; i < sizeof NAMED_KEYS / sizeof NAMED_KEYS[0]; i++) {
    if (!strcmp(spec, NAMED_KEYS[i].name)) {
      a->key = NAMED_KEYS[i].key; // no text: the encoder uses the logical key
      return true;
    }
  }
  uint32_t cp;
  if (!utf8_single(spec, &cp)) return fail(err, cap, "unknown key: %s", spec);
  if (cp < 0x20 || cp == 0x7F) return fail(err, cap, "control characters are not keys, use a name: %s", spec);
  bool shift = a->mods & GHOSTTY_MODS_SHIFT;
  uint32_t text = cp;
  a->key = GHOSTTY_KEY_UNIDENTIFIED;
  a->cp = cp;
  if (cp < 0x80 && isalpha((int)cp)) {
    uint32_t lower = (uint32_t)tolower((int)cp);
    a->key = GHOSTTY_KEY_A + (lower - 'a');
    a->cp = lower;
    if (isupper((int)cp) || shift) {
      text = (uint32_t)toupper((int)cp);
      a->mods |= GHOSTTY_MODS_SHIFT;
      a->consumed |= GHOSTTY_MODS_SHIFT;
    }
  } else if (cp < 0x80) {
    bool found = false;
    for (size_t i = 0; i < sizeof US_KEYS / sizeof US_KEYS[0]; i++) {
      if (cp == (uint32_t)US_KEYS[i].base || cp == (uint32_t)US_KEYS[i].shifted) {
        found = true;
        a->key = US_KEYS[i].key;
        a->cp = (uint32_t)US_KEYS[i].base;
        if (cp == (uint32_t)US_KEYS[i].shifted || shift) {
          text = (uint32_t)US_KEYS[i].shifted;
          a->mods |= GHOSTTY_MODS_SHIFT;
          a->consumed |= GHOSTTY_MODS_SHIFT;
        }
        break;
      }
    }
    if (!found) return fail(err, cap, "unknown key: %s", spec);
  }
  a->utf8_len = utf8_encode(text, a->utf8);
  return true;
}

static bool no_more(char *rest_tok, char *err, size_t cap) {
  return rest_tok ? fail(err, cap, "too many arguments: %s", rest_tok) : true;
}

// Fills `a` from one script line: `word` is the action word, `rest` what follows the first space
// (NULL if there is none).
static bool parse_action(Action *a, const char *word, const char *rest, char *err, size_t cap) {
  a->name = strdup(word);
  a->button = GHOSTTY_MOUSE_BUTTON_LEFT;
  a->n = 1;
  bool text_action = !strcmp(word, "wait") || !strcmp(word, "send") || !strcmp(word, "paste");
  if (text_action) {
    if (!rest || !*rest) return fail(err, cap, "%s needs a text", word);
    a->type = !strcmp(word, "wait") ? A_WAIT : !strcmp(word, "send") ? A_SEND : A_PASTE;
    a->raw = strdup(rest);
    return unescape(rest, &a->text, &a->len, err, cap);
  }
  if (!strcmp(word, "snapshot")) {
    if (!rest || !*rest) return fail(err, cap, "snapshot needs a label");
    a->type = A_SNAPSHOT;
    a->raw = strdup(rest);
    return true;
  }

  char *copy = strdup(rest ? rest : "");
  char *save = NULL;
  char *t1 = strtok_r(copy, " \t", &save);
  char *t2 = strtok_r(NULL, " \t", &save);
  char *t3 = strtok_r(NULL, " \t", &save);
  char *t4 = strtok_r(NULL, " \t", &save);
  char *t5 = strtok_r(NULL, " \t", &save);
  char *t6 = strtok_r(NULL, " \t", &save);
  if (!strcmp(word, "idle") || !strcmp(word, "sleep")) {
    a->type = word[0] == 'i' ? A_IDLE : A_SLEEP;
    return parse_num(t1, 0, 3600000, &a->n, "milliseconds", err, cap) && no_more(t2, err, cap);
  }
  if (!strcmp(word, "key")) {
    a->type = A_KEY;
    if (!t1) return fail(err, cap, "key needs a key spec");
    if (!parse_key_spec(t1, a, err, cap)) return false;
    if (t2 && !parse_num(t2, 1, 100000, &a->n, "repeat count", err, cap)) return false;
    return no_more(t3, err, cap);
  }
  if (!strcmp(word, "click") || !strcmp(word, "press") || !strcmp(word, "release")) {
    a->type = word[0] == 'c' ? A_CLICK : word[0] == 'p' ? A_PRESS : A_RELEASE;
    return parse_num(t1, 0, 65535, &a->x, "X", err, cap) && parse_num(t2, 0, 65535, &a->y, "Y", err, cap) &&
           parse_button(t3, &a->button, err, cap) && no_more(t4, err, cap);
  }
  if (!strcmp(word, "move") || !strcmp(word, "cell")) {
    a->type = word[0] == 'm' ? A_MOVE : A_CELL;
    return parse_num(t1, 0, 65535, &a->x, "X", err, cap) && parse_num(t2, 0, 65535, &a->y, "Y", err, cap) &&
           no_more(t3, err, cap);
  }
  if (!strcmp(word, "drag")) {
    a->type = A_DRAG;
    return parse_num(t1, 0, 65535, &a->x, "X1", err, cap) && parse_num(t2, 0, 65535, &a->y, "Y1", err, cap) &&
           parse_num(t3, 0, 65535, &a->x2, "X2", err, cap) && parse_num(t4, 0, 65535, &a->y2, "Y2", err, cap) &&
           parse_button(t5, &a->button, err, cap) && no_more(t6, err, cap);
  }
  if (!strcmp(word, "scroll")) {
    a->type = A_SCROLL;
    if (!t1 || (strcmp(t1, "up") && strcmp(t1, "down"))) return fail(err, cap, "scroll needs up or down");
    a->wheel_up = !strcmp(t1, "up");
    if (!parse_num(t2, 0, 65535, &a->x, "X", err, cap) || !parse_num(t3, 0, 65535, &a->y, "Y", err, cap)) return false;
    if (t4 && !parse_num(t4, 1, 100000, &a->n, "wheel count", err, cap)) return false;
    return no_more(t5, err, cap);
  }
  if (!strcmp(word, "resize")) {
    a->type = A_RESIZE;
    return parse_num(t1, 1, 10000, &a->x, "COLS", err, cap) && parse_num(t2, 1, 10000, &a->y, "ROWS", err, cap) &&
           no_more(t3, err, cap);
  }
  if (!strcmp(word, "signal")) {
    static const struct {
      const char *name;
      int number;
    } SIGNALS[] = {{"TERM", SIGTERM}, {"INT", SIGINT},   {"HUP", SIGHUP},   {"QUIT", SIGQUIT},
                   {"KILL", SIGKILL}, {"CONT", SIGCONT}, {"STOP", SIGSTOP}, {"TSTP", SIGTSTP},
                   {"WINCH", SIGWINCH}, {"USR1", SIGUSR1}, {"USR2", SIGUSR2}, {"ALRM", SIGALRM},
                   {"ABRT", SIGABRT}};
    a->type = A_SIGNAL;
    if (!t1) return fail(err, cap, "signal needs a name");
    const char *name = !strncasecmp(t1, "SIG", 3) ? t1 + 3 : t1;
    for (size_t i = 0; i < sizeof SIGNALS / sizeof SIGNALS[0]; i++) {
      if (!strcasecmp(name, SIGNALS[i].name)) {
        a->signo = SIGNALS[i].number;
        return no_more(t2, err, cap);
      }
    }
    return fail(err, cap, "unknown signal: %s", t1);
  }
  if (!strcmp(word, "hangup")) {
    a->type = A_HANGUP;
    return no_more(t1, err, cap);
  }
  return fail(err, cap, "unknown action: %s", word);
}

// Parses the whole script; on an error prints it and exits with 2.
static Action *load_script(const char *path, size_t *count) {
  FILE *f = fopen(path, "r");
  if (!f) {
    fprintf(stderr, "rcvt: %s: %s\n", path, strerror(errno));
    exit(2);
  }
  Action *list = NULL;
  size_t n = 0, cap = 0;
  char *line = NULL;
  size_t line_cap = 0;
  int lineno = 0;
  while (getline(&line, &line_cap, f) >= 0) {
    lineno++;
    line[strcspn(line, "\r\n")] = '\0';
    char *p = line;
    while (*p == ' ' || *p == '\t') p++;
    if (*p == '\0' || *p == '#') continue;
    char *word_end = p;
    while (*word_end && *word_end != ' ' && *word_end != '\t') word_end++;
    const char *rest = NULL;
    if (*word_end) {
      *word_end = '\0';
      rest = word_end + 1;
    }
    if (n == cap) {
      cap = cap ? cap * 2 : 16;
      list = realloc(list, cap * sizeof *list);
    }
    Action *a = &list[n];
    memset(a, 0, sizeof *a);
    a->line = lineno;
    char err[256];
    if (!parse_action(a, p, rest, err, sizeof err)) {
      fprintf(stderr, "rcvt: %s:%d: %s\n", path, lineno, err);
      exit(2);
    }
    n++;
  }
  free(line);
  fclose(f);
  *count = n;
  return list;
}

// ---------------------------------------------------------------- actions

static const char *script_path = NULL;

static void note(const Action *a, const char *msg) {
  fprintf(stderr, "rcvt: %s:%d: %s %s\n", script_path, a->line, a->name, msg);
}

static void send_key(const Action *a) {
  GhosttyKeyEvent ev;
  if (ghostty_key_event_new(NULL, &ev) != GHOSTTY_SUCCESS) return;
  ghostty_key_event_set_key(ev, a->key);
  ghostty_key_event_set_mods(ev, a->mods);
  ghostty_key_event_set_consumed_mods(ev, a->consumed);
  ghostty_key_event_set_utf8(ev, (GhosttyString){.ptr = (const uint8_t *)a->utf8, .len = a->utf8_len});
  ghostty_key_event_set_unshifted_codepoint(ev, a->cp);
  for (long i = 0; i < a->n && running(); i++) {
    for (int action = GHOSTTY_KEY_ACTION_PRESS; action >= GHOSTTY_KEY_ACTION_RELEASE; action--) {
      ghostty_key_event_set_action(ev, (GhosttyKeyAction)action);
      ghostty_key_encoder_set_from_terminal(key_enc, terminal);
      uint8_t buf[256];
      size_t written = 0;
      GhosttyResult rc = ghostty_key_encoder_encode(key_enc, ev, buf, sizeof buf, &written);
      if (rc != GHOSTTY_SUCCESS) fprintf(stderr, "rcvt: key encoder failed (%d)\n", rc);
      else if (written > 0) write_all(buf, written, true);
    }
    drain(0); // let the app's output flow between repetitions
  }
  ghostty_key_event_free(ev);
}

static void set_mouse_size(void) {
  GhosttyMouseEncoderSize size = GHOSTTY_INIT_SIZED(GhosttyMouseEncoderSize);
  size.screen_width = (uint32_t)cols * CELL_W;
  size.screen_height = (uint32_t)rows * CELL_H;
  size.cell_width = CELL_W;
  size.cell_height = CELL_H;
  ghostty_mouse_encoder_set(mouse_enc, GHOSTTY_MOUSE_ENCODER_OPT_SIZE, &size);
}

// Sends one mouse event at the centre of cell (x, y); button 0 (UNKNOWN) means none.
static void mouse_event(GhosttyMouseAction action, GhosttyMouseButton button, long x, long y) {
  GhosttyMouseEvent ev;
  if (ghostty_mouse_event_new(NULL, &ev) != GHOSTTY_SUCCESS) return;
  ghostty_mouse_event_set_action(ev, action);
  if (button != GHOSTTY_MOUSE_BUTTON_UNKNOWN) ghostty_mouse_event_set_button(ev, button);
  else ghostty_mouse_event_clear_button(ev);
  ghostty_mouse_event_set_position(
      ev, (GhosttyMousePosition){.x = (float)(x * CELL_W + CELL_W / 2), .y = (float)(y * CELL_H + CELL_H / 2)});
  bool any = pressed_button != GHOSTTY_MOUSE_BUTTON_UNKNOWN;
  ghostty_mouse_encoder_set_from_terminal(mouse_enc, terminal);
  ghostty_mouse_encoder_set(mouse_enc, GHOSTTY_MOUSE_ENCODER_OPT_ANY_BUTTON_PRESSED, &any);
  uint8_t buf[256];
  size_t written = 0;
  GhosttyResult rc = ghostty_mouse_encoder_encode(mouse_enc, ev, buf, sizeof buf, &written);
  if (rc != GHOSTTY_SUCCESS) fprintf(stderr, "rcvt: mouse encoder failed (%d)\n", rc);
  else if (written > 0) write_all(buf, written, true);
  ghostty_mouse_event_free(ev);
  drain(0);
}

// Whether cell (x, y) is on the terminal; if not, says so (once per action).
static bool on_screen(const Action *a, long x, long y) {
  if (x < cols && y < rows) return true;
  char msg[96];
  snprintf(msg, sizeof msg, "skipped: (%ld,%ld) is outside the %dx%d terminal", x, y, cols, rows);
  note(a, msg);
  return false;
}

static void mouse_press(GhosttyMouseButton b, long x, long y) {
  pressed_button = b;
  mouse_event(GHOSTTY_MOUSE_ACTION_PRESS, b, x, y);
}

static void mouse_release(GhosttyMouseButton b, long x, long y) {
  mouse_event(GHOSTTY_MOUSE_ACTION_RELEASE, b, x, y);
  pressed_button = GHOSTTY_MOUSE_BUTTON_UNKNOWN;
}

static void send_paste(const Action *a) {
  char *data = malloc(a->len + 1);
  memcpy(data, a->text, a->len);
  GhosttyTerminalModeConfig mc = {.mode = GHOSTTY_MODE_BRACKETED_PASTE};
  ghostty_terminal_get(terminal, GHOSTTY_TERMINAL_DATA_MODE, &mc);
  size_t need = 0;
  GhosttyResult rc = ghostty_paste_encode(data, a->len, mc.value, NULL, 0, &need);
  if (rc == GHOSTTY_OUT_OF_SPACE) {
    uint8_t *buf = malloc(need);
    size_t written = 0;
    rc = ghostty_paste_encode(data, a->len, mc.value, buf, need, &written);
    if (rc == GHOSTTY_SUCCESS) write_all(buf, written, true);
    free(buf);
  }
  if (rc != GHOSTTY_SUCCESS) fprintf(stderr, "rcvt: paste encoder failed (%d)\n", rc);
  free(data);
}

static void print_color(const char *name, uint8_t tag, GhosttyStyleColorValue v) {
  if (tag == GHOSTTY_STYLE_COLOR_PALETTE) printf(" %s=palette:%u", name, v.palette);
  else if (tag == GHOSTTY_STYLE_COLOR_RGB) printf(" %s=#%02x%02x%02x", name, v.rgb.r, v.rgb.g, v.rgb.b);
  else printf(" %s=default", name);
}

static void print_cell(const Action *a) {
  if (a->x >= cols || a->y >= rows) {
    printf("=== cell %ld,%ld out of range (%dx%d)\n", a->x, a->y, cols, rows);
    return;
  }
  GhosttyPoint pt = {.tag = GHOSTTY_POINT_TAG_ACTIVE,
                     .value = {.coordinate = {.x = (uint16_t)a->x, .y = (uint32_t)a->y}}};
  GhosttyGridRef ref = {0};
  GhosttyCell cell;
  GhosttyStyle style;
  if (ghostty_terminal_grid_ref(terminal, pt, &ref) != GHOSTTY_SUCCESS || ghostty_grid_ref_cell(&ref, &cell) != GHOSTTY_SUCCESS ||
      ghostty_grid_ref_style(&ref, &style) != GHOSTTY_SUCCESS) {
    printf("=== cell %ld,%ld not available\n", a->x, a->y);
    return;
  }
  uint32_t cps[16];
  size_t count = 0;
  if (ghostty_grid_ref_graphemes(&ref, cps, 16, &count) != GHOSTTY_SUCCESS) count = 0;
  printf("=== cell %ld,%ld text=\"", a->x, a->y);
  for (size_t i = 0; i < count && i < 16; i++) {
    char u[4];
    size_t n = utf8_encode(cps[i], u);
    if (cps[i] == '"' || cps[i] == '\\') printf("\\%c", (char)cps[i]);
    else if (cps[i] < 0x20 || cps[i] == 0x7F) printf("\\x%02x", cps[i]);
    else fwrite(u, 1, n, stdout);
  }
  printf("\"");
  print_color("fg", style.fg_color.tag, style.fg_color.value);
  // a cell that only has a background colour (e.g. after an erase) keeps it in the cell itself
  GhosttyCellContentTag tag = GHOSTTY_CELL_CONTENT_CODEPOINT;
  ghostty_cell_get(cell, GHOSTTY_CELL_DATA_CONTENT_TAG, &tag);
  if (tag == GHOSTTY_CELL_CONTENT_BG_COLOR_PALETTE) {
    GhosttyColorPaletteIndex idx = 0;
    ghostty_cell_get(cell, GHOSTTY_CELL_DATA_COLOR_PALETTE, &idx);
    printf(" bg=palette:%u", idx);
  } else if (tag == GHOSTTY_CELL_CONTENT_BG_COLOR_RGB) {
    GhosttyColorRgb rgb = {0};
    ghostty_cell_get(cell, GHOSTTY_CELL_DATA_COLOR_RGB, &rgb);
    printf(" bg=#%02x%02x%02x", rgb.r, rgb.g, rgb.b);
  } else {
    print_color("bg", style.bg_color.tag, style.bg_color.value);
  }
  printf(" bold=%d italic=%d underline=%d inverse=%d\n", !!(style.flags & GHOSTTY_STYLE_FLAG_BOLD),
         !!(style.flags & GHOSTTY_STYLE_FLAG_ITALIC), GHOSTTY_STYLE_UNDERLINE(style) != 0,
         !!(style.flags & GHOSTTY_STYLE_FLAG_INVERSE));
}

// Runs the `wait` action; false if it failed (the rest of the script is skipped).
static bool run_wait(const Action *a) {
  long long limit = now_ms() + (long long)wait_limit * 1000;
  for (;;) {
    size_t len = 0;
    char *text = screen_text(false, &len);
    bool found = text && (a->len == 0 || memmem(text, len, a->text, a->len));
    free(text);
    if (found) return true;
    if (!running() || now_ms() >= limit) break;
    pump_for(50);
  }
  char label[600];
  snprintf(label, sizeof label, "wait failed: %s", a->raw);
  drain(200);
  snapshot(label);
  return false;
}

static bool run_action(const Action *a) {
  switch (a->type) {
    case A_WAIT: return run_wait(a);
    case A_IDLE:
      while (step((int)a->n)) {
      }
      return true;
    case A_SLEEP: pump_for(a->n); return true;
    case A_SNAPSHOT:
      drain(200);
      snapshot(a->raw);
      return true;
    case A_CELL: print_cell(a); return true;
    case A_SIGNAL:
      if (kill(pid, a->signo) != 0) note(a, strerror(errno));
      return true;
    case A_HANGUP:
      if (master_fd >= 0) close(master_fd);
      master_fd = -1;
      return true;
    default: break;
  }
  // input actions
  if (master_fd < 0) {
    note(a, "skipped: the pty is closed (hangup)");
    return true;
  }
  bool mouse = a->type >= A_CLICK && a->type <= A_SCROLL;
  if (mouse && (!on_screen(a, a->x, a->y) || (a->type == A_DRAG && !on_screen(a, a->x2, a->y2)))) return true;
  switch (a->type) {
    case A_KEY: send_key(a); break;
    case A_SEND: write_all((const uint8_t *)a->text, a->len, true); break;
    case A_PASTE: send_paste(a); break;
    case A_CLICK:
      mouse_press(a->button, a->x, a->y);
      mouse_release(a->button, a->x, a->y);
      break;
    case A_PRESS: mouse_press(a->button, a->x, a->y); break;
    case A_RELEASE: mouse_release(a->button, a->x, a->y); break;
    case A_MOVE: mouse_event(GHOSTTY_MOUSE_ACTION_MOTION, pressed_button, a->x, a->y); break;
    case A_DRAG:
      mouse_press(a->button, a->x, a->y);
      mouse_event(GHOSTTY_MOUSE_ACTION_MOTION, pressed_button, a->x2, a->y2);
      mouse_release(a->button, a->x2, a->y2);
      break;
    case A_SCROLL:
      for (long i = 0; i < a->n && running(); i++)
        mouse_event(GHOSTTY_MOUSE_ACTION_PRESS, a->wheel_up ? GHOSTTY_MOUSE_BUTTON_FOUR : GHOSTTY_MOUSE_BUTTON_FIVE,
                    a->x, a->y);
      break;
    case A_RESIZE: {
      // terminal first, so the output the app draws after SIGWINCH lands in the new size
      cols = (int)a->x;
      rows = (int)a->y;
      ghostty_terminal_resize(terminal, (uint16_t)cols, (uint16_t)rows, CELL_W, CELL_H);
      set_mouse_size();
      struct winsize ws = {.ws_row = (unsigned short)rows, .ws_col = (unsigned short)cols};
      if (ioctl(master_fd, TIOCSWINSZ, &ws) != 0) note(a, strerror(errno));
      break;
    }
    default: break;
  }
  return true;
}

static void usage(void) {
  fprintf(stderr, "usage: rcvt [-c COLS] [-r ROWS] [-t SECONDS] [-w SECONDS] [-m] [-i SCRIPT] -- command [args...]\n");
  exit(2);
}

int main(int argc, char **argv) {
  int limit = 30, opt;
  const char *script = NULL;
  while ((opt = getopt(argc, argv, "+c:r:t:w:mi:")) != -1) {
    switch (opt) {
      case 'c': cols = atoi(optarg); break;
      case 'r': rows = atoi(optarg); break;
      case 't': limit = atoi(optarg); break;
      case 'w': wait_limit = atoi(optarg); break;
      case 'm': mute = true; break;
      case 'i': script = optarg; break;
      default: usage();
    }
  }
  if (optind >= argc || cols <= 0 || rows <= 0 || cols > 65535 || rows > 65535 || limit <= 0 || wait_limit <= 0) usage();
  setvbuf(stdout, NULL, _IOLBF, 0);

  Action *actions = NULL;
  size_t action_count = 0;
  script_path = script;
  if (script) actions = load_script(script, &action_count);

  struct winsize ws = {.ws_row = (unsigned short)rows, .ws_col = (unsigned short)cols};
  pid = forkpty(&master_fd, NULL, NULL, &ws);
  if (pid < 0) {
    perror("rcvt: forkpty");
    return 1;
  }
  if (pid == 0) {
    execvp(argv[optind], &argv[optind]);
    fprintf(stderr, "rcvt: exec %s: %s\n", argv[optind], strerror(errno));
    _exit(127);
  }
  printf("=== pid %d\n", pid);
  int flags = fcntl(master_fd, F_GETFL);
  if (flags >= 0) fcntl(master_fd, F_SETFL, flags | O_NONBLOCK);

  if (ghostty_terminal_new(NULL, &terminal, (uint16_t)cols, (uint16_t)rows) != GHOSTTY_SUCCESS ||
      ghostty_key_encoder_new(NULL, &key_enc) != GHOSTTY_SUCCESS ||
      ghostty_mouse_encoder_new(NULL, &mouse_enc) != GHOSTTY_SUCCESS) {
    fprintf(stderr, "rcvt: libghostty-vt initialisation failed\n");
    kill(-pid, SIGKILL);
    return 1;
  }
  ghostty_terminal_set(terminal, GHOSTTY_TERMINAL_OPT_WRITE_PTY, (const void *)on_write_pty);
  ghostty_terminal_resize(terminal, (uint16_t)cols, (uint16_t)rows, CELL_W, CELL_H);
  set_mouse_size();

  deadline = now_ms() + (long long)limit * 1000;
  for (size_t i = 0; i < action_count; i++) {
    if (!running()) {
      if (exited) fprintf(stderr, "rcvt: %s:%d: command exited, %zu action(s) skipped\n", script_path, actions[i].line, action_count - i);
      break;
    }
    if (!run_action(&actions[i])) break;
  }
  while (running()) step(50);
  // the last output (e.g. leaving the alternate screen) may arrive with the exit: feed it
  // directly, since step() stops once the command has exited
  if (exited)
    while (feed(100)) {
    }

  snapshot(timed_out ? "time limit" : "end");
  if (!exited) waitpid(pid, &status, 0);
  if (timed_out) printf("=== exit timeout after %d s (SIGKILL)\n", limit);
  else if (WIFEXITED(status)) printf("=== exit status=%d\n", WEXITSTATUS(status));
  else if (WIFSIGNALED(status)) printf("=== exit signal=%d\n", WTERMSIG(status));
  ghostty_mouse_encoder_free(mouse_enc);
  ghostty_key_encoder_free(key_enc);
  ghostty_terminal_free(terminal);
  if (master_fd >= 0) close(master_fd);
  if (timed_out) return 124;
  return WIFEXITED(status) && WEXITSTATUS(status) == 0 ? 0 : 1;
}
