# frozen_string_literal: true

module Ratacharm
  module Components
    # Single-line text input, mirroring Charming's TextInput: printable characters
    # insert at the cursor (captures_text? routes them here before key bindings),
    # enter → Result.submitted(value), left/right/home/end move, backspace/delete
    # edit. Options: `placeholder:` (drawn muted while the value is empty),
    # `masked: true` (asterisks, for passwords), `cursor:` (initial offset,
    # default the end) and `history: [...]` (most recent last: up/down recall
    # earlier values, down past the newest restores the draft; append to the
    # array to grow it). The pane decides the size: Charming's `width:` is not
    # needed.
    #
    # Moves and deletions step over whole graphemes (an accented letter, an
    # emoji family); the cursor and clicks map through display width, and the
    # text scrolls horizontally to keep the cursor in view. Pastes and value=
    # turn tabs into spaces and drop newlines and other control characters.
    # `value` returns a copy: change the text with value=, which moves the
    # cursor to the end.
    #
    # The terminal cursor is drawn via frame.set_cursor_position, but only when
    # `focused` is set — synced automatically by ControllerHelpers#draw from
    # the focus ring (assign name == slot name). The pane needs one row:
    #
    #   slot(:name) { Ratacharm::Components::TextInput.new(placeholder: "your name") }
    #   on_submit :name, :greet # greet(value)
    class TextInput < Component
      # Grapheme and display-column arithmetic, shared with TextArea. Offsets
      # count characters (String#length); columns count terminal cells, measured
      # per grapheme with RatatuiRuby::Text.width — the way ratatui lays text out.
      module Editing
        private

        def columns(text)
          text.each_grapheme_cluster.sum { |grapheme| RatatuiRuby::Text.width(grapheme) }
        end

        def previous_boundary(text, offset)
          offset - (text[0...offset].grapheme_clusters.last&.length || 0)
        end

        def next_boundary(text, offset)
          offset + (text[offset..].grapheme_clusters.first&.length || 0)
        end

        # The first grapheme boundary at or past display *column*, as [offset,
        # its column]: a click on the right half of a wide character lands after it.
        def boundary_at(text, column)
          offset = width = 0
          text.each_grapheme_cluster do |grapheme|
            break if width >= column

            width += RatatuiRuby::Text.width(grapheme)
            offset += grapheme.length
          end
          [offset, width]
        end

        # *text* as drawn from display *column* on: a wide character cut in half
        # leaves a blank cell, so every cell keeps its column.
        def from_column(text, column)
          offset, width = boundary_at(text, column)
          (" " * [width - column, 0].max) + text[offset..]
        end

        # Scroll offset keeping *position* inside a *size*-cell view, never
        # scrolled past *length* cells of content.
        def follow(offset, position, size, length)
          size = [size, 1].max # a negative pane size would make the first clamp's min exceed its max
          offset.clamp(position - size + 1, position).clamp(0, [length - size, 0].max)
        end
      end

      include Editing

      attr_reader :cursor

      def initialize(value: "", placeholder: "", masked: false, cursor: nil, history: nil, **assigns)
        super(**assigns)
        self.value = value
        @cursor = cursor.clamp(0, @value.length) if cursor
        @placeholder = placeholder
        @masked = masked
        @history = history
      end

      def value
        @value.dup
      end

      def value=(value)
        @value = sanitize(value)
        @cursor = @value.length
        @left = 0
        @history_index = nil
      end

      # Free-typed characters belong to this component while it is focused.
      def captures_text?
        true
      end

      def handle_key(event)
        return Result.handled if character_event?(event) && insert(event.char)

        case Charming.key_of(event)
        when :enter then Result.submitted(value)
        when :up then recall(-1)
        when :down then recall(+1)
        when :left then place_cursor(previous_boundary(@value, cursor))
        when :right then place_cursor(next_boundary(@value, cursor))
        when :home then place_cursor(0)
        when :end then place_cursor(@value.length)
        when :backspace then delete(previous_boundary(@value, cursor), cursor)
        when :delete then delete(cursor, next_boundary(@value, cursor))
        end
      end

      # Pane-local click places the cursor at the clicked column (scroll-aware).
      def handle_mouse(event)
        return nil unless event.respond_to?(:click?) && event.click?

        place_cursor(value_offset(boundary_at(shown, @left + event.x).first))
      end

      def handle_paste(event)
        text = sanitize(event.text)
        insert(text) unless text.empty?
        Result.handled
      end

      def draw(frame, area)
        return if area.width <= 0 || area.height <= 0 # negative: narrow-terminal pane math

        text = shown
        x = columns(shown(@value[0...cursor]))
        @left = follow(@left, x, area.width, columns(text) + (focused ? 1 : 0)) # the cursor's cell
        frame.render_widget(paragraph(text), area)
        frame.set_cursor_position(area.x + x - @left, area.y) if focused
      end

      private

      def paragraph(text)
        if @value.empty?
          RatatuiRuby::Widgets::Paragraph.new(text: Ansi.utf8(@placeholder), style: theme_style(:muted, {fg: :dark_gray}))
        else
          RatatuiRuby::Widgets::Paragraph.new(text: from_column(text, @left), **focus_kwargs)
        end
      end

      # *text* as drawn: one * per grapheme when masked, so moves and clicks agree.
      def shown(text = @value)
        @masked ? "*" * text.grapheme_clusters.length : text
      end

      # The value offset of a boundary *offset* characters into shown.
      def value_offset(offset)
        @masked ? @value.grapheme_clusters.first(offset).sum(&:length) : offset
      end

      # Single line: tabs become spaces, newlines and other control characters go.
      # Byte reads read as UTF-8 (Ansi.utf8).
      def sanitize(text)
        Ansi.utf8(text.to_s).tr("\t", " ").gsub(/[[:cntrl:]]/, "")
      end

      def insert(text)
        @value = @value[0...cursor] + text + @value[cursor..]
        @cursor += text.length
      end

      def place_cursor(position)
        @cursor = position.clamp(0, @value.length)
        Result.handled
      end

      def delete(from, to)
        @value = @value[0...from] + @value[to..]
        place_cursor(from)
      end

      # Up steps back through history (saving the draft), down steps forward and,
      # past the newest entry, back to the draft. nil when there is nothing to
      # recall, so up/down still reach bindings and the focus ring.
      def recall(step)
        return nil if @history.to_a.empty? || (step.positive? && @history_index.nil?)

        draft = @history_index ? @draft : @value
        index = ((@history_index || @history.length) + step).clamp(0, @history.length)
        self.value = @history.fetch(index, draft)
        @history_index = index if index < @history.length
        @draft = draft
        Result.handled
      end
    end
  end
end
