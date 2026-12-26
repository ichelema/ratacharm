# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/timer"

RSpec.describe Ratacharm::Components::Timer do
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }

  def row(component, width) = screen_text(component, width: width, height: 1).chomp

  def cell_at(component, x, y, width: 8)
    headless(width, 1) do
      Ratacharm::Renderer.new.render(component)
      RatatuiRuby.get_cell_at(x, y)
    end
  end

  it "draws the remaining time, then the label, as Charming does; hours from an hour up" do
    tea = described_class.new(duration: 90, label: "tea")

    expect([tea.duration, tea.remaining, tea.label]).to eq([90, 90, "tea"])
    expect(row(tea, 10)).to eq("01:30 tea ")
    expect(row(described_class.new(duration: 3675), 7)).to eq("1:01:15")
    expect(row(described_class.new(duration: 5, label: ""), 6)).to eq("00:05 ")
  end

  # ratatui refused Charming's string with such a label (TypeError); Charming shows it.
  it "draws a label read in a C locale or as bytes as UTF-8" do
    read = described_class.new(duration: 5, label: String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII)) # File.read in a C locale

    expect(row(read, 10)).to eq("00:05 café")
    expect(row(described_class.new(duration: 5, label: "\xC3\xA9t\xC3\xA9".b), 9)).to eq("00:05 été") # ENV, File.binread
  end

  # ratatui read the SGR codes as text: "02:30 [38;2;255;0;0mtea[0m".
  it "draws an ANSI-styled label in its own color, the time without it" do
    tea = described_class.new(duration: 150, label: Charming::UI::Style.new(foreground: "#ff0000").render("tea"))

    expect(row(tea, 10)).to eq("02:30 tea ")
    expect([cell_at(tea, 6, 0, width: 10).fg, cell_at(tea, 8, 0, width: 10).fg]).to eq(["#ff0000", "#ff0000"])
    expect([cell_at(tea, 0, 0, width: 10).fg, cell_at(tea, 5, 0, width: 10).fg]).to eq([nil, nil])
  end

  it "keeps the label's color when expired, the time yellow" do
    tea = described_class.new(duration: 1, label: "\e[38;2;255;0;0mtea\e[0m").tick

    expect(row(tea, 10)).to eq("00:00 tea ")
    expect([cell_at(tea, 0, 0, width: 10).fg, cell_at(tea, 6, 0, width: 10).fg]).to eq([:yellow, "#ff0000"])
  end

  it "expands a tab in the label from the start of the row" do
    expect(row(described_class.new(duration: 5, label: "a\tb"), 10)).to eq("00:05 a b ")
  end

  it "counts down one second per tick by default, clamped at zero, returning itself" do
    timer = described_class.new(duration: 2)

    expect(timer.tick).to equal(timer)
    expect([timer.remaining, timer.expired?, row(timer, 5)]).to eq([1, false, "00:01"])
    timer.tick(5)
    expect([timer.remaining, timer.expired?, row(timer, 5)]).to eq([0, true, "00:00"])
  end

  it "counts fractional ticks and draws whole seconds" do
    timer = described_class.new(duration: 5)
    3.times { timer.tick(0.25) }

    expect([timer.remaining, row(timer, 5)]).to eq([4.25, "00:04"])
  end

  # Charming kept the float error of each tick: ten ticks of 0.1 left 1.4e-16 s.
  it "expires on the tick that reaches the duration, whatever the fraction" do
    [[1, 0.1, 10], [3, 0.3, 10], [1, 1.0 / 3, 3], [60, 1.0 / 60, 3600], [15, 0.1 * 3, 50], [3600, 0.1, 36_000]].each do |duration, step, ticks|
      timer = described_class.new(duration: duration)

      (ticks - 1).times { timer.tick(step) }
      expect(timer).not_to be_expired, "#{duration} s expired before tick #{ticks} of #{step}"
      expect(timer.tick(step)).to be_expired, "#{duration} s not expired at tick #{ticks} of #{step}"
    end
  end

  it "reaches each whole second on its tick, and keeps what is left between two" do
    timer = described_class.new(duration: 2)

    expect(Array.new(5) { timer.tick(0.2).remaining }).to match([1.8, 1.6, 1.4, 1.2].map { |left| be_within(1e-9).of(left) } + [eql(1.0)])
    expect(row(timer, 5)).to eq("00:01")
    expect(described_class.new(duration: 5).tick(1e-7).remaining).to be < 5
  end

  # Charming left 1.9999999999999991 and 5.9999999999999964: the clock showed a second less.
  it "reaches a whole second from below too, counting down or up" do
    down = described_class.new(duration: 3)
    up = described_class.new(duration: 5)
    10.times { down.tick(0.1) && up.tick(-0.1) }

    expect([down.remaining, up.remaining]).to match([eql(2.0), eql(6.0)])
    expect([row(down, 5), row(up, 5)]).to eq(["00:02", "00:06"])
  end

  it "takes what is left for a whole second only within a thousandth of the tick" do
    expect(described_class.new(duration: 5).tick(0.9995).remaining).to eql(4.0)
    expect(described_class.new(duration: 5).tick(0.995).remaining).to be_within(1e-9).of(4.005)
    expect(described_class.new(duration: 126).tick(0.125).tick(125).remaining).to eql(0.875) # exactly a thousandth
  end

  it "takes a whole, an infinite and a negative tick as Charming does" do
    expect(described_class.new(duration: 5).tick(2).remaining).to be(3)
    expect(described_class.new(duration: 5).tick(Float::INFINITY)).to be_expired
    expect(described_class.new(duration: 5).tick(-Float::INFINITY).remaining).to eq(Float::INFINITY)
    expect(described_class.new(duration: 5).tick(-0.5).remaining).to eq(5.5)
  end

  it "resets to the full duration" do
    timer = described_class.new(duration: 5).tick(5)

    expect(timer.reset).to equal(timer)
    expect([timer.remaining, timer.expired?]).to eq([5, false])
  end

  it "clamps a negative duration to zero, expired from the start" do
    timer = described_class.new(duration: -3)

    expect([timer.duration, timer.expired?]).to eq([0, true])
  end

  it "paints the expired state with :warn — yellow without a theme — and :text before" do
    timer = described_class.new(duration: 1)
    expect(cell_at(timer, 0, 0).fg).to be_nil
    expect(cell_at(timer.tick, 0, 0).fg).to eq(:yellow)

    themed = described_class.new(duration: 1, theme: nord)
    expect(cell_at(themed, 0, 0).fg).to eq(Ratacharm::Theme.style(nord, :text).fg)
    expect(cell_at(themed.tick, 0, 0).fg).to eq(Ratacharm::Theme.style(nord, :warn).fg)
  end

  it "is display only" do
    timer = described_class.new(duration: 1)

    expect(timer.handle_key(key_event("enter"))).to be_nil
    expect(timer.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0))).to be_nil
  end

  it "draws on tiny areas without raising" do
    timer = described_class.new(duration: 60, label: "tea")

    expect(screen_text(timer, width: 0, height: 0)).to eq("")
    expect(screen_text(timer, width: 1, height: 1)).to eq("0\n")
    expect {
      draw_text(width: 2, height: 2) { |frame, _| timer.draw(frame, RatatuiRuby::Layout::Rect.new(width: 0, height: 0)) }
    }.not_to raise_error
  end
end
