# frozen_string_literal: true

require "io/console"
require "io/nonblock" unless Gem.win_platform?

module Ratacharm
  # Terminal backend for Charming's Runtime, backed by RatatuiRuby (crossterm).
  # Translates RatatuiRuby events into Charming::Events. Terminal ownership maps
  # onto RatatuiRuby's manual lifecycle: enter/leave_alt_screen become
  # init_terminal/restore_terminal, and so do resume/suspend (SIGCONT/SIGTSTP);
  # cursor and raw mode are crossterm's business.
  class Backend
    BUTTON_CODES = {"left" => 0, "middle" => 1, "right" => 2}.freeze
    KEY_NAMES = {"esc" => :escape, " " => :space}.freeze
    # Charming's TTY names for ctrl+\ and ctrl+]; crossterm reads their legacy
    # control codes on Unix as ctrl+4 and ctrl+5.
    CTRL_NAMES = {"4" => :backslash, "\\" => :backslash, "5" => :square_close, "]" => :square_close}.freeze
    # Printable chars Charming's TTY attaches to named keys (KeyNormalizer#printable_char).
    KEY_CHARS = {"enter" => "\n", "tab" => "\t", " " => " "}.freeze
    # ioctl that counts the bytes waiting on a tty: macOS/BSD, else Linux.
    FIONREAD = RUBY_PLATFORM.match?(/darwin|bsd/) ? 0x4004667F : 0x541B
    # ioctl that reads the tty's whole winsize, pixel size included: macOS/BSD, else Linux.
    TIOCGWINSZ = RUBY_PLATFORM.match?(/darwin|bsd/) ? 0x40087468 : 0x5413
    # Button-event tracking without any-event tracking: moves are reported only
    # while a button is held. ?1003l alone would stop clicks too: terminals keep
    # one mouse tracking mode, which ?1003l turns off.
    BUTTON_EVENT_TRACKING = "\e[?1003l\e[?1002h"

    def initialize
      @mouse_motion = :drag
    end

    # Runtime#setup_terminal hands over the app's mouse_motion, right after
    # enter_alt_screen. Without the :all opt-in hover moves are dropped, and the
    # terminal stops sending them, like Charming's TTY, which never enables them.
    def enable_mouse_tracking(motion: :drag)
      @mouse_motion = motion
      track_buttons_only
    end

    def disable_mouse_tracking = nil

    # Runtime#setup_terminal calls this last. SIGWINCH alone tells of a resize
    # that is back at the old size when the backend looks (ICH-799). The trap
    # takes the signal from crossterm, which must not see it: given a resize and a
    # key in one read, crossterm 0.29 returns the resize and leaves the key on the
    # tty until more bytes come (ICH-589). crossterm sets its own handler in its
    # first poll_event, so that comes first, and a key it reads is kept.
    def install_resize_handler
      return unless crossterm_tty?

      @peeked = translate(poll_now(0.0))
      @previous_winch = Signal.trap("WINCH") do |signal|
        @resized = true
        @previous_winch.call(signal) if @previous_winch.respond_to?(:call)
      end || "DEFAULT" # nil: a handler Ruby did not set (crossterm's)
    rescue EOFError, SystemCallError, RuntimeError
      # A hangup, no /dev/tty, an I/O error in crossterm. Runtime#run saves the
      # session and restores the terminal only from its event loop on: the first
      # read meets the error again there.
      nil
    end

    # Runtime#restore_terminal calls this first.
    def restore_resize_handler
      Signal.trap("WINCH", @previous_winch) if @previous_winch
      @previous_winch = nil
    end

    # A resize goes before the input that ended the wait, and before an event kept
    # from an earlier read: the app would handle a click at the old size.
    def read_event(timeout: nil)
      raise @resume_error if @resume_error

      @resized = true if @peeked && crossterm_tty? && winsize_changed?
      @peeked ||= translate(poll(timeout || 0.05)) unless @resized
      # On SIGCONT the main thread can get here before resume's trap, with no
      # terminal to size or draw. Not a loop: a process SIGSTOP cannot stop (pid 1
      # of a container) gets no SIGCONT, and must still quit on SIGTERM.
      sleep(0.05) if @suspended
      return if @suspended
      return size_event if @resized

      event, @peeked = @peeked, nil
      event
    end

    # Charming's EventLoop drains a held key's auto-repeat while this is true
    # (coalesce_input). The peeked event is what the next read_event returns.
    # Events the app never sees (a hover without :all, the sideways wheel) are
    # skipped: one of them ended the drain.
    def input_pending?
      raise @resume_error if @resume_error
      return true if @resized

      until @peeked
        event = poll(0.0)
        return false if event.none?

        @peeked = translate(event)
      end
      true
    end

    # Patches::DeferredSuspend asks this on a SIGTSTP and on a SIGCONT. Their traps
    # can run inside read_crossterm, while the shell's tty is nonblocking: *signal*
    # then comes again when the read ends. Of two in one read the last one counts, as
    # for the kernel.
    def signal_after_read?(signal)
      @signal_pending = (signal if @reading)
      @reading
    end

    # Runtime#suspend (SIGTSTP) calls this before stopping the process.
    def suspend
      @suspended = true
      leave_alt_screen
    end

    # Runtime#resume (SIGCONT) calls this, then notify_resize for the repaint.
    # A failure raises in the trap, inside whatever the main thread runs: when
    # Runtime#process rescues it, the app would go on with no terminal, so every
    # later read raises it again, and so does leave_alt_screen, where every
    # runtime ends: an app that rescues it and quits still fails with it.
    def resume
      enter_alt_screen
      track_buttons_only
      @suspended = false
    rescue => error
      @resume_error = error
      raise
    end

    # The next read_event reports the current size, so the runtime repaints.
    def notify_resize
      @resized = true
    end

    # The app knows the size it gets here (Runtime#initialize, a ResizeEvent), so
    # the waits compare the tty with this one.
    def size
      winsize_changed? if crossterm_tty?
      rect = RatatuiRuby.get_terminal_size
      [rect.width, rect.height]
    end

    # init_terminal marks the session active and turns raw mode on before its
    # first write. When a write fails (stdout on /dev/full, a closed pipe), raw
    # mode stays on and restore_terminal finds no terminal to undo: the tty gets
    # back its own mode here, and the session ends. crossterm still takes raw mode
    # as on for the rest of the process (not on Windows), and the next
    # init_terminal leaves the tty as it is: raw! covers that start (ICH-770).
    def enter_alt_screen
      return if RatatuiRuby.terminal_active?

      mode = console_mode
      RatatuiRuby.init_terminal
      quietly { tty&.raw! } unless Gem.win_platform?
      @any_motion = true
    rescue => error
      quietly { console.console_mode = mode if mode }
      quietly { RatatuiRuby.restore_terminal }
      raise error
    end

    def leave_alt_screen
      RatatuiRuby.restore_terminal if RatatuiRuby.terminal_active?
      raise @resume_error if @resume_error
    end

    # Out-of-band escape (Kitty image transmit, clipboard, notification):
    # written raw to stdout, bypassing ratatui's cell pipeline — the terminal
    # consumes it without occupying cells.
    def write_escape(sequence)
      $stdout.write(sequence.respond_to?(:payload) ? sequence.payload : sequence.to_s)
      $stdout.flush
    end

    # Owned by crossterm inside the RatatuiRuby session.
    def show_cursor = nil

    def hide_cursor = nil

    # Renderer#invalidate wipes the screen: the runtime calls both on a resize,
    # and only that one on a SIGCONT.
    def clear = nil

    def move_cursor(_row, _column) = nil

    private

    # On a hung-up tty crossterm 0.29 spins forever on read() without the GVL, so
    # no signal trap runs and the session is never saved. The wait happens in
    # Ruby, where signals interrupt it, and crossterm runs only when it has
    # something to read: bytes on the tty, or events left from its last read. A
    # hangup raises EOFError: Runtime#run's ensure saves the session and
    # restores the terminal.
    def poll(timeout)
      return RatatuiRuby.poll_event(timeout: timeout) unless crossterm_tty?

      ready = @buffered || tty.wait_readable(timeout)
      # Not ||=, which would write over a signal that comes during the check.
      @resized = ready = true if !@resized && winsize_changed?
      ready ? poll_now(timeout) : RatatuiRuby::Event::None.new
    end

    # ponytail: a hangup between this check and poll_event still spins crossterm
    # (only while input arrives); gone once crossterm/ratatui_ruby fix it upstream:
    # https://github.com/crossterm-rs/crossterm/issues/793
    def poll_now(timeout)
      deadline = now + timeout
      loop do
        raise EOFError, "terminal hung up" if hung_up?

        event = read_crossterm
        @buffered = !event.none?
        return event if @buffered || !tty.wait_readable(0) || now >= deadline

        # Either the next piece of a paste came after crossterm's last read, or
        # crossterm left bytes there (it reads 1 KB at a time and the rest only once
        # more come). The tty is ready in both cases, so no wait on it can tell: a
        # pause this short keeps the paste fast and does not spin.
        sleep(0.001)
      end
    end

    # Nonblocking only for the read: crossterm 0.29 reads the tty until it has an
    # event, and after the start of a sequence (Alt+[ sends "\e[") it blocked there
    # until the next byte, with no timers and no signals (ICH-632,
    # https://github.com/crossterm-rs/crossterm/issues/1223). The flag belongs to
    # the open file, most often the shell's and $stdout's too. A SIGSTOP or SIGKILL
    # inside the read leaves it on: some microseconds, but up to some 100 ms while
    # a busy thread keeps the main one waiting for its turn. bash and zsh turn it off.
    def read_crossterm
      @reading = true
      tty.nonblock { RatatuiRuby.poll_event(timeout: 0.0) }
    ensure
      @reading = false
      Process.kill(@signal_pending, Process.pid) if @signal_pending
    end

    def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    # Whether crossterm reads the tty: it holds it in raw mode (no echo). Not on
    # Windows, where IO.select can't wait on the console, nor on RatatuiRuby's
    # test terminal, whose inject_test_event queue lives inside poll_event. Once
    # true it stays: on SIGCONT the app can read before resume's trap, while the tty
    # still has the shell's echo.
    def crossterm_tty?
      @crossterm_tty ||= !Gem.win_platform? && !tty.nil? && !tty.echo?
    rescue SystemCallError # hung up (EIO): the tty path reports it
      true
    end

    # A tty that reads as ready with no bytes (or EIO, after a hangup) is closed.
    def hung_up?
      return false unless tty.wait_readable(0)

      count = [0].pack("i")
      tty.ioctl(FIONREAD, count)
      count.unpack1("i").zero?
    rescue Errno::EIO
      true
    end

    # Sees the resizes the trap misses: one before it was set, all of them once a
    # trap of the app took its place, and those of a tty that is not the
    # controlling one, which send no signal. poll then lets crossterm take a
    # resize it queued before the trap, while no key waits: with a key in the same
    # wait crossterm returns the resize and, its epoll being edge-triggered, never
    # reads the key until more bytes come (ICH-589). The kernel sends SIGWINCH
    # when any field changes, so the pixel size counts too (IO#winsize has only
    # rows and columns).
    def winsize_changed?
      winsize = [0, 0, 0, 0].pack("S4")
      tty.ioctl(TIOCGWINSZ, winsize)
      previous, @winsize = @winsize, winsize
      !previous.nil? && previous != @winsize
    rescue SystemCallError # not a tty, or hung up: the next wait reports it
      false
    end

    # What crossterm reads: fd 0 when it is a tty, /dev/tty otherwise; nil with
    # no controlling terminal. A fresh IO has no Ruby read buffer that would make
    # it look ready.
    def tty
      return @tty if defined?(@tty)

      @tty = IO.for_fd(0, autoclose: false).then { |stdin| stdin.tty? ? stdin : File.open("/dev/tty") }
    rescue Errno::ENXIO
      @tty = nil
    end

    # What crossterm puts in raw mode: the tty on POSIX, CONIN$ on Windows
    # whatever fd 0 is (IO.console reads CONIN$ there); nil without one.
    def console = Gem.win_platform? ? IO.console : tty

    def console_mode
      console&.console_mode
    rescue SystemCallError # no /dev/tty (EACCES in a sandbox)
      nil
    end

    # init_terminal's mouse capture (crossterm's EnableMouseCapture) turns on
    # any-event tracking too: every move sent a report, which ended
    # coalesce_input's drain of a held key, and the reports on the way at exit
    # landed in the shell's input. Only after this backend's own init_terminal on
    # a tty crossterm reads: Windows has no such modes (the console API), and
    # RatatuiRuby's test terminal is not the terminal of whoever runs the specs.
    def track_buttons_only
      return unless @any_motion && @mouse_motion != :all && crossterm_tty?

      @any_motion = false
      write_escape(BUTTON_EVENT_TRACKING)
    rescue ThreadError
      # resume's trap ran while the main thread was inside a $stdout write, whose
      # lock Ruby won't take twice: fd 1 itself, where crossterm just wrote.
      IO.for_fd(1, autoclose: false).syswrite(BUTTON_EVENT_TRACKING)
    end

    # A failed cleanup must not hide the error that started it.
    def quietly
      yield
    rescue
      nil
    end

    def translate(event)
      return key_event(event) if event.key?
      return mouse_event(event) if event.mouse?
      return resize_event(event) if event.resize?
      return Charming::Events::PasteEvent.new(text: event.content) if event.paste?
      return Charming::Events::FocusEvent.new(focused: true) if event.focus_gained?
      return Charming::Events::FocusEvent.new(focused: false) if event.focus_lost?

      nil # Event::None (timeout) and unmapped events
    end

    # Mirrors Charming's TTY normalization (KeyNormalizer + ModifiedKeyParser), so
    # bindings and components see the same events on both backends:
    # - a character never carries shift (the char encodes it: "G", "?");
    # - ctrl chords carry no char (ctrl+a → key :a, ctrl) — shortcuts, not text;
    # - alt chords keep the char, like Charming's ESC-prefixed alt;
    # - space is :space; enter/tab/space carry their printable char.
    def key_event(event)
      code = event.code
      ctrl = event.ctrl?
      alt = event.alt?
      ctrl = alt = false if ctrl && alt && altgr_char?(code)
      return Charming::Events::KeyEvent.new(key: :tab, ctrl: ctrl, alt: alt, shift: true) if code == "back_tab"

      text = event.text?
      Charming::Events::KeyEvent.new(
        key: key_name(code, ctrl),
        char: ctrl ? nil : KEY_CHARS.fetch(code) { code if text },
        ctrl: ctrl,
        alt: alt,
        shift: !text && event.shift?
      )
    end

    # Keeps ratatui's buffer in step with the event: a no-op on crossterm (which
    # autoresizes on draw), it resizes the headless test terminal. The event
    # carries the size ratatui draws at: on Windows crossterm's payload can differ.
    def resize_event(event)
      RatatuiRuby.resize_terminal(event.width, event.height)
      size_event
    end

    def size_event
      @resized = false
      width, height = size
      Charming::Events::ResizeEvent.new(width: width, height: height)
    end

    # Windows has no AltGr modifier: crossterm reports AltGr+ò as "@" with
    # ctrl+alt, and a real ctrl+alt+key the same way (the key's plain char).
    # ASCII letters, digits and space stay chords; other chars are text, as
    # Charming's TTY reads them, the no-break space some layouts type with AltGr
    # included. Unix terminals translate AltGr themselves.
    def altgr_char?(code)
      Gem.win_platform? && code.match?(/\A[[:print:]&&[^A-Za-z0-9 ]]\z/)
    end

    def key_name(code, ctrl)
      return KEY_NAMES.fetch(code) if KEY_NAMES.key?(code)
      return CTRL_NAMES.fetch(code) if ctrl && CTRL_NAMES.key?(code)
      return code.downcase.to_sym if ctrl && code.length == 1 # ctrl+shift+a reads as ctrl+a, as on a TTY

      code.to_sym
    end

    # Maps RatatuiRuby mouse kinds onto Charming's terminal button codes
    # (0-2 buttons, 3 release/none, 64/65 scroll — see Events::MOUSE_BUTTON_MAP).
    # The horizontal wheel is dropped: Charming reads its codes (66/67) as
    # scroll_up/scroll_down, so a sideways swipe would scroll lists vertically.
    def mouse_event(event)
      attrs =
        case event.kind
        when "down" then {button: button_code(event)}
        # Charming's terminal convention: releases carry button code 3, never the
        # original button — passing it through makes click? true and doubles clicks.
        when "up" then {button: 3, release: true}
        when "drag" then {button: button_code(event), motion: true}
        when "moved" then {button: 3, motion: true} if @mouse_motion == :all
        when "scroll_up" then {button: 64}
        when "scroll_down" then {button: 65}
        end
      return nil unless attrs

      modifiers = event.modifiers || []
      Charming::Events::MouseEvent.new(
        x: event.x, y: event.y,
        ctrl: modifiers.include?("ctrl"),
        alt: modifiers.include?("alt"),
        shift: modifiers.include?("shift"),
        **attrs
      )
    end

    def button_code(event)
      BUTTON_CODES.fetch(event.button, 0)
    end
  end
end
