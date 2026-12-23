# frozen_string_literal: true

module Ratacharm
  module Components
    # Navigation trail on one row, like `Home › Projects › App`: the current
    # (last) item in the theme's :title style (bold without a theme),
    # ancestors and separators :muted. Labels are the items' `to_s`; refresh
    # the trail with `items=`. No keys, so no Tab stop (`focusable?` false);
    # an explicit focus_ring can still focus it, and then the whole trail
    # takes the focus style.
    #
    # handle_mouse: a pane-local click on an item → Result.selected(item) —
    # the item itself, not its label. Separators, other rows and the space
    # past the trail return nil. Columns are display widths, as drawn.
    #
    #   slot(:crumbs) { Ratacharm::Components::Breadcrumbs.new(items: %w[Home Projects App]) }
    #   on_select :crumbs, :go_to
    #
    #   def go_to(item) = navigate(item.downcase.to_sym)
    #
    # Give it a pane of height 1.
    class Breadcrumbs < Component
      DEFAULT_SEPARATOR = " › "

      def initialize(items:, separator: DEFAULT_SEPARATOR, **assigns)
        super(**assigns)
        @items = items
        @separator = separator
      end

      attr_accessor :items

      def handle_mouse(event)
        return nil unless event.respond_to?(:click?) && event.click? && event.y.zero?

        item_at(event.x)
      end

      def focusable? = false

      def draw(frame, area)
        *ancestors, current = items.map { |item| label(item) }
        muted = style_for(:muted, {fg: :dark_gray})
        separator = span(label(@separator), muted)
        spans = ancestors.flat_map { |text| [span(text, muted), separator] }
        spans << span(current, style_for(:title, {modifiers: [:bold]})) if current
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: RatatuiRuby::Text::Line.new(spans: spans)), area)
      end

      private

      def style_for(token, fallback) = focused ? focus_style : theme_style(token, fallback)

      def span(content, style) = RatatuiRuby::Text::Span.new(content: content, style: style)

      # An item's (or the separator's) to_s with tabs expanded: ratatui drops "\t", so draw and measure this.
      def label(item) = Ansi.expand_tabs(Ansi.utf8(item.to_s), 0).first

      # Walks the drawn segments (item, separator, item, …) to the one covering
      # column x: Result.selected for an item, nil for a separator or past the end.
      def item_at(x)
        right = 0
        items.each do |item|
          right += RatatuiRuby::Text.width(label(item))
          return Result.selected(item) if x < right

          right += RatatuiRuby::Text.width(label(@separator))
          return nil if x < right
        end
        nil
      end
    end
  end
end
