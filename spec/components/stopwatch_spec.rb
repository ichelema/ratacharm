# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/stopwatch"

RSpec.describe Ratacharm::Components::Stopwatch do
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }

  def row(component, width) = screen_text(component, width: width, height: 1).chomp

  def cell_at(component, x, y, width: 8)
    headless(width, 1) do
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

  # Charming kept the float error of each tick: ten ticks of 0.1 made 0.9999999999999999 s.
  it "shows a second on the tick that reaches it, not one tick later" do
    stopwatch = described_class.new.start

    9.times { stopwatch.tick(0.1) }
    expect(row(stopwatch, 5)).to eq("00:00")
    stopwatch.tick(0.1)
    expect([stopwatch.elapsed, row(stopwatch, 5)]).to match([eql(1.0), "00:01"])
  end

  it "reaches every whole second of an hour on its tick, whatever the fraction" do
    {0.1 => 10, 0.2 => 5, 1.0 / 3 => 3, 1.0 / 30 => 30, 1.0 / 60 => 60}.each do |step, ticks|
      stopwatch = described_class.new.start
      wrong = (1..3600).reject do |second|
        (ticks - 1).times { stopwatch.tick(step) }
        [stopwatch.elapsed.floor, stopwatch.tick(step).elapsed] == [second - 1, second]
      end

      expect(wrong).to be_empty, "ticks of #{step}: wrong at #{wrong.first(5)} s"
    end
  end

  it "keeps the fraction between two seconds, through a pause too" do
    expect(described_class.new.start.tick(0.25).tick(0.25).tick(0.25).elapsed).to eql(0.75)

    paused = described_class.new.start
    5.times { paused.tick(0.1) }
    paused.stop.tick(0.1).start
    5.times { paused.tick(0.1) }
    expect(paused.elapsed).to eql(1.0)
  end

  it "does not round while stopped, however long the tick" do
    expect(described_class.new.start.tick(0.995).stop.tick(10).elapsed).to eql(0.995)
  end

  it "takes the time for a whole second only within a thousandth of the tick" do
    expect(described_class.new.start.tick(0.9995).elapsed).to eql(1.0)
    expect(described_class.new.start.tick(0.995).elapsed).to eql(0.995)
    expect(described_class.new.start.tick(0.0001).elapsed).to eql(0.0001)
    expect(described_class.new.start.tick(0.125).tick(125).elapsed).to eql(125.125) # exactly a thousandth
  end

  it "adds a whole and an infinite tick as Charming does" do
    expect(described_class.new.start.tick(2).tick(3).elapsed).to be(5)
    expect(described_class.new.start.tick(Float::INFINITY).elapsed).to eq(Float::INFINITY)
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

  # ratatui read the SGR codes as text: "00:00 [38;2;255;0;0mtea[0m".
  it "draws an ANSI-styled label in its own color, the time without it" do
    tea = described_class.new(label: Charming::UI::Style.new(foreground: "#ff0000").render("tea"))

    expect(row(tea, 10)).to eq("00:00 tea ")
    expect([cell_at(tea, 6, 0, width: 10).fg, cell_at(tea, 8, 0, width: 10).fg]).to eq(["#ff0000", "#ff0000"])
    expect([cell_at(tea, 0, 0, width: 10).fg, cell_at(tea, 5, 0, width: 10).fg]).to eq([nil, nil])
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
