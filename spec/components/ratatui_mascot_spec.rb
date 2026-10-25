# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/ratatui_mascot"

RSpec.describe Ratacharm::Components::RatatuiMascot do
  let(:mascot) { described_class.new }

  # Cells the mascot paints (it colors every one it touches), as
  # [[min x, max x], [min y, max y]].
  def painted_box(component, width, height)
    cells = headless(width, height) do
      Ratacharm::Renderer.new.render(component)
      (0...height).flat_map { |y| (0...width).map { |x| [x, y, RatatuiRuby.get_cell_at(x, y)] } }
    end
    painted = cells.select { |_, _, cell| cell.fg || cell.bg }
    [painted.map(&:first).minmax, painted.map { |_, y, _| y }.minmax]
  end

  it "is 32 x 16 and paints exactly that box, in ratatui's indexed colors" do
    expect([mascot.width, mascot.height]).to eq([32, 16])
    expect(painted_box(mascot, 40, 20)).to eq([[0, 31], [0, 15]])

    headless(32, 16) do
      Ratacharm::Renderer.new.render(mascot)
      expect(RatatuiRuby.get_cell_at(20, 5)).to have_attributes(symbol: "█", fg: :indexed_252)
    end
  end

  it "draws inside its block, sized to fit borders and padding" do
    framed = described_class.new(block: RatatuiRuby::Widgets::Block.new(borders: [:all], padding: 1, title: "rat"))
    rows = screen_text(framed, width: framed.width, height: framed.height).lines

    expect([framed.width, framed.height]).to eq([36, 20])
    expect(rows.first).to eq("┌rat#{"─" * 31}┐\n")
    expect(rows.last).to eq("└#{"─" * 34}┘\n")
    expect(painted_box(framed, 36, 20)).to eq([[2, 33], [2, 17]])
  end

  it "fits blocks with borders given as a symbol, and the rows ratatui keeps for titles without a border" do
    block = RatatuiRuby::Widgets::Block
    {
      block.new(borders: :all) => [34, 18],
      block.new(borders: [], title: "rat") => [32, 17],
      block.new(borders: [:top], titles: ["a", {content: "b", position: :bottom}]) => [32, 18]
    }.each do |shape, size|
      framed = described_class.new(block: shape)

      expect([framed.width, framed.height]).to eq(size)
      expect(painted_box(framed, *size).map { |low, high| high - low + 1 }).to eq([32, 16]) # the whole rat shows
    end
  end

  it "clips to small areas without raising" do
    framed = described_class.new(block: RatatuiRuby::Widgets::Block.new(borders: [:all]))

    expect(screen_text(mascot, width: 0, height: 0)).to eq("")
    expect(screen_text(mascot, width: 1, height: 1)).to eq(" \n")
    expect(screen_text(framed, width: 1, height: 1)).to eq("┌\n")
    expect(screen_text(framed, width: 2, height: 2)).to eq("┌┐\n└┘\n")
  end

  it "is display only, no Tab stop" do
    expect(mascot.handle_key(key_event("enter"))).to be_nil
    expect(mascot.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0))).to be_nil
    expect(mascot).not_to be_focusable
  end
end
