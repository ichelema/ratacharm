# frozen_string_literal: true

module Ratacharm
  module Components
    # Single-line text input. Mirrors Charming's TextInput semantics: printable
    # characters insert at the cursor (captures_text? routes them here before
    # key bindings), enter → Result.submitted(value), arrows/home/end move,
    # backspace/delete edit, paste strips control characters, `masked:` renders
    # asterisks.
    #
    # The terminal cursor is drawn via frame.set_cursor_position, but only when
    # `focused` is set — the component cannot see the focus ring, so the
    # controller keeps it in sync in `show`:
    #
    #   query.focused = focus.current == :query
    class TextInput < Component
      attr_reader :value, :cursor
      attr_accessor :focused

      def initialize(value: "", placeholder: "", masked: false, **assigns)
        super(**assigns)
        @value = value.dup
        @placeholder = placeholder
        @masked = masked
        @cursor = @value.length
        @focused = false
      end

      def value=(value)
        @value = value.dup
        @cursor = @cursor.clamp(0, @value.length)
      end

      # Free-typed characters belong to this component while it is focused.
      def captures_text?
        true
      end

      def handle_key(event)
        return Result.handled if character_event?(event) && insert(event.char)

        case Charming.key_of(event)
        when :enter then Result.submitted(value)
        when :left then move_cursor(-1)
        when :right then move_cursor(+1)
        when :home then place_cursor(0)
        when :end then place_cursor(value.length)
        when :backspace then delete_before_cursor
        when :delete then delete_at_cursor
        end
      end

      # Pane-local click places the cursor at the clicked column.
      def handle_mouse(event)
        return nil unless event.respond_to?(:click?) && event.click?

        place_cursor(event.x)
      end

      # Newlines and control characters are stripped — single-line input.
      def handle_paste(event)
        sanitized = event.text.to_s.gsub(/[[:cntrl:]]/, "")
        insert(sanitized) unless sanitized.empty?
        Result.handled
      end

      def draw(frame, area)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: display_text), area)
        frame.set_cursor_position(area.x + cursor.clamp(0, area.width - 1), area.y) if focused
      end

      private

      def display_text
        return @placeholder if value.empty?

        @masked ? "*" * value.length : value
      end

      def character_event?(event)
        event.respond_to?(:char) && event.char && event.char.length == 1 &&
          !event.char.match?(/[[:cntrl:]]/)
      end

      def insert(text)
        @value = value[0...cursor] + text + value[cursor..]
        @cursor += text.length
      end

      def move_cursor(delta)
        place_cursor(cursor + delta)
      end

      def place_cursor(position)
        @cursor = position.clamp(0, value.length)
        Result.handled
      end

      def delete_before_cursor
        return Result.handled if cursor.zero?

        @value = value[0...cursor - 1] + value[cursor..]
        @cursor -= 1
        Result.handled
      end

      def delete_at_cursor
        return Result.handled if cursor >= value.length

        @value = value[0...cursor] + value[cursor + 1..]
        Result.handled
      end
    end
  end
end
