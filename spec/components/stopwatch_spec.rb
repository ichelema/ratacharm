# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/stopwatch"

RSpec.describe Ratacharm::Components::Stopwatch do
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }

  def row(component, width) = screen_text(component, width: width, height: 1).chomp

  def cell_at(component, x, y)
    headless(8, 1) do
      Ratacharm::Renderer.new.render(component)
      RatatuiRuby.get_cell_at(x, y)
    end
  end

  it "starts stopped at zero" do
    stopwatch = described_class.new

    expect([stopwatch.elapsed, stopwatch.running?]).to eq([0, false])
    expect(row(stopwatch, 6)).to eq("00:00 ")
  end

  it "accumulates ticks only while running, one second by default, returning itself" do
    stopwatch = described_class.new
    expect(stopwatch.tick).to equal(stopwatch)
    expect(stopwatch.elapsed).to eq(0)

    expect(stopwatch.start).to equal(stopwatch)
    stopwatch.tick.tick(64)
    expect([stopwatch.elapsed, stopwatch.running?, row(stopwatch, 5)]).to eq([65, true, "01:05"])

    expect(stopwatch.stop).to equal(stopwatch)
    stopwatch.tick(10)
    expect([stopwatch.elapsed, stopwatch.running?]).to eq([65, false])
  end

  it "accumulates fractional ticks and draws whole seconds" do
    stopwatch = described_class.new.start
    6.times { stopwatch.tick(0.5) }

    expect([stopwatch.elapsed, row(stopwatch, 5)]).to eq([3.0, "00:03"])
  end

  it "toggles between running and stopped" do
    stopwatch = described_class.new

    expect(stopwatch.toggle).to equal(stopwatch)
    expect(stopwatch.running?).to be true
    expect(stopwatch.toggle.running?).to be false
  end

  it "resets to zero and stops" do
    stopwatch = described_class.new.start.tick(30)

    expect(stopwatch.reset).to equal(stopwatch)
    expect([stopwatch.elapsed, stopwatch.running?, row(stopwatch, 5)]).to eq([0, false, "00:00"])
  end

  it "draws the time, then the label, as Charming does; hours past an hour" do
    stopwatch = described_class.new(label: "lap").start.tick(3665)

    expect(stopwatch.label).to eq("lap")
    expect(row(stopwatch, 14)).to eq("1:01:05 lap   ")
    expect(row(described_class.new(label: ""), 6)).to eq("00:00 ")
  end

  # ratatui refused Charming's string with such a label (TypeError); Charming shows it.
  it "draws a label read in a C locale or as bytes as UTF-8" do
    read = described_class.new(label: String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII)) # File.read in a C locale

    expect(row(read, 10)).to eq("00:00 café")
    expect(row(described_class.new(label: "\xC3\xA9t\xC3\xA9".b), 9)).to eq("00:00 été") # ENV, File.binread
  end

  it "paints with the theme's :text token, ratatui's default without a theme" do
    stopwatch = described_class.new
    expect(cell_at(stopwatch, 0, 0).fg).to be_nil

    stopwatch.app_theme = nord
    expect(cell_at(stopwatch, 0, 0)).to have_attributes(fg: Ratacharm::Theme.style(nord, :text).fg, bg: Ratacharm::Theme.style(nord, :text).bg)
  end

  it "is display only" do
    stopwatch = described_class.new

    expect(stopwatch.handle_key(key_event("space"))).to be_nil
    expect(stopwatch.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0))).to be_nil
  end

  it "draws on tiny areas without raising" do
    stopwatch = described_class.new(label: "lap")

    expect(screen_text(stopwatch, width: 0, height: 0)).to eq("")
    expect(screen_text(stopwatch, width: 1, height: 1)).to eq("0\n")
    expect {
      draw_text(width: 2, height: 2) { |frame, _| stopwatch.draw(frame, RatatuiRuby::Layout::Rect.new(width: 0, height: 0)) }
    }.not_to raise_error
  end
end
