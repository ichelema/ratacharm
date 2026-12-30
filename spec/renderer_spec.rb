# frozen_string_literal: true

require "spec_helper"
require "open3"

RSpec.describe Ratacharm::Renderer do
  it "draws callable bodies with the frame" do
    body = ->(frame) { frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "callable"), frame.area) }

    expect(screen_text(body, width: 20, height: 2)).to start_with("callable")
  end

  it "draws objects that respond to draw(frame, area) on the full area" do
    body = Object.new
    def body.draw(frame, area) = frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "#{area.width}x#{area.height}"), area)

    expect(screen_text(body, width: 20, height: 3)).to start_with("20x3")
  end

  # Checks the class, not a Clear past the buffer: on the raw frame that panics
  # and kills the whole spec process.
  it "hands draw-only bodies a ClippedFrame, not RatatuiRuby's raw frame" do
    body = double(draw: nil)
    screen_text(body, width: 4, height: 1)

    expect(body).to have_received(:draw).with(an_instance_of(Ratacharm::ClippedFrame), anything)
  end

  it "draws strings with their ANSI styling as cells, not escape codes" do
    headless(30, 3) do
      described_class.new.render("\e[1;31mboom\e[0m ok")

      expect(RatatuiRuby.get_buffer_content).to start_with("boom ok")
      cell = RatatuiRuby.get_cell_at(0, 0)
      expect([cell.fg, cell.modifiers]).to eq([:red, [:bold]])
    end
  end

  # ICH-818: integration/no_color_spec.rb reads what it changes on a terminal.
  describe "with no_color: true" do
    let(:styled) do
      style = RatatuiRuby::Style::Style.new(fg: :red, bg: :blue, underline_color: :green, modifiers: %i[bold reversed])
      RatatuiRuby::Widgets::Paragraph.new(text: "x", style: style)
    end

    # The first cell once the block has drawn.
    def cell
      headless(4, 1) do
        yield described_class.new(no_color: true)
        RatatuiRuby.get_cell_at(0, 0)
      end
    end

    it "takes the colors off every kind of body, and keeps its text and modifiers" do
      drawable = double
      allow(drawable).to receive(:draw) { |frame, area| frame.render_widget(styled, area) }

      [->(frame) { frame.render_widget(styled, frame.area) }, drawable, "\e[1;7;31;44mx\e[0m"].each do |body|
        drawn = cell { |renderer| renderer.render(body) }

        expect(drawn).to eq(RatatuiRuby::Buffer::Cell.new(symbol: "x", modifiers: %i[bold reversed]))
      end
    end

    # RatatuiRuby writes the frame before it raises the error again.
    it "takes them off a frame whose body fails halfway" do
      body = lambda do |frame|
        frame.render_widget(styled, frame.area)
        raise "halfway"
      end
      drawn = cell { |renderer| expect { renderer.render(body) }.to raise_error("halfway") }

      expect(drawn).to eq(RatatuiRuby::Buffer::Cell.new(symbol: "x", modifiers: %i[bold reversed]))
    end
  end

  # ICH-376: ratatui writes only the cells that differ from the frame before, so
  # what another program wrote on the screen stayed there. The test terminal
  # shows no stray output: the examples read the buffer after each draw instead.
  describe "#invalidate" do
    let(:renderer) { described_class.new }
    let(:blank) { RatatuiRuby::Buffer::Cell.new(symbol: " ") }

    around { |example| headless(12, 3) { example.run } }

    # The buffer's cells after each draw the block makes.
    def screens
      seen = []
      allow(RatatuiRuby).to receive(:draw).and_wrap_original do |draw, *args, &block|
        draw.call(*args, &block)
        seen << Array.new(3) { |y| Array.new(12) { |x| RatatuiRuby.get_cell_at(x, y) } }.flatten(1)
      end
      yield
      seen
    end

    # A wide character, an emoji whose trailing cell ratatui compares too, and a
    # row that looks like the hidden blanks.
    def view(frame)
      hidden = RatatuiRuby::Style::Style.new(modifiers: [:hidden])
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "漢 text\n❤️ emoji"), frame.area)
      frame.render_widget(RatatuiRuby::Widgets::Block.new(borders: [], style: hidden), RatatuiRuby::Layout::Rect.new(x: 0, y: 2, width: 12, height: 1))
    end

    it "makes the next frame write every cell, then start from a blank screen like the first one" do
      first = screens { renderer.render(method(:view)) }.last
      renderer.invalidate
      hidden, cleared, again = screens { renderer.render(method(:view)) }

      expect(cleared).to all(eq(blank))
      expect(hidden).to all(satisfy { it != blank }) # so the blank frame writes them all
      expect(again).to eq(first)
    end

    it "holds for one frame" do
      renderer.invalidate
      renderer.render("one")

      expect(screens { renderer.render("two") }.size).to eq(1)
    end

    # SIGCONT's trap runs anywhere in the main thread, a draw included.
    it "holds for the frame after when it comes while a frame draws" do
      renderer.invalidate
      renderer.render(->(_frame) { renderer.invalidate })

      expect(screens { renderer.render("next") }.size).to eq(3)
    end

    it "holds for the frame after when it comes while the blanks draw" do
      renderer.invalidate
      allow(RatatuiRuby).to receive(:draw).and_call_original
      allow(RatatuiRuby).to receive(:draw).with(described_class::HIDDEN_BLANKS) { renderer.invalidate }
      renderer.render("now")

      expect(screens { renderer.render("next") }.size).to eq(3)
    end
  end
