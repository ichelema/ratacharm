# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/line_gauge"

RSpec.describe Ratacharm::Components::LineGauge do
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }

  def cell_at(component, x, y, width: 10, height: 1)
    headless(width, height) do
      Ratacharm::Renderer.new.render(component)
      RatatuiRuby.get_cell_at(x, y)
    end
  end

  it "draws the label, a space, then the line split by the ratio" do
    # line: 12 - "ab ".length = 9 cells, floor(9 * 0.5) = 4 filled
    expect(screen_text(described_class.new(value: 0.5, label: "ab"), width: 12, height: 1)).to eq("ab ████░░░░░\n")
  end

  it "defaults to ratatui's padded percentage label and calls a callable one on every draw" do
    expect(screen_text(described_class.new(value: 0.42), width: 10, height: 1)).to eq(" 42% ██░░░\n")

    done = 1
    gauge = described_class.new(total: 4, label: -> { "#{done}/4" })
    gauge.value = done
    expect(screen_text(gauge, width: 10, height: 1)).to eq("1/4 █░░░░░\n")
  end

  it "labels ties with #percent, where ratatui's own label rounds to even" do
    gauge = described_class.new(value: 1, total: 8)

    expect(gauge.percent).to eq(13)
    expect(screen_text(gauge, width: 10, height: 1)).to eq(" 13% ░░░░░\n")
  end

  it "takes custom symbols, also changed later" do
    gauge = described_class.new(value: 1, total: 2, label: "", filled_symbol: "=", unfilled_symbol: "-")
    expect([gauge.filled_symbol, gauge.unfilled_symbol]).to eq(["=", "-"])
    expect(screen_text(gauge, width: 9, height: 1)).to eq(" ====----\n")

    gauge.filled_symbol = "#"
    gauge.unfilled_symbol = "."
    expect(screen_text(gauge, width: 9, height: 1)).to eq(" ####....\n")
  end

  it "keeps Gauge's progress API" do
    gauge = described_class.new
    gauge.progress(Charming::Events::TaskProgressEvent.new(name: :copy, current: 3, total: 4))

    expect(screen_text(gauge.advance, width: 10, height: 1)).to eq("100% █████\n")
  end

  it "draws on the top row only, and on tiny areas without raising" do
    gauge = described_class.new(value: 0.5)

    expect(screen_text(gauge, width: 10, height: 2)).to eq(" 50% ██░░░\n          \n")
    expect(screen_text(gauge, width: 0, height: 0)).to eq("")
    expect(screen_text(gauge, width: 1, height: 1)).to eq(" \n")
  end

  # Gauge picks the style of the label: its spec has the other cases.
  describe "ANSI labels" do
    # ratatui read the SGR codes as text: "[38;2;255;0;0mtea[0m ░░░░░░".
    it "draws a Charming-styled label in its color, without escape codes" do
      gauge = described_class.new(value: 0, label: Charming::UI::Style.new(foreground: "#ff0000").render("tea"))

      expect(screen_text(gauge, width: 10, height: 1)).to eq("tea ░░░░░░\n")
      expect([cell_at(gauge, 0, 0).fg, cell_at(gauge, 2, 0).fg]).to eq(["#ff0000", "#ff0000"])
      expect([cell_at(gauge, 3, 0).fg, cell_at(gauge, 4, 0).fg]).to eq([nil, :dark_gray])
    end

    # A Gauge leaves this color to its bar, which is under the label.
    it "keeps a label in the color of the line, which is beside it" do
      gauge = described_class.new(value: 1.0, label: "\e[36mtea")

      expect((0..2).map { |x| cell_at(gauge, x, 0) }.map { |cell| [cell.fg, cell.bg] }).to eq([[:cyan, nil]] * 3)
    end

    it "draws the text without style when the label has more than one visible style" do
      ["\e[32mok\e[0m \e[31mko\e[0m", "ok \e[31mko\e[0m", "\e[31mok\e[0m ko"].each do |label|
        gauge = described_class.new(value: 0, label: label)

        expect(screen_text(gauge, width: 10, height: 1)).to eq("ok ko ░░░░\n"), label.inspect
        expect((0..4).map { |x| cell_at(gauge, x, 0).fg }).to all(be_nil), label.inspect
      end
    end

    it "draws an empty label for one that is empty or only escapes, not the percentage" do
      ["", "\e[31m\e[0m"].each do |label|
        gauge = described_class.new(value: 0, label: label)

        expect(screen_text(gauge, width: 10, height: 1)).to eq(" ░░░░░░░░░\n"), label.inspect
      end
    end
  end

  describe "styling" do
    # " 50% " then 5 line cells: 5..6 filled, 7..9 unfilled
    let(:gauge) { described_class.new(value: 0.5) }

    it "paints the filled part with :info and the rest with :muted" do
      expect([cell_at(gauge, 5, 0).fg, cell_at(gauge, 9, 0).fg]).to eq(%i[cyan dark_gray])

      themed = described_class.new(value: 0.5, theme: nord)
      expect([cell_at(themed, 5, 0).fg, cell_at(themed, 9, 0).fg])
        .to eq([Ratacharm::Theme.style(nord, :info).fg, Ratacharm::Theme.style(nord, :muted).fg])
    end

    it "paints the filled part with the focus style while focused" do
      gauge.focused = true

      expect(cell_at(gauge, 5, 0)).to have_attributes(fg: :yellow, modifiers: include(:bold))
      expect(cell_at(gauge, 9, 0).fg).to eq(:dark_gray)
    end
  end
end
