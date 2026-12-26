# frozen_string_literal: true

module Ratacharm
  module Components
    # Navigation trail on one row, like `Home › Projects › App`: the current
    # (last) item in the theme's :title style (bold without a theme),
    # ancestors and separators :muted. Labels are the items' `to_s`; ANSI
    # styling in a label becomes cell styles over the item's own style, so
    # Charming-styled crumbs keep their colors. Refresh the trail with
    # `items=`. No keys, so no Tab stop (`focusable?` false); an explicit
    # focus_ring can still focus it, and then the whole trail takes the
    # focus style.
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
        *ancestors, current = items.map { |item| Ansi.row(item) }
        muted = style_for(:muted, {fg: :dark_gray})
        separator = segment(Ansi.row(@separator), muted)
        spans = ancestors.flat_map { |line| [*segment(line, muted), *separator] }
        spans.concat(segment(current, style_for(:title, {modifiers: [:bold]}))) if current
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: RatatuiRuby::Text::Line.new(spans: spans)), area)
      end

      private

      def style_for(token, fallback) = focused ? focus_style : theme_style(token, fallback)

      # The spans of an item or of the separator, their own colors over *base*;
      # while focused the focus style alone, so that it shows on every cell.
      def segment(line, base)
        line.spans.map { |span| span.with(style: focused ? base : over(base, span.style)) }
      end

      # *style* (nil for none) over *base*, a Hash or a Style, as ratatui paints a
      # Span over its Line: here every item has a base of its own on the one Line.
      def over(base, style)
        return base unless style

        base = RatatuiRuby::Style::Style.new(**base.to_h)
        base.with(**style.to_h.slice(:fg, :bg, :underline_color).compact, modifiers: base.modifiers | style.modifiers)
      end

      def columns(label) = Ansi.width(Ansi.content(Ansi.row(label)))

      # Walks the drawn segments (item, separator, item, …) to the one covering
      # column x: Result.selected for an item, nil for a separator or past the end.
      def item_at(x)
        right = 0
        items.each do |item|
          right += columns(item)
          return Result.selected(item) if x < right

          right += columns(@separator)
          return nil if x < right
        end
        nil
      end
    end
  end
end
