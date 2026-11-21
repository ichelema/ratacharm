# frozen_string_literal: true

# A Canvas under a log line, for the verify skill (example run: canvas.rcvt).
# The bounds come from the command line:
#
#   canvas_app.rb [LEFT RIGHT [BOTTOM TOP]]    (default 0 100 0 100)
#
# A bound is a number or nan, inf, -inf: Ruby's Float() parses neither
# "NaN" nor "Infinity".
#
# The canvas draws a red line across its bounds with the nord theme; a click
# writes the canvas point under the pointer on the log line. q quits.
require "ratacharm"

module CanvasApp
  Rect = RatatuiRuby::Layout::Rect

  SPECIAL = {"nan" => Float::NAN, "inf" => Float::INFINITY, "-inf" => -Float::INFINITY}.freeze

  def self.bound(text) = SPECIAL.fetch(text.downcase) { Float(text) }

  X_BOUNDS = [bound(ARGV.fetch(0, "0")), bound(ARGV.fetch(1, "100"))]
  Y_BOUNDS = [bound(ARGV.fetch(2, "0")), bound(ARGV.fetch(3, "100"))]

  class ShowView < Ratacharm::View
    def panes(area) = {board: Rect.new(x: 0, y: 1, width: area.width, height: area.height - 1)}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log || "no click"} (q quits)"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      board.draw(frame, panes(area)[:board])
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    key "q", :quit
    on_select :board, :placed
    slot(:board) do
      line = RatatuiRuby::Widgets::Shape::Line.new(x1: X_BOUNDS[0], y1: Y_BOUNDS[0], x2: X_BOUNDS[1], y2: Y_BOUNDS[1], color: :red)
      Ratacharm::Components::Canvas.new(shapes: [line], x_bounds: X_BOUNDS, y_bounds: Y_BOUNDS)
    end

    def show = draw(ShowView.new(board: board, log: @log))

    def placed((x, y)) = (@log = format("clicked %.4g,%.4g", x, y)) && show
  end

  class Application < Charming::Application
    theme :nord, built_in: "nord"
    default_theme :nord
    routes { root "home#show" }
  end
end

Ratacharm.run(CanvasApp::Application.new)
