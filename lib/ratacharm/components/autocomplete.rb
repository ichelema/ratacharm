# frozen_string_literal: true

require_relative "text_input"

module Ratacharm
  module Components
    # Combobox mirroring Charming's Autocomplete: a TextInput with the
    # suggestions matching its text listed below it (filtered_suggestions):
    # case-insensitive substring matches in their given order, at most
    # `max_suggestions:`, every suggestion while the text is empty.
    # Suggestions stay as given (to_s, like Charming): enter, clicks and
    # filtered_suggestions return them, while their text read as UTF-8
    # (Ansi.utf8) filters and draws, so a Latin-1 file name still opens.
    #
    # Keys: typing, paste and TextInput's editing keys change the value (the
    # highlight keeps its row, clamped to the new matches); up/down move the
    # highlight; enter → Result.submitted(the highlighted suggestion, or value
    # when nothing matches); escape → Result.cancelled.
    # captures_text? is true: printable keys type before key bindings.
    # Mouse: a click on a suggestion submits it like enter, a click on the
    # input row places the cursor, the wheel moves the highlight.
    #
    # Size the pane with `height` (the input row plus one per suggestion) so
    # clicks reach the suggestions. The highlighted suggestion paints with the
    # focus style while focused, else the theme's :selected; the others are
    # :muted. suggestions= swaps the candidates and value= the text (to clear
    # it after a submission); both reclamp the highlight. value is the text,
    # or the suggestion value= or value: put in (a Form does on a pick) as
    # given until the text changes.
    #
    #   slot(:lang) { Ratacharm::Components::Autocomplete.new(suggestions: %w[ruby rust go], placeholder: "language") }
    #   on_submit :lang, :chosen # chosen(value)
    #   on_cancel :lang, :dismissed
    #   # view panes: {lang: Rect.new(x: 0, y: 0, width: 30, height: lang.height)}
    class Autocomplete < Component
      DEFAULT_MAX_SUGGESTIONS = Charming::Components::Autocomplete::DEFAULT_MAX_SUGGESTIONS

      attr_reader :selected_index

      def initialize(suggestions:, value: "", cursor: nil, placeholder: "", selected_index: 0,
        max_suggestions: DEFAULT_MAX_SUGGESTIONS, **assigns)
        super(**assigns)
        @suggestions = Array(suggestions).map(&:to_s)
        @input = TextInput.new(value: value, cursor: cursor, placeholder: placeholder)
        @picked = picked(value)
        @selected_index = selected_index
        @max_suggestions = max_suggestions
        @state = RatatuiRuby::ListState.new(nil) # scroll offset of the last draw
        clamp_selection
      end

      def suggestions=(suggestions)
        @suggestions = Array(suggestions).map(&:to_s)
        clamp_selection
      end

      def value
        @picked || @input.value
      end

      def value=(value)
        @input.value = value
        @picked = picked(value)
        # The pick stays highlighted: the matches narrow to its text, where names
        # read as bytes can draw alike (caf\xE9.txt and caf\xE8.txt as caf�.txt).
        @selected_index = filtered_suggestions.index { |suggestion| same?(suggestion, @picked) } || selected_index if @picked
        clamp_selection
      end

      def cursor
        @input.cursor
      end

      # Matched on the input's text against each suggestion read as UTF-8 now,
      # so a name the app changes in place draws as it is sent: a picked value
      # may not be UTF-8, and comparing it raises Encoding::CompatibilityError.
      def filtered_suggestions
        query = @input.value.downcase
        matches = query.empty? ? @suggestions : @suggestions.select { |suggestion| Ansi.utf8(suggestion).downcase.include?(query) }
        matches.first(@max_suggestions)
      end

      # Rows the view should give the pane: the input, then the suggestions.
      def height
        1 + filtered_suggestions.length
      end

      def captures_text?
        true
      end

      def handle_key(event)
        case Charming.key_of(event)
        when :escape then Result.cancelled
        when :enter then Result.submitted(filtered_suggestions[selected_index] || value)
        when :up then move(-1)
        when :down then move(+1)
        else edited { @input.handle_key(event) }
        end
      end

      def handle_paste(event)
        edited { @input.handle_paste(event) }
      end

      # Pane-local: row 0 is the input, the suggestions follow (scroll-aware).
      def handle_mouse(event)
        return move((event.button_name == :scroll_up) ? -1 : +1) if event.scroll?
        return nil if !event.click? || event.y.negative? # above the pane: nothing of ours
        return @input.handle_mouse(event) if event.y.zero?

        index = @state.offset + event.y - 1
        suggestion = filtered_suggestions[index]
        return nil unless suggestion

        @selected_index = index
        Result.submitted(suggestion)
      end

      def draw(frame, area)
        @input.focused = focused
        @input.app_theme = theme
        @input.draw(frame, RatatuiRuby::Layout::Rect.new(x: area.x, y: area.y, width: area.width, height: [area.height, 1].min))
        rows = filtered_suggestions.map { |suggestion| Ansi.utf8(suggestion) }
        list = RatatuiRuby::Layout::Rect.new(x: area.x, y: area.y + 1, width: area.width, height: [area.height - 1, 0].max)
        # ratatui keeps an offset the matches no longer fill (they narrowed, the
        # pane grew), hiding matches above blank rows: select(nil) zeroes it and
        # ratatui scrolls back just enough to show the highlight.
        @state.select(nil) if @state.offset > [rows.length - list.height, 0].max
        @state.select(rows.empty? ? nil : selected_index)
        frame.render_stateful_widget(
          RatatuiRuby::Widgets::List.new(
            items: rows, style: theme_style(:muted, {fg: :dark_gray}), highlight_symbol: "> ",
            highlight_style: focused ? focus_style : theme_style(:selected)
          ),
          list,
          @state
        )
      end

      private

      def picked(value)
        value if @suggestions.any? { |suggestion| same?(suggestion, value) }
      end

      # Same bytes and encoding: == takes UTF-8 text for a BINARY suggestion
      # with the same ASCII bytes.
      def same?(suggestion, value)
        suggestion.eql?(value) && suggestion.encoding == value.encoding
      end

      def move(delta)
        count = filtered_suggestions.length
        @selected_index = (selected_index + delta).clamp(0, count - 1) if count.positive?
        Result.handled
      end

      # A change of the text drops the pick; moving the cursor keeps it.
      def edited
        text = @input.value
        result = yield
        @picked = nil unless @input.value == text
        clamp_selection
        result
      end

      def clamp_selection
        @selected_index = selected_index.clamp(0, [filtered_suggestions.length - 1, 0].max)
      end
    end
  end
end
