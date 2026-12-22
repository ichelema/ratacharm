---
name: verify
description: Recipe to verify ratacharm by hand, end to end, on a real terminal without a display. rcvt (in this folder) runs a Charming app on a pty with libghostty-vt 1.x (Ghostty's VT core) as the terminal, drives it like a user with keys, mouse, paste, resize, signals and hangup, and prints the screen, the cursor, the terminal modes, the tty state and the style of single cells; for Kitty graphics, kitty_capture.rb and kitty_replay.py feed the app's PTY bytes to kitty's own parser, headless. Use it in /trinity:workflow:2_work-verify, or to watch a component, a key binding, a theme, the runtime or the terminal lifecycle live, with the old lib against the new one.
---

# Verifying ratacharm on a real terminal

The surface is ratacharm's boundary: an app that uses the public API (`require "ratacharm"`, a
`Charming::Application`, controllers, `Ratacharm::View`s, components), run on a terminal and driven
like a user. Start from `examples/` or write a small app. Never call internal methods, and do not
reuse the spec harness (`run_app`, `RatatuiRuby.init_test_terminal`, `inject_test_event`): it is the
author's test and never touches a terminal. Folders, scripts and logs go in `~/.claude/tmp/verify.*`
(`mktemp -d "$HOME/.claude/tmp/verify.XXXXXX"`), never in the repository.

## The terminal: rcvt

There is no display, so no terminal emulator can open a window. `rcvt.c` is a terminal without
one: it starts the command on a pty (`forkpty`), feeds the command's output to libghostty-vt, sends
the terminal's replies back (DA1, cursor position, mode reports), and sends keys, mouse and paste
through libghostty-vt's encoders. The bytes are those Ghostty would send for the modes the app has
enabled: no mouse bytes before the app turns mouse tracking on, `\eOA` instead of `\e[A` under
DECCKM, bracketed paste only with mode 2004.

### Build

libghostty-vt once, outside the repository. `$B` is shared with notcursesruby's `ncvt`: skip the
library steps when `$B/prefix/lib/libghostty-vt.so` exists.

```sh
B="$HOME/.claude/tmp/libghostty-vt"; V=1.0.1
mkdir -p "$B/dl" "$B/src" "$B/prefix"
for f in libghostty-vt-$V.tar.gz libghostty-vt-$V-deps.tar.gz SHA256SUMS SHA256SUMS.minisig; do
  curl -fsSL -o "$B/dl/$f" "https://release.files.ghostty.org/libghostty-vt/$V/$f"
done
minisign -V -P RWQlAjJC23149WL2sEpT/l0QKy7hMIFhYdQOFy0Z7z7PbneUgvlsnYcV -m "$B/dl/SHA256SUMS"
(cd "$B/dl" && sha256sum --ignore-missing -c SHA256SUMS)
tar -xzf "$B/dl/libghostty-vt-$V.tar.gz" -C "$B/src"; tar -xzf "$B/dl/libghostty-vt-$V-deps.tar.gz" -C "$B/src"
(cd "$B/src/libghostty-vt-$V" && mise x zig@0.17.1 -- zig build --prefix "$B/prefix" \
  --system "$B/src/libghostty-vt-$V-deps" -Doptimize=ReleaseFast)
```

Then rcvt, from the worktree; rebuild it whenever `rcvt.c` changes:

```sh
cc -O2 -Wall -Wextra -o "$B/rcvt" .claude/skills/verify/rcvt.c \
  $(PKG_CONFIG_PATH="$B/prefix/lib/pkgconfig" pkg-config --cflags --libs libghostty-vt) -lutil -Wl,-rpath,"$B/prefix/lib"
```

- libghostty-vt has a stable C ABI for the whole 1.x series. The build wants Zig 0.17 and stops
  with other minors. Use the tarballs of `release.files.ghostty.org`, not GitHub's tag archive,
  which builds the app.
- `minisign` is the system package (`sudo pacman -S minisign`).

### Usage

```
rcvt [-c COLS] [-r ROWS] [-t SECONDS] [-w SECONDS] [-m] [-i SCRIPT] -- command [args...]
```

- `-c`, `-r`: size (default 80x24). `-t`: total time limit (default 30 s), then SIGKILL to the
  command's process group. `-w`: timeout of each `wait` (default 10 s). `-m`: mute terminal, it
  answers no query.
- `-i SCRIPT`: actions, one per line, `#` for comments. rcvt parses the whole script before it
  starts the command: an error prints `rcvt: FILE:LINE: message` and exits with 2. The output keeps
  flowing during the actions; after the last one rcvt runs until the command exits or the time
  limit hits.
- Exit code: 0 when the command exits with 0, 124 at the time limit, 1 otherwise, 2 on usage and
  script errors. The header of `rcvt.c` documents every option and action.

Actions. TEXT is the rest of the line and accepts `\\ \n \r \t \e \xHH`; X and Y are cells, from 0.

