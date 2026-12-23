# frozen_string_literal: true

# App-shell demo: a shared layout (Ratacharm::Layout) with the route sidebar
# (click or enter navigates) + command palette (ctrl+p opens, type to filter,
# enter runs, esc closes). Each screen draws only its own view. q quits.
# Run with: bundle exec ruby examples/shell/app.rb
require "ratacharm"

module ShellDemo
  # The chrome every screen shares: the sidebar slot, the screen beside it.
  class AppLayout < Ratacharm::Layout
    def panes(area) = {sidebar: split(area).first, **super}

    def content_area(area) = split(area).last.inner(1)

    def draw(frame, area)
      sidebar.draw(frame, split(area).first)
      super
    end

    private

    def split(area)
      RatatuiRuby::Layout::Layout.split(area, direction: :horizontal, constraints: [
        RatatuiRuby::Layout::Constraint.length(22), RatatuiRuby::Layout::Constraint.fill(1)
      ])
    end
  end

  class BodyView < Ratacharm::View
    def draw(frame, area) = frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: body), area)
  end

  class BaseController < Charming::Controller
    include Ratacharm::ControllerHelpers
    include Ratacharm::Shell

    layout AppLayout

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

    def go(target)
      return show if route && target.name == route.name

      navigate target.name
    end
  end

  class HomeController < BaseController
    def show
      draw BodyView.new(body: "Home screen\n\nctrl+p opens the palette,\nclick or enter on the sidebar navigates.\nq quits.")
    end
  end

  class AboutController < BaseController
    command "Shout (About only)", :shout # screens can add their own commands

    def show
      draw BodyView.new(body: "#{@shout || "About screen — this screen adds its own palette command."}\n\nq quits.")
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
