# frozen_string_literal: true

module Ratacharm
  module Components
    # Tab bar: left/right (or h/l) switch tabs, a click on a title selects it.
    # Both return Result.handled — the controller reads `selected_index`/
    # `selected_title` on the next show (auto_render repaints).
    #
    # Divider and paddings are pinned so the mouse hit-test geometry matches
    # what ratatui draws: " title " segments joined by a 1-char divider.
    class Tabs < Component
      DIVIDER = "|"
      PADDING = 1

      def initialize(titles:, selected_index: 0, **assigns)
        super(**assigns)
        @titles = titles
        @selected_index = titles.empty? ? nil : selected_index.clamp(0, titles.length - 1)
      end

      attr_reader :titles, :selected_index

      def selected_title
        selected_index && titles[selected_index]
      end

      def handle_key(event)
        case Charming.key_of(event)
        when :left, :h then move(-1)
        when :right, :l then move(+1)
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
        frame.render_widget(
          RatatuiRuby::Widgets::Tabs.new(
            titles: titles, selected_index: selected_index || 0,
            divider: DIVIDER, padding_left: PADDING, padding_right: PADDING,
            **focus_kwargs(:highlight_style)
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

      # Walks the rendered segments (" title " + divider) to find which title
      # covers pane-local column x; nil on dividers and past the last tab.
      def title_index_at(x)
        cursor = 0
        titles.each_with_index do |title, index|
          width = title.length + PADDING * 2
          return index if x >= cursor && x < cursor + width

          cursor += width + DIVIDER.length
        end
        nil
      end
    end
  end
end
