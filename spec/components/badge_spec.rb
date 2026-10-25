# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/badge"

RSpec.describe Ratacharm::Components::Badge do
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }

  def cell(component, x, width: 8)
    headless(width, 1) do
      Ratacharm::Renderer.new.render(component)
      RatatuiRuby.get_cell_at(x, 0)
    end
  end

  it "draws the label padded by one space on each side" do
    expect(screen_text(described_class.new(label: "v1.2"), width: 8, height: 1)).to eq(" v1.2   \n")
  end

  it "paints only the pill's cells, reversed without a theme" do
    badge = described_class.new(label: "ok")

    expect((0..3).map { |x| cell(badge, x).modifiers }).to eq([[:reversed]] * 4)
    expect(cell(badge, 4).modifiers).to eq([])
  end

  it "paints with the theme's :selected token, or the token it is given" do
    selected = Ratacharm::Theme.style(nord, :selected)
    warn = Ratacharm::Theme.style(nord, :warn)

    themed = cell(described_class.new(label: "ok", theme: nord), 1)
    expect([themed.fg, themed.bg, themed.modifiers]).to eq([selected.fg, selected.bg, selected.modifiers])
    expect(cell(described_class.new(label: "ok", token: :warn, theme: nord), 1).fg).to eq(warn.fg)
    expect(cell(described_class.new(label: "ok", token: :warn), 1).modifiers).to eq([:reversed])
  end

  it "measures its width in display columns, so a pane sized with it fits the pill" do
    badge = described_class.new(label: "日本")

    expect(badge.width).to eq(6)
    expect(cell(badge, 5).modifiers).to eq([:reversed])
    expect(cell(badge, 6).modifiers).to eq([])
  end

  # ratatui drops "\t" while Text.width counts it: the width was one column off.
  it "draws a tab in the label as spaces to the next 8-column stop, and counts them in its width" do
    badge = described_class.new(label: "v1\t2")

    expect(badge.width).to eq(11)
    expect(screen_text(badge, width: 12, height: 1)).to eq(" v1      2  \n")
  end

  # Expanding the tabs split the label, which raises on stray bytes.
  it "draws and measures a label read in a C locale as UTF-8" do
    badge = described_class.new(label: String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII)) # File.read in a C locale

    expect(badge.width).to eq(6)
    expect(screen_text(badge, width: 8, height: 1)).to eq(" café   \n")
  end

  it "re-reads a callable label on every draw" do
    count = 1
    badge = described_class.new(label: -> { "#{count} new" })
    count = 12

    expect([badge.label, badge.width]).to eq(["12 new", 8])
    expect(screen_text(badge, width: 8, height: 1)).to eq(" 12 new \n")
  end

  it "handles no keys and no mouse" do
    badge = described_class.new(label: "ok")

    expect(badge.handle_key(key_event("enter"))).to be_nil
    expect(badge.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0))).to be_nil
  end

  it "never raises on tiny areas" do
    badge = described_class.new(label: "ok")

    [[0, 0], [1, 1]].each do |width, height|
      expect {
        draw_text(width: 2, height: 2) { |frame, _| badge.draw(frame, RatatuiRuby::Layout::Rect.new(width: width, height: height)) }
      }.not_to raise_error
    end
    expect(screen_text(badge, width: 2, height: 1)).to eq(" o\n")
  end
end
