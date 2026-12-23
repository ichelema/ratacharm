# frozen_string_literal: true

require_relative "text_input"

module Ratacharm
  module Components
    # Multiline text editor, mirroring Charming's TextArea. Enter inserts a
    # newline, as do shift+enter, ctrl+j and ctrl+n; with `enter_newline: false`
    # plain enter stays unhandled for a host (a Form, a submit binding). There is
    # no built-in submit key: the controller reads `value` when it needs it.
    # captures_text? routes printable characters here while focused; arrows
    # cross line boundaries, up/down keep the column the vertical run started
    # from, page up/down move the view and the cursor by a page, backspace/delete
    # join lines. Moves and deletions step over whole graphemes.
    #
    # Mouse: a click places the cursor (display-width aware); the wheel scrolls
    # the view and drags the cursor along only when it would leave it, like vim.
    # The view scrolls both ways to keep the cursor visible. Pastes and value=
    # normalize CRLF, turn tabs into spaces and drop other control characters;
    # value= moves the cursor to the end. As in Charming, `cursor:` (a
    # character offset into value), `offset:` (top row) and `preferred_column:`
    # seed the state and the readers of the same names expose it; the pane
    # decides the size (no `width:`/`height:`).
    #
    #   slot(:notes) { Ratacharm::Components::TextArea.new(placeholder: "notes…") }
    #   key "ctrl+s", :save # save reads notes.value
    class TextArea < Component
      include TextInput::Editing

      WHEEL = 3
      # ponytail: a fixed four spaces, not tab stops; align to stops if pasted tables matter.
      TAB = "    "

      attr_reader :cursor_row, :cursor_col, :offset, :preferred_column

      def initialize(value: "", placeholder: "", cursor: nil, offset: 0, preferred_column: nil, enter_newline: true, **assigns)
        super(**assigns)
        @placeholder = placeholder
        @enter_newline = enter_newline
        @height = 10 # rows per page until the first draw measures the pane
        self.value = value
        place_at(cursor) if cursor
        @offset = offset
        @preferred_column = preferred_column
      end

      def value
        @lines.join("\n")
      end

      def value=(text)
        @lines = sanitize(text).split("\n", -1)
        @lines = [""] if @lines.empty?
        place(@lines.length - 1, @lines.last.length)
        @offset = @left = 0
      end

      # The cursor as a character offset into value.
      def cursor
        @lines.first(cursor_row).sum { |line| line.length + 1 } + cursor_col
      end

      # Free-typed characters belong to this component while it is focused.
      def captures_text?
        true
      end

      def handle_key(event)
        return insert("\n") if newline?(event)
        return insert(event.char) if character_event?(event)

        case Charming.key_of(event)
        when :left then move_left
        when :right then move_right
        when :up then move_vertical(-1)
        when :down then move_vertical(+1)
        when :home then place(cursor_row, 0)
        when :end then place(cursor_row, current_line.length)
        when :page_up then page(-@height)
        when :page_down then page(+@height)
        when :backspace then delete_before
        when :delete then delete_at
        end
      end

      # Pane-local click places the cursor (scroll-aware); the wheel scrolls.
      def handle_mouse(event)
        return wheel((event.button_name == :scroll_up) ? -WHEEL : WHEEL) if event.respond_to?(:scroll?) && event.scroll?
        return nil unless event.respond_to?(:click?) && event.click?

        row = (offset + event.y).clamp(0, @lines.length - 1)
        place(row, boundary_at(@lines[row], @left + event.x).first)
      end

      def handle_paste(event)
        text = sanitize(event.text)
        insert(text) unless text.empty?
        Result.handled
      end

      def draw(frame, area)
        return if area.width <= 0 || area.height <= 0 # negative: narrow-terminal pane math

        @height = area.height
        x = columns(current_line[0...cursor_col])
        @offset = follow(offset, cursor_row, @height, @lines.length)
        @left = follow(@left, x, area.width, columns(current_line) + (focused ? 1 : 0)) # the cursor's cell
        frame.render_widget(paragraph, area)
        frame.set_cursor_position(area.x + x - @left, area.y + cursor_row - offset) if focused
      end

      private

      def paragraph
        if value.empty?
          RatatuiRuby::Widgets::Paragraph.new(text: Ansi.paragraph_text(@placeholder), style: theme_style(:muted, {fg: :dark_gray}))
        else
          visible = @lines[offset, @height].map { |line| from_column(line, @left) }
          RatatuiRuby::Widgets::Paragraph.new(text: visible.join("\n"), **focus_kwargs)
        end
      end

      def current_line
        @lines[cursor_row]
      end

      # CRLF and lone CR become newlines, tabs spaces; other control characters go.
      # Byte reads read as UTF-8 (Ansi.utf8).
      def sanitize(text)
        Ansi.utf8(text.to_s).gsub(/\r\n?/, "\n").gsub("\t", TAB).gsub(/[^\n[:print:]]/, "")
      end

      # Charming's newline chords: enter (unless enter_newline: false),
      # shift+enter, ctrl+j, ctrl+n.
      def newline?(event)
        key = Charming.key_of(event)
        return @enter_newline || (event.respond_to?(:shift) && event.shift) if key == :enter

        %i[j n].include?(key) && event.respond_to?(:ctrl) && event.ctrl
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
        place(cursor_row + parts.length - 1, end_col)
      end

      def move_left
        if cursor_col.positive?
          place(cursor_row, previous_boundary(current_line, cursor_col))
        elsif cursor_row.positive?
          place(cursor_row - 1, @lines[cursor_row - 1].length)
        else
          Result.handled
        end
      end

      def move_right
        if cursor_col < current_line.length
          place(cursor_row, next_boundary(current_line, cursor_col))
        elsif cursor_row < @lines.length - 1
          place(cursor_row + 1, 0)
        else
          Result.handled
        end
      end

      # Up/down aim at the display column the cursor had when the run began.
      def move_vertical(rows)
        @preferred_column ||= columns(current_line[0...cursor_col])
        @cursor_row = (cursor_row + rows).clamp(0, @lines.length - 1)
        @cursor_col = boundary_at(current_line, @preferred_column).first
        Result.handled
      end

      def page(rows)
        @offset = (offset + rows).clamp(0, max_offset)
        move_vertical(rows)
      end

      def wheel(rows)
        @offset = (offset + rows).clamp(0, max_offset)
        move_vertical(cursor_row.clamp(offset, offset + @height - 1) - cursor_row)
      end

      def max_offset
        [@lines.length - @height, 0].max
      end

      # Any horizontal placement (typing, clicks, left/right) ends a vertical run.
      def place(row, col)
        @cursor_row = row.clamp(0, @lines.length - 1)
        @cursor_col = col.clamp(0, current_line.length)
        @preferred_column = nil
        Result.handled
      end

      # Charming's flat cursor offset → row and column.
      def place_at(position)
        head = value[0, position.clamp(0, value.length)].split("\n", -1)
        place([head.length - 1, 0].max, head.last.to_s.length)
      end

      def delete_before
        if cursor_col.positive?
          from = previous_boundary(current_line, cursor_col)
          @lines[cursor_row] = current_line[0...from] + current_line[cursor_col..]
          place(cursor_row, from)
        elsif cursor_row.positive?
          join_col = @lines[cursor_row - 1].length
          @lines[cursor_row - 1] += @lines.delete_at(cursor_row)
          place(cursor_row - 1, join_col)
        else
          Result.handled
        end
      end

      def delete_at
        if cursor_col < current_line.length
          @lines[cursor_row] = current_line[0...cursor_col] + current_line[next_boundary(current_line, cursor_col)..]
        elsif cursor_row < @lines.length - 1
          @lines[cursor_row] += @lines.delete_at(cursor_row + 1)
        end
        place(cursor_row, cursor_col)
      end
    end
  end
end
