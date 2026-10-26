# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/timer"

RSpec.describe Ratacharm::Components::Timer do
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }

  def row(component, width) = screen_text(component, width: width, height: 1).chomp

  def cell_at(component, x, y)
    headless(8, 1) do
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
