# frozen_string_literal: true

# Animated sidebar demo: s toggles the sidebar open/closed with spring
# physics (the content pane reflows every frame), click/enter on a route
# navigates, q quits. The open/closed choice lives in the session, so it
# survives navigation (the animation itself is per-screen).
# Run with: bundle exec ruby examples/sidebar_animation/app.rb
require "ratacharm"

module SidebarAnimationDemo
  OPEN = 22.0
  CLOSED = 0.0

  class ShellView < Ratacharm::View
    def panes(area)
      w = width.round.clamp(0, 40)
      rects = {
        content: RatatuiRuby::Layout::Rect.new(
          x: w + 2, y: 1, width: [area.width - w - 4, 10].max, height: area.height - 2
        )
      }
      # Below 4 columns the sidebar disappears entirely (no pane → no mouse).
      rects[:sidebar] = RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: w, height: area.height) if w >= 4
      rects
    end

    def draw(frame, area)
      rects = panes(area)
      sidebar.draw(frame, rects[:sidebar]) if rects[:sidebar]
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: body, wrap: true), rects[:content])
    end
  end

  # Closed, the sidebar takes no input. It has no pane then, so Charming hands
  # the keys back to the focus ring, sidebar included; and while it closes, its
  # pane still gets the mouse.
  class RouteSidebar < Ratacharm::Components::Sidebar
    def handle_key(event) = (super if opened.call)

    def handle_mouse(event) = (super if opened.call)
  end

  class BaseController < Charming::Controller
    include Ratacharm::ControllerHelpers

    # damping_ratio 1.0 = critically damped: eases out with no overshoot
    # (lower it, e.g. 0.5, for a bouncy spring).
    SPRING = Charming::Spring.new(delta_time: Charming.fps(30), damping_ratio: 1.0, angular_frequency: 12.0)

    key "q", :quit
    key "s", :toggle_sidebar
    animate :slide, fps: 30, action: :step_slide

    focus_ring :sidebar
    on_select :sidebar, :go

    slot(:sidebar) do
      RouteSidebar.new(routes: application.routes.all, current: route&.name, opened: -> { sidebar_open? })
    end

    def show
      @width ||= sidebar_open? ? OPEN : CLOSED
      @velocity ||= 0.0
      @target ||= @width
      draw ShellView.new(
        sidebar: sidebar, width: @width,
        body: "#{body}\n\nq quits · s → toggle the sidebar (springy!) · click/enter navigates"
      )
    end

    def toggle_sidebar
      session[:sidebar_open] = !sidebar_open?
      @target = sidebar_open? ? OPEN : CLOSED
      start_timer(:slide)
      show
    end

    def step_slide
      @width, @velocity = SPRING.update(@width, @velocity, @target)
      if SPRING.settled?(@width, @velocity, @target, epsilon: 0.5)
        @width = @target
        stop_timer(:slide)
      end
      show
    end

    def go(target)
      return show if route && target.name == route.name

      navigate target.name
    end

    private

    def sidebar_open?
      session.fetch(:sidebar_open, true)
    end
  end

  class HomeController < BaseController
    def body
      "Home screen"
    end
  end

  class AboutController < BaseController
    def body
      "About screen — the sidebar state survived the navigation."
    end
  end

  class Application < Charming::Application
    routes do
      root "home#show"
      screen :about, "about#show", title: "About"
    end
  end
end

Ratacharm.run(SidebarAnimationDemo::Application.new)
