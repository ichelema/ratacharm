# frozen_string_literal: true

module Ratacharm
  # Terminal backend for Charming's Runtime, backed by RatatuiRuby (crossterm).
  # Translates RatatuiRuby events into Charming::Events. Terminal ownership maps
  # onto RatatuiRuby's manual lifecycle: enter/leave_alt_screen become
  # init_terminal/restore_terminal; cursor and raw mode are crossterm's business.
  class Backend
    BUTTON_CODES = {"left" => 0, "middle" => 1, "right" => 2}.freeze
    KEY_NAMES = {"esc" => :escape}.freeze

    def read_event(timeout: nil)
      translate(RatatuiRuby.poll_event(timeout: timeout || 0.05))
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
      return Charming::Events::ResizeEvent.new(width: event.width, height: event.height) if event.resize?
      return Charming::Events::PasteEvent.new(text: event.content) if event.paste?
      return Charming::Events::FocusEvent.new(focused: true) if event.focus_gained?
      return Charming::Events::FocusEvent.new(focused: false) if event.focus_lost?

      nil # Event::None (timeout) and unmapped events
    end

    def key_event(event)
      return Charming::Events::KeyEvent.new(key: :tab, shift: true) if event.code == "back_tab"

      Charming::Events::KeyEvent.new(
        key: KEY_NAMES.fetch(event.code, event.code.to_sym),
        char: event.char,
        ctrl: event.ctrl?,
        alt: event.alt?,
        shift: event.shift?
      )
    end

    # Maps RatatuiRuby mouse kinds onto Charming's terminal button codes
    # (0-2 buttons, 3 release/none, 64/65 scroll — see Events::MOUSE_BUTTON_MAP).
    def mouse_event(event)
      attrs =
        case event.kind
        when "down" then {button: button_code(event)}
        # Charming's terminal convention: releases carry button code 3, never the
        # original button — passing it through makes click? true and doubles clicks.
        when "up" then {button: 3, release: true}
        when "drag" then {button: button_code(event), motion: true}
        when "moved" then {button: 3, motion: true}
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