end

RSpec.describe Ratacharm::ClippedFrame do
  let(:widgets) { RatatuiRuby::Widgets }

  # ratatui's Clear panics (an unrescuable `fatal`) on cells past the buffer; a
  # regression here kills the whole spec process instead of failing one example.
  it "clips widgets that extend past the buffer instead of crashing" do
    body = lambda do |frame|
      frame.render_widget(widgets::Paragraph.new(text: "top"), frame.area)
      frame.render_widget(widgets::Clear.new, RatatuiRuby::Layout::Rect.new(x: 0, y: 2, width: 20, height: 9))
    end

    expect(screen_text(body, width: 10, height: 3)).to eq("top       \n          \n          \n")
  end

  it "accepts rects that start at negative coordinates and skips fully hidden ones" do
    body = lambda do |frame|
      frame.render_widget(widgets::Paragraph.new(text: "abc"), RatatuiRuby::Layout::Rect.new(x: -1, y: 0, width: 4, height: 1))
      frame.render_widget(widgets::Clear.new, RatatuiRuby::Layout::Rect.new(x: 30, y: 30, width: 2, height: 2))
      frame.render_widget(widgets::Clear.new, RatatuiRuby::Layout::Rect.new(x: 0, y: 1, width: 0, height: 1))
      # `area.width - 4` on a 3-column terminal
      frame.render_widget(widgets::Paragraph.new(text: "x"), RatatuiRuby::Layout::Rect.new(x: 2, y: 0, width: -1, height: 1))
      frame.render_stateful_widget(widgets::List.new(items: %w[a]), RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 2, height: -3), RatatuiRuby::ListState.new(0))
    end

    expect(screen_text(body, width: 5, height: 2).lines.first).to start_with("abc")
  end

  it "clips stateful widgets and ignores cursor positions outside the frame" do
    state = RatatuiRuby::ListState.new(1)
    body = lambda do |frame|
      frame.render_stateful_widget(widgets::List.new(items: %w[a b c], highlight_symbol: ">"), RatatuiRuby::Layout::Rect.new(x: 0, y: 1, width: 6, height: 9), state)
      frame.set_cursor_position(2, 1)
      frame.set_cursor_position(40, 40)
    end

    expect(screen_text(body, width: 6, height: 3)).to eq("      \n a    \n>b    \n")
    cursor = headless(6, 3) do
      Ratacharm::Renderer.new.render(body)
      RatatuiRuby.get_cursor_position
    end
    expect(cursor).to eq([2, 1])
  end

  # Same panic class as Clear: ratatui asserts the ratio of both gauges.
  it "clamps gauge ratios outside 0..1 (and NaN) instead of crashing" do
    row = ->(y) { RatatuiRuby::Layout::Rect.new(x: 0, y: y, width: 10, height: 1) }
    body = lambda do |frame|
      frame.render_widget(widgets::Gauge.new(ratio: 1.5, label: "full"), row.call(0))
      frame.render_widget(widgets::LineGauge.new(ratio: -0.2, label: "none"), row.call(1))
      frame.render_widget(widgets::Gauge.new(ratio: Float::NAN, label: "nan"), row.call(2))
    end

    screen = screen_text(body, width: 10, height: 3).lines
    expect(screen[0]).to eq("███full ██\n") # full, not empty ("   full   ")
    expect(screen[1]).to start_with("none").and include("░")
    expect(screen[2]).to include("nan")
  end

  # ratatui draws the children of Block, Layout, Overlay and Center itself, so
  # a gauge among them never reaches render_widget. The panic is a fatal that
  # kills Ruby, so the gauges draw in a child process.
  it "clamps the ratio of gauges nested in Block, Layout, Overlay and Center" do
    script = <<~RUBY
      require "ratacharm"
      require "ratacharm/test_helper"
      include Ratacharm::TestHelper
      W = RatatuiRuby::Widgets
      L = RatatuiRuby::Layout
      def show(widget, height) = puts(screen_text(->(frame) { frame.render_widget(widget, frame.area) }, width: 10, height: height))
      full = W::Gauge.new(ratio: 1.5, label: "full")
      show(W::Block.new(borders: [], children: [full]), 1)
      show(L::Layout.new(constraints: [L::Constraint.fill], children: [full]), 1)
      show(W::Overlay.new(layers: [full]), 1)
      show(W::Center.new(child: full), 1)
      show(L::Layout.new(constraints: [L::Constraint.length(1)] * 3, children: [
        W::Block.new(borders: [], children: [W::LineGauge.new(ratio: -0.2, label: "none")]),
        W::Block.new(borders: [], children: [W::Gauge.new(ratio: Float::NAN, label: "nan")]),
        W::Paragraph.new(text: "plain")
      ]), 3)
    RUBY
    output, status = Open3.popen2e(RbConfig.ruby, "-I", File.expand_path("../lib", __dir__), "-e", script) do |_, out, child|
      Process.kill(:KILL, child.pid) unless child.join(30)
      [out.read.force_encoding(Encoding::UTF_8), child.value]
    end

    expect([output.lines.map(&:rstrip), status.exitstatus]).to eq([["███full ██"] * 4 + ["none ░░░░░", "   nan", "plain"], 0])
  end

  # On bounds of 1e300 or more ratatui's canvas math can overflow, and the draw
  # never returns: only SIGKILL ends the app. The widget that reaches ratatui is
  # checked on a fake frame first, so the old behavior fails instead of hanging.
  describe "a raw Canvas or Chart with bounds ratatui cannot plot" do
    let(:frame) { double(area: RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 10, height: 5)) }

    def canvas(x_bounds, y_bounds)
      line = widgets::Shape::Line.new(x1: 0.0, y1: 0.0, x2: 1.0, y2: 1.0, color: :red)
      widgets::Canvas.new(shapes: [line], x_bounds: x_bounds, y_bounds: y_bounds, background_color: :blue)
    end

    def chart(x_bounds, y_bounds)
      axes = [x_bounds, y_bounds].map { |bounds| widgets::Axis.new(bounds: bounds, labels: %w[a b]) }
      widgets::Chart.new(datasets: [widgets::Dataset.new(name: "d", data: [[0, 0], [1, 1]])], x_axis: axes[0], y_axis: axes[1])
    end

    def handed(widget)
      received = nil
      allow(frame).to receive(:render_widget) { |drawn, _| received = drawn }
      described_class.new(frame).render_widget(widget, frame.area)
      received
    end

    [
      [[0.0, 5e306], [0.0, 1.0]],
      [[-5e306, 0.0], [0.0, 1.0]],
      [[0.0, 1.0], [0.0, 1e300]],
      [[0.0, 1.0], [-1e300, 0.0]],
      [[Float::NAN, 1.0], [0.0, 1.0]],
      [[0.0, 1.0], [0.0, Float::INFINITY]],
      [[100.0, 0.0], [0.0, 1.0]],
      [[0.0, 1.0], [5.0, 3.0]]
    ].each do |bounds|
      it "keeps the canvas without its shapes with bounds #{bounds}" do
        expect(handed(canvas(*bounds))).to eq(canvas(*bounds).with(shapes: []))
      end

      it "keeps the chart without its datasets with bounds #{bounds}" do
        expect(handed(chart(*bounds))).to eq(chart(*bounds).with(datasets: []))
      end
    end

    it "hands both over unchanged with bounds under 1e300, equal ones included" do
      [[[-9.9e299, 9.9e299], [-9.9e299, 9.9e299]], [[2.0, 2.0], [2.0, 2.0]]].each do |bounds|
        [canvas(*bounds), chart(*bounds)].each { |widget| expect(handed(widget)).to eq(widget) }
      end
    end

    # Every point is out of bounds in reverse order, so ratatui draws no line, but
    # with a NaN coordinate its clipping loop never ends.
    it "returns from a NaN coordinate on bounds in reverse order, in Components::Canvas too" do
      line = widgets::Shape::Line.new(x1: 10, y1: 10, x2: Float::NAN, y2: 10, color: :red)
      drawn = [
        widgets::Canvas.new(shapes: [line], x_bounds: [100, 0]),
        Ratacharm::Components::Canvas.new(shapes: [line], y_bounds: [100, 0]),
        chart([0, 1], [5, 3]).with(datasets: [widgets::Dataset.new(name: "d", data: [[0, 1], [1, Float::NAN]])])
      ]
      expect(drawn.map { |widget| handed(widget) }).to match([have_attributes(shapes: []), have_attributes(shapes: []), have_attributes(datasets: [])])

      blank = "          \n" * 5
      expect(drawn.map { |widget| draw_text(width: 10, height: 5) { |clipped, area| clipped.render_widget(widget, area) } })
        .to eq([blank, blank, "b│        \n │        \na│        \n └────────\n a       b\n"])
    end

    it "covers those inside Block, Layout, Overlay and Center" do
      wrap = lambda do |child|
        [
          widgets::Block.new(children: [child]),
          RatatuiRuby::Layout::Layout.new(constraints: [RatatuiRuby::Layout::Constraint.fill], children: [child]),
          widgets::Overlay.new(layers: [child]),
          widgets::Center.new(child: child)
        ]
      end

      [[canvas([0.0, 5e306], [0.0, 1.0]), {shapes: []}], [chart([0.0, 1.0], [0.0, 5e307]), {datasets: []}]].each do |widget, emptied|
        wrap.call(widget).zip(wrap.call(widget.with(**emptied))).each { |container, safe| expect(handed(container)).to eq(safe) }
      end
    end

    it "draws the canvas background and the chart axes, and returns" do
      line = widgets::Shape::Line.new(x1: 0.0, y1: 0.0, x2: 5e306, y2: 1.0, color: :red)
      huge_canvas = canvas([0.0, 5e306], [0.0, 1.0]).with(shapes: [line])
      huge_chart = chart([0.0, 1.0], [0.0, 5e307]).with(datasets: [widgets::Dataset.new(name: "d", data: [[0, 0], [1, 5e307]])])
      expect(handed(huge_canvas).shapes).to eq([])
      expect(handed(huge_chart).datasets).to eq([])

      headless(10, 5) do
        Ratacharm::Renderer.new.render(->(clipped) { clipped.render_widget(huge_canvas, clipped.area) })
        expect(RatatuiRuby.get_cell_at(9, 4)).to have_attributes(symbol: " ", bg: :blue)
      end
      expect(draw_text(width: 10, height: 5) { |clipped, area| clipped.render_widget(huge_chart, area) })
        .to eq("b│        \n │        \na│        \n └────────\n a       b\n")
    end
  end

  it "hands ratatui containers without gauges unchanged" do
    raw = double(area: RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 4, height: 1), render_widget: nil)
    block = widgets::Block.new(children: [widgets::Paragraph.new(text: "a"), RatatuiRuby::Layout::Layout.new(children: [widgets::Center.new(child: widgets::Clear.new)])])
    described_class.new(raw).render_widget(block, raw.area)

    expect(raw).to have_received(:render_widget).with(block, raw.area)
  end

  # ratatui skips objects it does not know, silently.
  it "draws Ratacharm components and views given to render_widget in the rect" do
    button = Ratacharm::Components::Button.new(label: "Go")
    body = lambda do |frame|
      frame.render_widget(button, RatatuiRuby::Layout::Rect.new(x: 2, y: 1, width: 6, height: 1))
      frame.render_widget(Ratacharm::View.new.tap { |v| v.define_singleton_method(:draw) { |f, a| f.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "v#{a.x}"), a) } },
        RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 3, height: 1))
    end

    expect(screen_text(body, width: 8, height: 2)).to eq("v0      \n  #{screen_text(button, width: 6, height: 1).chomp}\n")
  end

  it "hands components given to render_widget the ClippedFrame, so their own widgets stay clipped" do
    component = double(draw: nil)
    screen_text(->(frame) { frame.render_widget(component, frame.area) }, width: 4, height: 1)

    expect(component).to have_received(:draw).with(an_instance_of(Ratacharm::ClippedFrame), anything)
  end

  # With y: 0 Rect#intersects? is already false; y: 2 inside a 3-row buffer
  # reaches the height check, and ratatui raises RangeError on height -1.
  it "skips rects with a negative height inside the buffer" do
    body = lambda do |frame|
      frame.render_widget(widgets::Paragraph.new(text: "top"), frame.area)
      frame.render_widget(widgets::Paragraph.new(text: "x"), RatatuiRuby::Layout::Rect.new(x: 0, y: 2, width: 4, height: -1))
    end

    expect(screen_text(body, width: 4, height: 3)).to eq("top \n    \n    \n")
  end
end
