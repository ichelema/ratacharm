# frozen_string_literal: true

module Ratacharm
  module Components
    # Tab bar, the twin of Charming's TabBar: left/right (or h/l, off with
    # `keymap: nil`) switch tabs, home/end jump, a click on a title selects
    # it — all Result.handled, so the controller reads
    # `selected_index`/`selected_title` on the next show (auto_render
    # repaints). Enter → Result.selected(selected_index), which needs an
    # `on_select :tabs, :action` while the bar is on the focus ring.
    # Refresh the titles with `titles=`: styled Lines/Spans keep their style,
    # anything else draws as its to_s (Symbols too, as in Charming).
    #
    # Divider and paddings are pinned so the mouse hit-test geometry matches
    # what ratatui draws: " title " segments joined by the separator (default
    # DIVIDER). When the titles overflow the pane, the bar scrolls to keep the
    # selected one in view.
    class Tabs < Component
      DIVIDER = "|"
      PADDING = 1
      VIM_KEYS = {h: :left, l: :right}.freeze
      STYLED = [RatatuiRuby::Text::Line, RatatuiRuby::Text::Span].freeze

      def initialize(titles:, selected_index: 0, separator: DIVIDER, keymap: :vim, **assigns)
        super(**assigns)
        @selected_index = selected_index
        @separator = separator
        @keymap = keymap
        @first = 0
        self.titles = titles
      end

      attr_reader :titles, :selected_index

      def titles=(titles)
        @titles = titles
        @selected_index = titles.empty? ? nil : (selected_index || 0).clamp(0, titles.length - 1)
      end

      def selected_title
        selected_index && titles[selected_index]
      end

      def handle_key(event)
        key = Charming.key_of(event)
        key = VIM_KEYS.fetch(key, key) if @keymap == :vim
        case key
        when :left then move(-1)
        when :right then move(+1)
        when :home then move(-titles.length)
        when :end then move(+titles.length)
        when :enter then selected_index && Result.selected(selected_index)
        end
      end

      def handle_mouse(event)
        return nil unless event.respond_to?(:click?) && event.click?

        index = title_index_at(event.x)
        return nil unless index

        @selected_index = index
        Result.handled
      end

      def draw(frame, area)
        @first = first_visible(area.width)
        frame.render_widget(
          RatatuiRuby::Widgets::Tabs.new(
            titles: titles.drop(@first).map { |title| drawn(title) },
            selected_index: (selected_index || 0) - @first,
            divider: drawn(@separator), padding_left: PADDING, padding_right: PADDING,
            **selection_kwargs(:highlight_style)
          ),
          area
        )
      end

      private

      def move(delta)
        return Result.handled if titles.empty?

        @selected_index = ((selected_index || 0) + delta).clamp(0, titles.length - 1)
        Result.handled
      end

      # First title drawn. ratatui's Tabs cuts off what does not fit and never
      # scrolls: keep the last window while the selected title fits in it,
      # scroll just enough to show it otherwise, and scroll back when the
      # titles after the window leave room.
      def first_visible(width)
        return 0 unless selected_index

        first = [@first, selected_index].min
        first -= 1 while first.positive? && segments_width(first - 1, titles.length - 1) <= width
        first += 1 while first < selected_index && segments_width(first, selected_index) > width
        first
      end

      # Display width of titles[from..to] as drawn: padded titles joined by the separator.
      def segments_width(from, to)
        titles[from..to].sum { |title| text_width(title) + PADDING * 2 } + text_width(@separator) * (to - from)
      end

      # Walks the drawn segments (" title " + separator) from the first drawn
      # title to find which one covers pane-local column x; nil on separators
      # and past the last tab.
      def title_index_at(x)
        cursor = 0
        (@first...titles.length).each do |index|
          width = text_width(titles[index]) + PADDING * 2
          return index if x >= cursor && x < cursor + width

          cursor += width + text_width(@separator)
        end
        nil
      end

      # A title or the separator as handed to ratatui: a styled Line/Span or
      # anything else as its to_s (RatatuiRuby draws only Strings, Lines and
      # Spans), with tabs expanded (ratatui drops "\t").
      def drawn(text) = Ansi.expand_row(STYLED.include?(text.class) ? text : text.to_s)

      # Display columns (wide characters count 2) of a title or the separator, as
      # drawn: ratatui skips the control characters.
      def text_width(text)
        text = drawn(text)
        spans = text.is_a?(RatatuiRuby::Text::Line) ? text.spans : [text]
        content = spans.map { |span| Ansi.utf8((span.is_a?(String) ? span : span.content).to_s) }.join
        RatatuiRuby::Text.width(Ansi.visible(content))
      end
    end
  end
end
