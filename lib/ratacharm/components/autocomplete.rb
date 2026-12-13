# frozen_string_literal: true

require_relative "text_input"

module Ratacharm
  module Components
    # Combobox mirroring Charming's Autocomplete: a TextInput with the
    # suggestions matching its text listed below it, or above (`rect`).
    # The matches (filtered_suggestions) are case-insensitive substring
    # matches in their given order, at most `max_suggestions:`, every
    # suggestion while the text is empty.
    # Suggestions stay as given (to_s, like Charming): enter, clicks and
    # filtered_suggestions return them, while their text read as UTF-8
    # (Ansi.utf8) filters and draws, so a Latin-1 file name still opens.
    #
    # Keys: typing, paste and TextInput's editing keys change the value (the
    # highlight keeps its row, clamped to the new matches); up/down move the
    # highlight; enter → Result.submitted(the highlighted suggestion, or value
    # when nothing matches); escape → Result.cancelled. When the app changes
    # suggestions in place, the highlight stays on the one it was on.
    # captures_text? is true: printable keys type before key bindings.
    # Mouse: a click on a suggestion submits it like enter (not once the app
    # changed what that row holds since the last draw), a click on the input
    # row places the cursor, the wheel moves the highlight.
    #
    # Give the pane with `rect(field)` (the input's x, y and width) so clicks
    # reach the suggestions: they list above the input when the screen has no
    # room for them below and more room above. A pane from `height` (the
    # input row plus one per suggestion) keeps them below. The highlighted
    # suggestion paints with the focus style while focused, else the theme's
    # :selected; the others are :muted. suggestions= swaps the candidates
    # and value= the text (to clear it after a submission); both reclamp the
    # highlight. value is the text, or the suggestion value= or value: put
    # in (a Form does on a pick) as given until the text changes: suggestions= keeps it, and once the app
    # changes it in place value keeps the bytes the input shows. While listed
    # it is among the matches, highlighted unless selected_index: says
    # otherwise; once not, enter sends the highlighted match, as for any text.
    #
    #   slot(:lang) { Ratacharm::Components::Autocomplete.new(suggestions: %w[ruby rust go], placeholder: "language") }
    #   on_submit :lang, :chosen # chosen(value)
    #   on_cancel :lang, :dismissed
    #   # view panes: {lang: lang.rect(Rect.new(x: 0, y: 0, width: 30, height: 1))}
    class Autocomplete < Component
      DEFAULT_MAX_SUGGESTIONS = Charming::Components::Autocomplete::DEFAULT_MAX_SUGGESTIONS

      attr_reader :selected_index

      def initialize(suggestions:, value: nil, cursor: nil, placeholder: "", selected_index: nil,
        max_suggestions: DEFAULT_MAX_SUGGESTIONS, **assigns)
        super(**assigns)
        @suggestions = Array(suggestions).map(&:to_s)
        @match_texts = {}
        @input = TextInput.new(value: value, cursor: cursor, placeholder: placeholder)
        pick(value)
        @selected_index = selected_index || 0
        @max_suggestions = max_suggestions
        @state = RatatuiRuby::ListState.new(nil) # scroll offset of the last draw
        @drawn = nil # copies of the matches the last draw showed
        @field_row = 0 # pane-local row of the input, as last drawn
        highlight_pick unless selected_index
        clamp_selection
      end

      # A pick stays, left out or not: the input still shows it. One still
      # listed keeps the highlight if it had it, whatever its new row.
      def suggestions=(suggestions)
        on_pick = @picked_as && same?(@highlighted, @picked_as)
        @suggestions = Array(suggestions).map(&:to_s)
        @match_texts = {}
        (highlight_pick if on_pick) || clamp_selection
      end

      def value
        return @input.value unless @picked_as

        same?(@picked, @picked_as) ? @picked : @picked_as
      end

      def value=(value)
        @input.value = value
        pick(value)
        highlight_pick || clamp_selection
      end

      def cursor
        @input.cursor
      end

      # Matched on the input's text against each suggestion read as UTF-8 now,
      # so a name the app changes in place draws as it is sent: a picked value
      # may not be UTF-8, and comparing it raises Encoding::CompatibilityError.
      # A listed pick always matches and keeps a place within
      # max_suggestions: the input shows a tab in it as a space, so it may not
      # match its own text, and names read as bytes can draw alike
      # (caf\xE9.txt and caf\xE8.txt as caf�.txt).
      def filtered_suggestions
        pick = @picked_as
        query = @input.value.downcase
        matches = @suggestions.lazy.select do |suggestion|
          query.empty? || (pick && same?(suggestion, pick)) || match_text(suggestion).include?(query)
        end
        shown = matches.first(@max_suggestions) # reads no further than it shows
        picked = pick && @suggestions.find { |suggestion| same?(suggestion, pick) }
        return shown if picked.nil? || shown.empty? || shown.any? { |suggestion| suggestion.equal?(picked) }

        shown[0...-1] << picked
      end

      # Rows the view should give the pane: the input, then the suggestions.
      def height
        1 + filtered_suggestions.length
      end

      # The pane for an input at *field* (its x, y and width): the input, then
      # the matches below it, or above it when the screen has no room for them
      # below and more room above (Component.dropdown). A draw of that pane,
      # and the clicks after it, follow the side this picks; any other pane
      # draws the input on top.
      def rect(field)
        Component.dropdown(field, filtered_suggestions.length, @screen_area)
      end

      def captures_text?
        true
      end

      def handle_key(event)
        case Charming.key_of(event)
        when :escape then Result.cancelled
        when :enter then submit_highlighted
        when :up then move(-1)
        when :down then move(+1)
        else edited { @input.handle_key(event) }
        end
      end

      def handle_paste(event)
        edited { @input.handle_paste(event) }
      end

      # Pane-local, as last drawn: the input row and the suggestions (scroll-aware).
      def handle_mouse(event)
        return move((event.button_name == :scroll_up) ? -1 : +1) if event.scroll?
        return nil if !event.click? || event.y.negative? # above the pane: nothing of ours
        return @input.handle_mouse(event) if event.y == @field_row

        index = @state.offset + event.y - (@above ? 0 : 1)
        matches = filtered_suggestions
        suggestion = matches[index]
        return nil unless suggestion
        # The app may have changed the matches since the last draw: the row
        # clicked showed other text. == takes equal ASCII bytes in any
        # encoding (a list read anew), other bytes only in the same one.
        return nil if @drawn && @drawn[index] != suggestion

        clamp_selection(matches, index)
        submit(suggestion)
      end

      def draw(frame, area)
        @input.focused = focused
        @input.app_theme = theme
        @above = area.is_a?(Component::DropdownAbove) # a pane rect gave above the field, clipped or not
        @field_row = @above ? area.field_y - area.y : 0 # past the pane when the screen cut the field off
        @input.draw(frame, RatatuiRuby::Layout::Rect.new(x: area.x, y: area.y + @field_row, width: area.width, height: (area.height - @field_row).clamp(0, 1)))
        matches = filtered_suggestions
        @drawn = matches.map(&:dup)
        follow_highlight(matches)
        rows = matches.map { |suggestion| Ansi.utf8(suggestion) }
        list_rows = @above ? [@field_row, area.height].min : area.height - 1
        list = RatatuiRuby::Layout::Rect.new(x: area.x, y: area.y + (@above ? 0 : 1), width: area.width, height: [list_rows, 0].max)
        # ratatui keeps an offset the matches no longer fill (they narrowed, the
        # pane grew), hiding matches above blank rows: select(nil) zeroes it and
        # ratatui scrolls back just enough to show the highlight.
        @state.select(nil) if @state.offset > [rows.length - list.height, 0].max
        @state.select(rows.empty? ? nil : selected_index)
        # Above, it paints over the app's rows: only :text's background, as
        # the matches below show none of its modifiers; without one, the
        # background the view painted (its own theme, or a pinned one without).
        if @above
          background = theme_style(:text)&.bg || (frame.background&.bg if frame.respond_to?(:background))
          Component.cover(frame, list, background && RatatuiRuby::Style::Style.new(bg: background))
        end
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

      # value= or value: with a suggestion (to_s, like the list) picks it,
      # beside a copy of its bytes: the input shows those, even after the app
      # changes the suggestion in place. Until an edit drops it (edited).
      def pick(value)
        text = value&.to_s
        @picked = (text if @suggestions.any? { |suggestion| same?(suggestion, text) })
        @picked_as = @picked&.dup
      end

      # The pick is the highlighted row, so enter sends it. Nil without a
      # listed pick.
      def highlight_pick
        matches = filtered_suggestions
        index = @picked_as && matches.index { |suggestion| same?(suggestion, @picked_as) }
        clamp_selection(matches, index) if index
      end

      # The app may have changed the matches in place since the last key:
      # enter sends the row drawn highlighted.
      def submit_highlighted
        matches = filtered_suggestions
        follow_highlight(matches)
        suggestion = matches[selected_index]
        suggestion ? submit(suggestion) : Result.submitted(value)
      end

      # A Form puts a picked suggestion back with value=, but not one the typed
      # text already spells out: that one is picked here, so it keeps the
      # highlight across suggestions=.
      def submit(suggestion)
        pick(suggestion) if same?(suggestion, @input.value)
        Result.submitted(suggestion)
      end

      # Ansi.utf8(suggestion).downcase, kept per text: converting every
      # suggestion on each filter took 25 ms over 20,000 Latin-1 names. Keyed
      # by the text (a Hash keeps a frozen copy), so a name the app changes in
      # place is read anew.
      def match_text(suggestion)
        @match_texts[suggestion] ||= Ansi.utf8(suggestion).downcase
      end

      # Same bytes and encoding: == takes UTF-8 text for a BINARY suggestion
      # with the same ASCII bytes.
      def same?(suggestion, value)
        suggestion.eql?(value) && suggestion.encoding == value.encoding
      end

      # From the row drawn highlighted: the app may have narrowed the matches in place.
      def move(delta)
        matches = filtered_suggestions
        follow_highlight(matches)
        clamp_selection(matches, selected_index + delta)
        Result.handled
      end

      # A change of the text drops the pick; moving the cursor keeps it.
      def edited
        text = @input.value
        result = yield
        @picked = @picked_as = nil unless @input.value == text
        clamp_selection
        result
      end

      # The highlight's row within the matches, and the suggestion on it.
      def clamp_selection(matches = filtered_suggestions, index = selected_index)
        @selected_index = index.clamp(0, [matches.length - 1, 0].max)
        @highlighted = matches[selected_index]
      end

      # The app may change suggestions in place between keys: the highlight
      # stays on its suggestion, or else keeps its row within the matches.
      def follow_highlight(matches)
        index = matches.index { |suggestion| suggestion.equal?(@highlighted) } unless matches[selected_index].equal?(@highlighted)
        clamp_selection(matches, index || selected_index)
      end
    end
  end
end
