# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/sparkline"

RSpec.describe Ratacharm::Components::Sparkline do
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }

  def cell_at(component, x, y, width: 4, height: 1)
    headless(width, height) do
      Ratacharm::Renderer.new.render(component)
      RatatuiRuby.get_cell_at(x, y)
    end
  end

  it "starts empty, takes nil as no values, and draws nothing for them" do
    expect(described_class.new.values).to eq([])
    expect(described_class.new(values: nil).values).to eq([])
    expect(screen_text(described_class.new(values: nil), width: 4, height: 1)).to eq("    \n")
  end

  it "pushes samples, dropping the oldest beyond capacity" do
    sparkline = described_class.new(capacity: 3)

    expect(sparkline.push(1)).to equal(sparkline)
    4.times { |index| sparkline.push(index + 2) }
    expect(sparkline.values).to eq([3, 4, 5])

    sparkline.values = (1..10).to_a
    expect(sparkline.values).to eq([8, 9, 10])
    expect(described_class.new(values: [1, 2]).push(3).values).to eq([1, 2, 3])
  end

  it "draws one bar per value, scaled to the largest value or to max:" do
    expect(screen_text(described_class.new(values: (0..8).to_a), width: 9, height: 1)).to eq(" ▁▂▃▄▅▆▇█\n")
    expect(screen_text(described_class.new(values: [4, 8], max: 16), width: 2, height: 1)).to eq("▂▄\n")
    expect(screen_text(described_class.new(values: [2, 4, 8]), width: 3, height: 2)).to eq("  █\n▄██\n")
  end

  it "shows the newest values when they outnumber the columns" do
    expect(screen_text(described_class.new(values: (1..8).to_a), width: 4, height: 1)).to eq("▅▆▇█\n")
  end

  it "starts at the right edge with direction: :right_to_left" do
    expect(screen_text(described_class.new(values: [8, 4], direction: :right_to_left), width: 4, height: 1)).to eq("  ▄█\n")
  end

  it "leaves a gap for nil, NaN and infinity, and an empty bar for a negative value" do
    expect(screen_text(described_class.new(values: [8, nil, -3, 8]), width: 4, height: 1)).to eq("█  █\n")
    expect(screen_text(described_class.new(values: [8, Float::NAN, Float::INFINITY, 8]), width: 4, height: 1)).to eq("█  █\n")
  end

  it "clamps values and max: to ratatui's u64 instead of raising" do
    expect(screen_text(described_class.new(values: [5, 10**20, 1e20]), width: 3, height: 1)).to eq("   \n")
    expect(screen_text(described_class.new(values: [5], max: 2**64), width: 1, height: 1)).to eq(" \n")
    expect(screen_text(described_class.new(values: [5], max: Float::INFINITY), width: 1, height: 1)).to eq(" \n")
    expect(screen_text(described_class.new(values: [5], max: -1), width: 1, height: 1)).to eq(" \n")
    expect(screen_text(described_class.new(values: [4, 8], max: Float::NAN), width: 2, height: 1))
      .to eq(screen_text(described_class.new(values: [4, 8]), width: 2, height: 1)) # NaN: the largest value
  end

  it "draws on tiny areas without raising" do
    sparkline = described_class.new(values: [1, 2])

    expect(screen_text(sparkline, width: 0, height: 0)).to eq("")
    expect(screen_text(sparkline, width: 1, height: 1)).to eq("█\n")
  end

  it "is display only" do
    sparkline = described_class.new(values: [1])

    expect(sparkline.handle_key(key_event("enter"))).to be_nil
    expect(sparkline.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0))).to be_nil
  end

  describe "styling" do
    it "paints the bars with :info — cyan without a theme" do
      expect(cell_at(described_class.new(values: [1]), 0, 0).fg).to eq(:cyan)
      expect(cell_at(described_class.new(values: [1], theme: nord), 0, 0).fg).to eq(Ratacharm::Theme.style(nord, :info).fg)
    end

    it "paints the bars with the focus style while focused" do
      sparkline = described_class.new(values: [1])
      sparkline.focused = true

      expect(cell_at(sparkline, 0, 0)).to have_attributes(fg: :yellow, modifiers: include(:bold))
    end
  end
end