| Action | Effect |
|---|---|
| `wait TEXT` | Waits until the screen contains TEXT. After `-w` seconds it prints a `wait failed: TEXT` snapshot and skips the rest of the script. |
| `idle MS`, `sleep MS` | Until MS ms pass without output; for MS ms. |
| `key SPEC [N]` | Presses a key N times. SPEC is `[ctrl+][alt+][shift+][super+]NAME`; NAME is one character or `enter tab backspace escape space up down left right home end page_up page_down insert delete f1`…`f12`. |
| `send TEXT` | Writes the bytes as they are: typed text, garbage, broken escape sequences. |
| `paste TEXT` | Pastes as Ghostty does, bracketed when the app enabled mode 2004. |
| `click X Y [BTN]`, `press X Y [BTN]`, `release X Y [BTN]`, `move X Y`, `drag X1 Y1 X2 Y2 [BTN]`, `scroll up\|down X Y [N]` | Mouse at the centre of the cell; BTN is `left` (default), `middle` or `right`. |
| `resize COLS ROWS` | Resizes the pty (the app gets SIGWINCH) and the terminal. |
| `signal NAME` | Sends a signal to the command's pid: TERM, INT, HUP, QUIT, KILL, CONT, STOP, TSTP, WINCH, USR1, USR2, ALRM, ABRT. |
| `hangup` | Closes the pty master, like a closed terminal window. Later input actions are skipped. |
| `snapshot LABEL` | Prints the state after 200 ms without output. |
| `cell X Y` | Prints the text and the stored style of a cell: `fg` and `bg` as `default`, `palette:N` or `#rrggbb`, then bold, italic, underline and inverse. |

The output starts with `=== pid N`, has one block per snapshot and a final snapshot (`end` or
`time limit`), and ends with `=== exit status=N`, `=== exit signal=N` or
`=== exit timeout after N s (SIGKILL)`. A snapshot:

```
=== snapshot LABEL
cursor x=.. y=.. visible=0|1 screen=primary|alternate replies=N
modes=1000,1002,1003,1004,1006,1015,2004 tty=raw|cbreak|cooked|closed
  0|first row
 10|eleventh row
```

- `modes=` lists the DEC private modes that are on among 1, 9, 1000, 1002, 1003, 1004, 1005, 1006,
  1015, 1016 and 2004 (`-` for none). A running ratacharm app has 1000, 1002, 1003, 1004, 1006,
  1015 and 2004 on.
- `tty=` is the pty's termios: `raw` while the app runs, `cooked` once the app has given the shell
  back, `closed` after `hangup`. After a clean exit the final snapshot reads `screen=primary`,
  `modes=-` and `tty=cooked`: anything else means the app left the shell broken.
- Rows are numbered `%3d|` from 0, and trailing blank rows are not printed.

## Running an app

Run from the worktree, so `bundle exec` uses its Gemfile:

```sh
cd <wt-path>
TERM=xterm-256color LANG=C.UTF-8 LC_ALL=C.UTF-8 timeout -s KILL 60 \
  "$B/rcvt" -c 60 -r 12 -t 20 -i <tmp>/script.rcvt -- bundle exec ruby -I <lib> app.rb > <tmp>/run.log 2>&1
```

- New code: `-I <wt-path>/lib`. Old code: `git -C <wt-path> archive -o <tmp>/old.tar origin/<base> lib`,
  extract the archive into `<tmp>/old` and pass `-I <tmp>/old/lib`. The defect must show with the
  old lib and disappear with the new one.
- With an old lib, Ruby prints `warning: already initialized constant Ratacharm::VERSION`: Bundler
  loads the worktree's `version.rb` through the gemspec, everything else comes from `-I`. To
  confirm which lib runs, print `$LOADED_FEATURES.find { |f| f.end_with?("/ratacharm.rb") }`.
  Do not use `source_location` on `draw`: `Component.inherited` prepends `VisibleArea`, so it
  always points to `component.rb`.
- Apps to start from: `examples/hello/app.rb` (space counts, q quits), `examples/gallery/app.rb`
  (every component; ctrl+t opens the theme picker), the other folders of `examples/`.

### Example: canvas_app.rb and canvas.rcvt

`canvas_app.rb`, in this folder, draws a Canvas with the bounds from the command line under a log
line, with the nord theme; a bound is a number or `nan`, `inf`, `-inf` (Ruby's `Float()` parses
neither `NaN` nor `Infinity`). `canvas.rcvt` waits for the first frame, reads the background of
cell (5, 2), clicks, lets the app redraw and quits with q. The pair verified ICH-335:

```sh
"$B/rcvt" -c 60 -r 12 -t 20 -i .claude/skills/verify/canvas.rcvt -- \
  bundle exec ruby -I <lib> .claude/skills/verify/canvas_app.rb 0 5e306
```

| Lib, bounds | Observed |
|---|---|
| new, default | Diagonal line, `cell 5,2` with `bg=#2e3440`, `log: clicked 17.5,59.09`, exit 0, final `screen=primary modes=- tty=cooked`. |
| new, `0 5e306` | Empty canvas with `bg=#2e3440`, the click is ignored (`log: no click`), exit 0, terminal restored. |
| old, `0 5e306` | `wait failed: log: no click` on an empty screen, then `timeout after 20 s (SIGKILL)`: the final snapshot keeps `screen=alternate`, the mouse modes and `tty=raw`. |

