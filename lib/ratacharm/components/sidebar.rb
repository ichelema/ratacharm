# frozen_string_literal: true

module Ratacharm
  module Components
    # Route sidebar: a List of the app's routes with a title row, mirroring
    # Charming's Shell::Sidebar layout (NAV_OFFSET rows above the first item —
    # keep it in sync with the pane's mouse hit-testing, which this class
    # shifts automatically). The current route is marked and pre-selected.
    #
    # Wire with: on_select :sidebar, :go → `navigate(route.name)`.
    class Sidebar < List
      NAV_OFFSET = 2 # title + gap, like Charming's sidebar_nav_offset

      def initialize(routes:, current: nil, title: "Menu", **assigns)
        @current = current
        @title = title
        super(items: routes, label: ->(route) { route_label(route) }, **assigns)
        start = routes.index { |route| route.name == current }
        state.select(start) if start
      end

      # Clicks land pane-local: shift past the title rows. Unlike List, a
      # click on a nav item activates it (→ on_select → navigate), it doesn't
      # just move the selection.
      def handle_mouse(event)
        return nil unless event.respond_to?(:click?) && event.click?
        return nil if event.y < NAV_OFFSET

        result = super(event.with(y: event.y - NAV_OFFSET))
        return result unless result&.handled?

        selected_item ? Result.selected(selected_item) : result
      end

      def draw(frame, area)
        frame.render_widget(
          RatatuiRuby::Widgets::Paragraph.new(text: @title, **focus_kwargs),
          RatatuiRuby::Layout::Rect.new(x: area.x, y: area.y, width: area.width, height: 1)
        )
        super(frame, RatatuiRuby::Layout::Rect.new(
          x: area.x, y: area.y + NAV_OFFSET,
          width: area.width, height: [area.height - NAV_OFFSET, 0].max
        ))
      end

      private

      def route_label(route)
        marker = (route.name == @current) ? "● " : "  "
        "#{marker}#{route.title || route.name}"
      end
    end
  end
end
