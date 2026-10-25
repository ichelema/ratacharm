# frozen_string_literal: true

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

    def initialize
      @mouse_motion = :drag
    end

    # Runtime#setup_terminal hands over the app's mouse_motion. crossterm's mouse
    # capture always reports hover moves; without the :all opt-in they are dropped,
    # like Charming's TTY, which never enables hover tracking then.
    def enable_mouse_tracking(motion: :drag)
      @mouse_motion = motion
    end

    def disable_mouse_tracking = nil

    def read_event(timeout: nil)
      return size_event if @resized

      event, @peeked = @peeked, nil
      event || translate(RatatuiRuby.poll_event(timeout: timeout || 0.05))
    end

    # Charming's EventLoop drains a held key's auto-repeat while this is true
    # (coalesce_input). The peeked event is what the next read_event returns.
    def input_pending?
      return true if @resized

      @peeked ||= translate(RatatuiRuby.poll_event(timeout: 0.0))
      !@peeked.nil?
    end

    # Runtime#suspend (SIGTSTP) calls this before stopping the process.
    def suspend = leave_alt_screen

    # Runtime#resume (SIGCONT) calls this, then notify_resize for the repaint.
    def resume = enter_alt_screen

    # The next read_event reports the current size, so the runtime repaints.
    def notify_resize
      @resized = true
    end

    def size
      Size.from(RatatuiRuby.get_terminal_size)
    end

    def enter_alt_screen
      RatatuiRuby.init_terminal unless RatatuiRuby.terminal_active?
    end

    def leave_alt_screen
      RatatuiRuby.restore_terminal if RatatuiRuby.terminal_active?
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

    def clear = nil

    def move_cursor(_row, _column) = nil

    private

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

    # Normalizes get_terminal_size's return shape to [width, height].
    module Size
      def self.from(value)
        return [value.width, value.height] if value.respond_to?(:width)
        return [value[:width], value[:height]] if value.is_a?(Hash)

        value
      end
    end
  end
end
