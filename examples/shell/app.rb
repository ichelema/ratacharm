# frozen_string_literal: true

# App-shell demo: route sidebar (click or enter navigates) + command palette
# (ctrl+p opens, type to filter, enter runs, esc closes). q quits.
# Run with: bundle exec ruby examples/shell/app.rb
require "ratacharm"

module ShellDemo
  class ShellView < Ratacharm::View
    SIDEBAR_W = 22

    def panes(area)
      {
        sidebar: RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: SIDEBAR_W, height: area.height),
        content: RatatuiRuby::Layout::Rect.new(
          x: SIDEBAR_W + 2, y: 1, width: area.width - SIDEBAR_W - 4, height: area.height - 2
        )
      }
    end

    def draw(frame, area)
      rects = panes(area)
      sidebar.draw(frame, rects[:sidebar])
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: body), rects[:content])
      palette.draw(frame, area) if palette # last: overlays everything
    end
  end

  class BaseController < Charming::Controller
    include Ratacharm::ControllerHelpers
    include Ratacharm::Shell

    key "q", :quit
    key "ctrl+p", :open_palette, scope: :global

    command "Go home" do
      navigate :root
    end
    command "Go to about" do
      navigate :about
    end
    command "Quit", :quit

    focus_ring :sidebar
    on_select :sidebar, :go

    slot(:sidebar) do
      Ratacharm::Components::Sidebar.new(routes: application.routes.all, current: route&.name)
    end

    def show
      draw ShellView.new(sidebar: sidebar, body: body, palette: palette_open? && palette)
    end

    def go(target)
      return show if route && target.name == route.name

      navigate target.name
    end
  end

  class HomeController < BaseController
    def body
      "Home screen\n\nctrl+p opens the palette,\nclick or enter on the sidebar navigates."
    end
  end

  class AboutController < BaseController
    command "Shout (About only)", :shout # screens can add their own commands

    def body
      @shout || "About screen — this screen adds its own palette command."
    end

    def shout
      @shout = "About! (ran from the palette)"
      show
    end
  end

  class Application < Charming::Application
    routes do
      root "home#show"
      screen :about, "about#show", title: "About"
    end
  end
end

Ratacharm.run(ShellDemo::Application.new)
