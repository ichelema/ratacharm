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

  it "has nothing to invalidate (ratatui repaints from its own buffers)" do
    expect(described_class.new.invalidate).to be_nil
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
