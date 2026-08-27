# frozen_string_literal: true

module Ratacharm
  module Components
    # Multiline text editor. Like TextInput but enter inserts a newline instead
    # of submitting — there is no built-in submit key: the controller reads
    # `value` when it needs it (bind a key or a button for that).
    # captures_text? routes printable characters here while focused; arrows
    # cross line boundaries, backspace/delete join lines, paste keeps newlines.
    # The view scrolls vertically to keep the cursor visible.
    #
    # ponytail: no desired-column memory on up/down (col just clamps) and no
    # horizontal scroll for lines wider than the pane; add when they itch.
    class TextArea < Component
      attr_reader :cursor_row, :cursor_col

      def initialize(value: "", placeholder: "", **assigns)
        super(**assigns)
        @placeholder = placeholder
        self.value = value
      end

      def value
        @lines.join("\n")
      end

      def value=(text)
        @lines = text.split("\n", -1)
        @lines = [""] if @lines.empty?
        @cursor_row = @lines.length - 1
        @cursor_col = @lines[@cursor_row].length
        @scroll = 0
      end

      # Free-typed characters belong to this component while it is focused.
      def captures_text?
        true
      end

      def handle_key(event)
        return insert(event.char) if character_event?(event)

        case Charming.key_of(event)
        when :enter then insert("\n")
        when :left then move_left
        when :right then move_right
        when :up then move_row(-1)
        when :down then move_row(+1)
        when :home then place(cursor_row, 0)
        when :end then place(cursor_row, current_line.length)
        when :backspace then delete_before
        when :delete then delete_at
        end
      end

      # Pane-local click places the cursor (scroll-aware).
      def handle_mouse(event)
        return nil unless event.respond_to?(:click?) && event.click?

        place(@scroll + event.y, event.x)
      end

      # Newlines survive (CRLF normalized); other control characters stripped.
      def handle_paste(event)
        sanitized = event.text.to_s.gsub(/\r\n?/, "\n").gsub(/[^\n[:print:]]/, "")
        insert(sanitized) unless sanitized.empty?
        Result.handled
      end

      def draw(frame, area)
        @scroll = cursor_row if cursor_row < @scroll
        @scroll = cursor_row - area.height + 1 if cursor_row >= @scroll + area.height
        frame.render_widget(
          RatatuiRuby::Widgets::Paragraph.new(text: display_text, scroll: [@scroll, 0], **focus_kwargs),
          area
        )
        return unless focused

        frame.set_cursor_position(
          area.x + cursor_col.clamp(0, area.width - 1), area.y + cursor_row - @scroll
        )
      end

      private

      def current_line
        @lines[cursor_row]
      end

      def display_text
        value.empty? ? @placeholder : value
      end

      def character_event?(event)
        event.respond_to?(:char) && event.char && event.char.length == 1 &&
          !event.char.match?(/[[:cntrl:]]/)
      end

      # Multiline-aware insert at the cursor (single chars, newlines, pastes).
      def insert(text)
        head = current_line[0...cursor_col]
        tail = current_line[cursor_col..]
        parts = text.split("\n", -1)
        parts[0] = head + parts[0]
        end_col = parts.last.length
        parts[-1] = parts[-1] + tail
        @lines[cursor_row, 1] = parts
        @cursor_row += parts.length - 1
        @cursor_col = end_col
        Result.handled
      end

      def move_left
        if cursor_col.positive?
          place(cursor_row, cursor_col - 1)
        elsif cursor_row.positive?
          place(cursor_row - 1, @lines[cursor_row - 1].length)
        else
          Result.handled
        end
      end

      def move_right
        if cursor_col < current_line.length
          place(cursor_row, cursor_col + 1)
        elsif cursor_row < @lines.length - 1
          place(cursor_row + 1, 0)
        else
          Result.handled
        end
      end

      def move_row(delta)
        place(cursor_row + delta, cursor_col)
      end

      def place(row, col)
        @cursor_row = row.clamp(0, @lines.length - 1)
        @cursor_col = col.clamp(0, current_line.length)
        Result.handled
      end

      def delete_before
        if cursor_col.positive?
          @lines[cursor_row] = current_line[0...cursor_col - 1] + current_line[cursor_col..]
          @cursor_col -= 1
        elsif cursor_row.positive?
          join_col = @lines[cursor_row - 1].length
          @lines[cursor_row - 1] += @lines.delete_at(cursor_row)
          @cursor_row -= 1
          @cursor_col = join_col
        end
        Result.handled
      end

      def delete_at
        if cursor_col < current_line.length
          @lines[cursor_row] = current_line[0...cursor_col] + current_line[cursor_col + 1..]
        elsif cursor_row < @lines.length - 1
          @lines[cursor_row] += @lines.delete_at(cursor_row + 1)
        end
        Result.handled
      end
    end
  end
end
