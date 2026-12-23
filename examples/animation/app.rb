# frozen_string_literal: true

# Animation demo: Charming's `animate` DSL + Spring physics driving a ratatui
# view. Press b to bounce the ball to the other side — the spring timer stops
# itself once settled (zero work at idle). q quits.
# Run with: bundle exec ruby examples/animation/app.rb
require "ratacharm"

module AnimationDemo
  class ShowView < Ratacharm::View
    def draw(frame, area)
      return if area.empty? # some terminals start at 0x0, then resize

      frame.render_widget(
        RatatuiRuby::Widgets::Paragraph.new(text: "b → bounce the ball · q quits"),
        RatatuiRuby::Layout::Rect.new(x: 2, y: 0, width: area.width - 4, height: 1)
      )
      frame.render_widget(
        RatatuiRuby::Widgets::Paragraph.new(text: "●", style: {fg: :yellow, modifiers: [:bold]}),
        RatatuiRuby::Layout::Rect.new(
          x: x.round.clamp(0, area.width - 1), y: area.height / 2, width: 1, height: 1
        )
      )
    end
  end

  class DemoController < Charming::Controller
    include Ratacharm::ControllerHelpers

    SPRING = Charming::Spring.new(delta_time: Charming.fps(30))

    key "q", :quit
    key "b", :bounce
    animate :slide, fps: 30, action: :step_slide

    def show
      @x ||= 2.0
      @velocity ||= 0.0
      @target ||= @x
      draw ShowView.new(x: @x)
    end

    def bounce
      @target = (@target > screen.width / 2.0) ? 2.0 : (screen.width - 4).to_f
      start_timer(:slide)
      show
    end

    def step_slide
      @x, @velocity = SPRING.update(@x, @velocity, @target)
      stop_timer(:slide) if SPRING.settled?(@x, @velocity, @target)
      show
    end
  end

  class Application < Charming::Application
    routes do
      root "demo#show"
    end
  end
end

Ratacharm.run(AnimationDemo::Application.new)
