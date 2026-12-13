# frozen_string_literal: true

# Dropdown demo: enter/space or click opens, up/down + enter (or a click)
# picks, escape closes. q quits (while the dropdown is closed).
# Run with: bundle exec ruby examples/select/app.rb
require "ratacharm"

module SelectDemo
  COLORS = %w[red green blue yellow magenta cyan].freeze

  class ShowView < Ratacharm::View
    def panes(area)
      # The pane grows to cover the open option list, so clicks on the
      # options hit-test onto the component: below the field, or above it
      # on a terminal too short for the list below.
      {color_select: color_select.rect(RatatuiRuby::Layout::Rect.new(x: 2, y: 2, width: 24, height: 1))}
    end

    def draw(frame, area)
      status = "picked: #{picked || "-"}\nq quits · enter/click opens · up/down + enter picks · esc closes"
      frame.render_widget(
        RatatuiRuby::Widgets::Paragraph.new(text: status),
        RatatuiRuby::Layout::Rect.new(x: 2, y: 0, width: area.width - 4, height: 2)
      )
      color_select.draw(frame, panes(area)[:color_select])
    end
  end

  class DemoController < Charming::Controller
    include Ratacharm::ControllerHelpers

    focus_ring :color_select
    key "q", :quit
    on_select :color_select, :pick

    slot(:color_select) { Ratacharm::Components::Select.new(options: COLORS) }

    def show
      draw ShowView.new(color_select: color_select, picked: @picked)
    end

    def pick(color)
      @picked = color
      show
    end
  end

  class Application < Charming::Application
    routes do
      root "demo#show"
    end
  end
end

Ratacharm.run(SelectDemo::Application.new)
