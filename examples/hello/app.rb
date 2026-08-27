# frozen_string_literal: true

# Minimal end-to-end spike: Charming routing/controller/event loop drawing
# ratatui widgets. Run with: bundle exec ruby examples/hello/app.rb
require "ratacharm"

module Hello
  class HomeView < Ratacharm::View
    def draw(frame, area)
      frame.render_widget(
        RatatuiRuby::Widgets::Paragraph.new(
          text: "Ratacharm is alive!\n\nCharming runtime + ratatui rendering.\n" \
            "Pressed keys so far: #{presses}\n\nPress q to quit."
        ),
        area
      )
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    key "q", :quit

    def show
      @presses = (@presses || 0) + 1
      draw HomeView.new(presses: @presses)
    end
  end

  class Application < Charming::Application
    routes do
      root "home#show"
    end
  end
end

Ratacharm.run(Hello::Application.new)
