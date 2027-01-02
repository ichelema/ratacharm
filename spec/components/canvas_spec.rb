# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/canvas"

# A Canvas under a log line; on_select logs the clicked point, drags only repaint.
module CanvasSpecApp
  Rect = RatatuiRuby::Layout::Rect

  class ShowView < Ratacharm::View
    def panes(area) = {board: Rect.new(x: 0, y: 1, width: area.width, height: area.height - 1)}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      board.draw(frame, panes(area)[:board])
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    on_select :board, :placed
    slot(:board) { Ratacharm::Components::Canvas.new }

    def show = draw(ShowView.new(board: board, log: @log))

    def placed((x, y)) = (@log = "#{x},#{y}") && show
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::Canvas do
  let(:result) { Charming::Components::Result }
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }
  let(:shape) { RatatuiRuby::Widgets::Shape }

  def rows(text) = text.lines.map(&:chomp)

  def pane_click(x, y, **flags) = Charming::Events::MouseEvent.new(button: 0, x: x, y: y, **flags)

  # A one-dot point: RatatuiRuby's canvas skips Shape::Point.
  def dot(x, y, color: :red) = shape::Line.new(x1: x, y1: y, x2: x, y2: y, color: color)

  def cell_at(component, x, y, width: 4, height: 2)
    headless(width, height) do
      Ratacharm::Renderer.new.render(component)
      RatatuiRuby.get_cell_at(x, y)
    end
  end

  describe "drawing" do
    it "draws shapes in canvas coordinates, y growing upward" do
      corners = [[0, 0], [100, 0], [0, 100], [100, 100]].map { |x, y| dot(x, y) }

      expect(rows(screen_text(described_class.new(shapes: corners), width: 10, height: 5)))
        .to eq(["⠁        ⠈", "          ", "          ", "          ", "⡀        ⢀"])
    end

    it "passes the marker and bounds through" do
      shapes = [shape::Rectangle.new(x: 10, y: 10, width: 80, height: 80, color: :green), shape::Label.new(x: 40, y: 50, text: "hi")]
      expect(rows(screen_text(described_class.new(shapes: shapes, marker: :dot), width: 12, height: 6))).to eq([
        "            ",
        " •••••••••• ",
        " •  hi    • ",
        " •        • ",
        " •        • ",
        " •••••••••• "
      ])

      line = shape::Line.new(x1: -1, y1: -1, x2: 1, y2: 1, color: :blue)
      expect(rows(screen_text(described_class.new(shapes: [line], x_bounds: [-1, 1], y_bounds: [-1, 1], marker: :block), width: 6, height: 3)))
        .to eq(["    ██", "  ██  ", "██    "])
    end

    it "calls callable shapes on every draw and takes new shapes" do
      x = 0
      canvas = described_class.new(shapes: -> { [dot(x, 100)] }, marker: :dot)
      expect(screen_text(canvas, width: 3, height: 1)).to eq("•  \n")

      x = 100
      expect(screen_text(canvas, width: 3, height: 1)).to eq("  •\n")

      canvas.shapes = [dot(50, 50)]
      expect([canvas.shapes, screen_text(canvas, width: 3, height: 1)]).to eq([[dot(50, 50)], " • \n"])
    end

    it "draws on tiny areas and without shapes without raising" do
      canvas = described_class.new(shapes: [dot(0, 0), dot(100, 100)])

      expect(screen_text(canvas, width: 0, height: 0)).to eq("")
      expect(screen_text(canvas, width: 1, height: 1)).to eq("⡈\n")
      expect(screen_text(described_class.new, width: 3, height: 1)).to eq("   \n")
    end

    it "keeps the theme background, or paints background_color" do
      expect(cell_at(described_class.new, 1, 1).bg).to be_nil
      expect(cell_at(described_class.new(theme: nord), 1, 1).bg).to eq(Ratacharm::Theme.style(nord, :text).bg)
      expect(cell_at(described_class.new(theme: nord, background_color: :blue), 1, 1).bg).to eq(:blue)
    end

    describe "bounds ratatui cannot paint" do
      # The widget the canvas hands to a fake frame: on huge bounds the old
      # code's draw never returns, so the fake frame comes before screen_text.
      def widget_for(canvas)
        frame = Object.new
        def frame.area = RatatuiRuby::Layout::Rect.new(width: 10, height: 5)
        def frame.render_widget(widget, _area) = (@widget = widget)
        canvas.draw(frame, RatatuiRuby::Layout::Rect.new(width: 10, height: 5))
        frame.instance_variable_get(:@widget)
      end

      def line_across((left, right), (bottom, top)) = shape::Line.new(x1: left, y1: bottom, x2: right, y2: top, color: :red)

      it "draws no shapes on huge bounds, keeps the theme background and returns" do
        bounds = [[0.0, 5e306], [0.0, 100.0]]
        canvas = described_class.new(shapes: [line_across(*bounds)], x_bounds: bounds[0], y_bounds: bounds[1], theme: nord)

        expect(widget_for(canvas)).to have_attributes(shapes: [], background_color: Ratacharm::Theme.style(nord, :text).bg)
        expect(rows(screen_text(canvas, width: 10, height: 5))).to eq([" " * 10] * 5)
      end

      [
        [[-1e307, 1e307], [0.0, 100.0]],
        [[0.0, 100.0], [0.0, 5e306]],
        [[-5e306, 0.0], [0.0, 100.0]],
        [[Float::NAN, 100.0], [0.0, 100.0]],
        [[0.0, 100.0], [-Float::INFINITY, 100.0]],
        [[0.0, 1e300], [0.0, 100.0]]
      ].each do |x_bounds, y_bounds|
        it "draws no shapes with x_bounds #{x_bounds} and y_bounds #{y_bounds}" do
          finite = [x_bounds, y_bounds].map { |pair| pair.map { |value| value.finite? ? value : 0.0 } }
          canvas = described_class.new(shapes: [line_across(*finite)], x_bounds: x_bounds, y_bounds: y_bounds)

          expect(widget_for(canvas).shapes).to eq([])
        end
      end

      it "keeps the shapes on bounds under 1e300" do
        bounds = [[-9.9e299, 9.9e299], [-9.9e299, 9.9e299]]
        line = line_across(*bounds)

        expect(widget_for(described_class.new(shapes: [line], x_bounds: bounds[0], y_bounds: bounds[1])).shapes).to eq([line])
      end

      it "reads the bounds as the widget does, so numeric strings still paint" do
        line = line_across([0.0, 100.0], [0.0, 100.0])

        expect(widget_for(described_class.new(shapes: [line], x_bounds: ["0", "100"], y_bounds: [0, 100])).shapes).to eq([line])
      end
    end
  end

  describe "mouse" do
    let(:canvas) { described_class.new }

    it "maps the four corner cells onto the bounds' corners, within one cell" do
      screen_text(canvas, width: 10, height: 5) # cells of 10 x 20 canvas units

      corners = [[0, 0], [9, 0], [0, 4], [9, 4]].map { |x, y| canvas.handle_mouse(pane_click(x, y)).value }
      expect(corners).to eq([[5.0, 90.0], [95.0, 90.0], [5.0, 10.0], [95.0, 10.0]])
      [[0, 100], [100, 100], [0, 0], [100, 0]].zip(corners).each do |(corner_x, corner_y), (x, y)|
        expect([(x - corner_x).abs <= 10, (y - corner_y).abs <= 20]).to eq([true, true])
      end
    end

    it "maps clicks onto the part of a pane the screen shows, for a pane past its edges" do
      draw_text(width: 20, height: 6) { |frame, _| canvas.draw(frame, RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 30, height: 10)) }

      x, y = canvas.handle_mouse(pane_click(19, 5)).value # the last cell on the screen: 20 x 6 cells over the bounds
      expect([x, y.round(2)]).to eq([97.5, 8.33])
    end

    # Drawing a dot at the point a click returns must light the clicked cell.
    it "returns a point ratatui draws in the clicked cell, for every cell and marker" do
      %i[braille dot half_block].each do |marker|
        canvas = described_class.new(x_bounds: [-180, 180], y_bounds: [-90, 90], marker: marker)
        screen_text(canvas, width: 7, height: 4)
        points = (0...7).to_a.product((0...4).to_a).to_h { |x, y| [[x, y], canvas.handle_mouse(pane_click(x, y)).value] }

        points.each do |(x, y), point|
          canvas.shapes = [dot(*point)]
          expect(cell_at(canvas, x, y, width: 7, height: 4).fg).to eq(:red), "#{marker} cell #{[x, y]} → #{point}"
        end
      end
    end

    it "reports a drag as changed; releases, hovers, the wheel and clicks outside are nil" do
      screen_text(canvas, width: 10, height: 5)

      expect(canvas.handle_mouse(pane_click(3, 2, motion: true))).to eq(result.changed([35.0, 50.0]))
      expect(canvas.handle_mouse(Charming::Events::MouseEvent.new(button: 3, x: 3, y: 2, release: true))).to be_nil
      expect(canvas.handle_mouse(Charming::Events::MouseEvent.new(button: 3, x: 3, y: 2, motion: true))).to be_nil
      expect(canvas.handle_mouse(Charming::Events::MouseEvent.new(button: 64, x: 3, y: 2))).to be_nil
      expect([canvas.handle_mouse(pane_click(10, 0)), canvas.handle_mouse(pane_click(0, 5))]).to eq([nil, nil])
    end

    {right: 2, middle: 1}.each do |name, button|
      it "ignores a #{name} click or drag" do
        screen_text(canvas, width: 10, height: 5)

        expect(canvas.handle_mouse(pane_click(3, 2).with(button: button))).to be_nil
        expect(canvas.handle_mouse(pane_click(3, 2, motion: true).with(button: button))).to be_nil
      end
    end

    it "takes no clicks nor drags on bounds it cannot paint" do
      [[0.0, 5e306], [Float::NAN, 100.0]].each do |x_bounds|
        canvas = described_class.new(x_bounds: x_bounds)
        screen_text(canvas, width: 10, height: 5)

        expect([canvas.handle_mouse(pane_click(3, 2)), canvas.handle_mouse(pane_click(3, 2, motion: true))]).to eq([nil, nil]), x_bounds.inspect
      end
    end

    it "takes no keys, nor clicks before drawing" do
      expect(canvas.handle_key(key_event("enter"))).to be_nil
      expect(canvas.handle_mouse(pane_click(0, 0))).to be_nil
    end
  end

  describe "end to end" do
    let(:app) { CanvasSpecApp::Application.new }

    it "selects the clicked point" do
      frames = run_app(app, click(0, 1), release(0, 1), width: 20, height: 5)

      expect(frames.last).to include("log: 2.5,87.5")
    end

    it "repaints on a drag without a handler" do
      frames = run_app(app, drag(4, 2), width: 10, height: 5)

      expect(frames.size).to eq(2)
    end

    it "is no Tab stop, taking no keys, while its pane keeps the clicks" do
      controller = build_controller(CanvasSpecApp::HomeController)
      controller.dispatch(:show)

      expect(controller.focus.ring).to be_empty
      expect(controller.mouse_targets.map { |target| target[:name] }).to eq(%i[board])
    end
  end
end