## Kitty graphics without a display

rcvt shows no images. For a change that touches Kitty graphics (image transmissions,
placeholder cells, out-of-band escapes) capture the bytes the app writes on a PTY and feed them
to kitty's own parser and graphics manager, headless, through `kitty +runpy` (kitty must be
installed; verified with 0.51.1). It is kitty's code, not its GPU: no window is drawn.

- `kitty_image_app.rb`: a gradient in a 20x10-cell image under `n=<count>`. `MODE=embed`
  (default) hosts Charming's `Image` in an `Embed`, so the transmission is registered while the
  view draws; `MODE=native` uses `Components::Image` with `register_transmit` in the dispatch.
  space redraws, q quits.
- `kitty_capture.rb <worktree> <lib> <out> [MODE] [NO_COLOR]`: runs the app with
  `bundle exec` on a PTY with `TERM=xterm-kitty` and saves one `.bin` per step (first frame,
  three redraws, resize, SIGTSTP, SIGCONT, a redraw, quit), printing transmissions, placements,
  placeholder cells and truecolour foregrounds per step.
- `kitty_replay.py`: feeds each `.bin` to kitty's `Screen` in 1 KB pieces, painting after each
  piece, and prints `image_rows_drawn`, the image rows kitty resolves.

```sh
O=$(mktemp -d "$HOME/.claude/tmp/verify.XXXXXX")
ruby .claude/skills/verify/kitty_capture.rb "$PWD" "$PWD/lib" "$O/out"
KITTY_REPLAY_DIR="$O/out" kitty +runpy \
  "import runpy; runpy.run_path('$PWD/.claude/skills/verify/kitty_replay.py', run_name='__main__')"
```

| Lib | Observed (ICH-372) |
|---|---|
| new | `1-first-frame transmits=1`, no transmission in the later steps; kitty resolves 10 of 10 rows after the first frame, the resize and SIGCONT. |
| old | `transmits=0` in every step, `image_rows_drawn=0`. |
| new, `NO_COLOR=1` | `transmits=0` and `placeholder_cells=0`: the `Image` shows its fallback (ICH-768). Before ICH-768: `transmits=1`, 200 placeholder cells with `truecolor_fg=0`, and kitty resolves 0 rows. |

- Without `bundle exec`, ruby loads charming from RubyGems instead of the Gemfile's fork: the
  capture script always goes through Bundler.
- A real window is still the final check: give the user
  `kitty --directory <wt-path> --hold env -u NO_COLOR bundle exec ruby -Ilib .claude/skills/verify/kitty_image_app.rb`.

## Traps

- Wait for a text that appears only after the action (`log: no click`, then `log: clicked`), not
  for a prefix that both screens share: `wait` returns at once when the text is already there.
- Let the app go idle before a `resize`. A resize sent right after the first frame, before the
  backend's first wait without input (about 50 ms), is missed until the next input, and that input
  still uses the old geometry (ICH-583). Put `idle 500` before `resize`, unless that race is what
  you verify.
- In raw mode ctrl+c is a key (`key ctrl+c`, byte 0x03): Charming quits on it when the app does not
  bind it. `signal INT` is a signal from outside. A draw that never returns ignores both, and only
  the SIGKILL of the time limit stops it.
- `signal` reaches the command's pid only. `bundle exec` execs ruby, so that pid is the app's. The
  time limit kills the whole process group.
- `signal TSTP` stops the app after it gives the shell back (`screen=primary tty=cooked`);
  `signal CONT` makes it take the terminal again and redraw.
- `key` follows a US layout: `key A` is shift+a and `key !` is shift+1.
- Without a mouse mode on, mouse actions send nothing, as on a real terminal. `paste` without mode
  2004 turns `\n` into `\r`.
- The snapshot is text only: it shows no cell width (use `cell` on wide glyphs) and no images
  (Kitty graphics: see «Kitty graphics without a display»).
- A test command that reads the pty from a shell must `exec` the reader: a child left in a
  background process group stops on SIGTTIN and reads nothing.

## What to try

- Keys: bound and unbound keys, Tab and the focus ring, Esc in overlays and modals, bursts
  (`key down 50`), alt and ctrl chords.
- Mouse: clicks, drags and the wheel on components and on pane borders, also after a `resize`.
- Text: `paste` into TextInput and TextArea (several lines, very long), garbage and broken escape
  sequences with `send`.
- Size: `resize` while the app draws, down to 1x1 and back, during the ErrorScreen.
- Lifecycle: the final snapshot after q and after ctrl+c, `signal TSTP` then `CONT`, `hangup` (the
  app must exit before the time limit), `-m` (no replies at startup), an exception in a controller
  (ErrorScreen).
- Themes and styles: `cell` on text, selection, focus and empty cells.
