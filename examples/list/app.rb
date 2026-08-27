# frozen_string_literal: true

# Phase 2 spike: Charming slots/focus/on_select driving a stateful ratatui List,
# with mouse hit-testing through registered panes.
# Run with: bundle exec ruby examples/list/app.rb
require "ratacharm"

module Picker
  FLAVORS = ["vanilla", "chocolate", "pistachio", "stracciatella", "lemon"].freeze

  class MenuView < Ratacharm::View
    HEADER_ROWS = 3

    # Pure layout: same rects feed drawing AND Charming's mouse hit-testing.
    def panes(area)
      {menu: RatatuiRuby::Layout::Rect.new(
        x: area.x, y: area.y + HEADER_ROWS,
        width: area.width, height: area.height - HEADER_ROWS
      )}
    end

    def draw(frame, area)
      frame.render_widget(
        RatatuiRuby::Widgets::Paragraph.new(
          text: "Pick a flavor — arrows/j/k move, enter picks, click selects, q quits.\n" \
            "Chosen: #{chosen || "nothing yet"}"
        ),
        RatatuiRuby::Layout::Rect.new(x: area.x, y: area.y, width: area.width, height: HEADER_ROWS)
      )
      menu.draw(frame, panes(area)[:menu])
    end
  end

  class MenuController < Charming::Controller
    include Ratacharm::ControllerHelpers

    focus_ring :menu

    key "q", :quit
    on_select :menu, :choose

    slot(:menu) { Ratacharm::Components::List.new(items: FLAVORS) }

    def show
      draw MenuView.new(menu: menu, chosen: @chosen)
    end

    def choose(flavor)
      @chosen = flavor
      show
    end
  end

  class Application < Charming::Application
    routes do
      root "menu#show"
    end
  end
end

Ratacharm.run(Picker::Application.new)
