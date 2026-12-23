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
        super(items: routes, label: ->(route) { route_label(route) }, activate_on_click: true, **assigns)
        start = items.index { |route| route.name == current }
        state.select(start) if start
      end

      # Clicks land pane-local: shifted past the title rows, which List then
      # ignores as above its rows. A click activates the route (List's
      # activate_on_click); the wheel moves the highlight.
      def handle_mouse(event)
        super(event.with(y: event.y - NAV_OFFSET))
      end

      def draw(frame, area)
        frame.render_widget(
          RatatuiRuby::Widgets::Paragraph.new(text: Ansi.paragraph_text(@title), **focus_kwargs),
          RatatuiRuby::Layout::Rect.new(x: area.x, y: area.y, width: area.width, height: [area.height, 1].min)
        )
        super(frame, RatatuiRuby::Layout::Rect.new(
          x: area.x, y: area.y + NAV_OFFSET,
          width: area.width, height: [area.height - NAV_OFFSET, 0].max
        ))
      end

      private

      def route_label(route)
        marker = (route.name == @current) ? "● " : "  "
        "#{marker}#{Ansi.utf8(route.title || route.name)}"
      end
    end
  end
end
