# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/progressbar"

RSpec.describe Ratacharm::Components::Progressbar do
  let(:gradient) { ["#ff0000", "#0000ff"] }

  # Foreground colors of row 0 after drawing on *area* (default: the whole screen).
  def foregrounds(component, xs, width:, area: nil)
    headless(width, 1) do
      RatatuiRuby.draw { |frame| component.draw(Ratacharm::ClippedFrame.new(frame), area || frame.area) }
      xs.map { |x| RatatuiRuby.get_cell_at(x, 0).fg }
    end
  end

  it "takes Charming's keywords and defaults" do
    bar = described_class.new(total: 10)

    expect([bar.total, bar.current, bar.complete, bar.incomplete, bar.bar_format, bar.label])
      .to eq([10, 0, "=", " ", :classic, nil])
    expect(described_class.new(total: -3).total).to eq(0)
    expect(described_class.new(total: "7", complete: :x, bar_format: "fancy"))
      .to have_attributes(total: 7, complete: "x", bar_format: :fancy)
  end

  it "counts like Charming's Progressbar: tick, update, complete!, percent, each returning self" do
    ours = described_class.new(total: 5)
    theirs = Charming::Components::Progressbar.new(total: 5)

    [[:tick], [:tick, 3], [:update, 9], [:update, -2], [:update, 2.7], [:complete!]].each do |call|
      expect(ours.public_send(*call)).to equal(ours)
      theirs.public_send(*call)
      expect([ours.current, ours.percent]).to eq([theirs.current, theirs.percent])
    end
    expect(described_class.new(total: 3).update(2).percent).to eq(67)
  end

  it "rounds percent exactly like Charming at every count, and labels the line with it" do
    counts = (1..100).flat_map { |total| (0..total).map { |done| [done, total] } }
    mismatches = counts.reject do |done, total|
      described_class.new(total: total).update(done).percent ==
        Charming::Components::Progressbar.new(total: total).update(done).percent
    end

    expect(mismatches).to be_empty
    expect(screen_text(described_class.new(total: 40).update(23), width: 9, height: 1)).to eq(" 58% ==  \n")
  end

  it "has Charming's accessors, current= clamped to 0..total" do
    bar = described_class.new(total: 4)
    bar.current = 9
    bar.complete = "#"
    bar.incomplete = "."
    bar.bar_format = :fancy
    bar.label = "x"

    expect(bar).to have_attributes(current: 4, complete: "#", incomplete: ".", bar_format: :fancy, label: "x")
    expect(screen_text(bar.update(2), width: 6, height: 1)).to eq("x ##..\n")
  end

  it "draws Charming's glyphs, the label left of the line" do
    expect(screen_text(described_class.new(total: 4, label: "copy").update(2), width: 13, height: 1)).to eq("copy ====    \n")
    expect(screen_text(described_class.new(total: 4).update(2), width: 13, height: 1)).to eq(" 50% ====    \n")
  end

  # ratatui raised EncodingError on such a label; Charming's Progressbar shows it.
  it "draws a label read in a C locale or as bytes as UTF-8" do
    read = described_class.new(total: 4, label: String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII)).update(2) # File.read in a C locale

    expect(screen_text(read, width: 13, height: 1)).to eq("café ====    \n")
    expect(screen_text(described_class.new(total: 4, label: -> { "\xC3\xA9t\xC3\xA9".b }).update(2), width: 12, height: 1)).to eq("été ====    \n") # a task's message
  end

  describe "ANSI labels" do
    # ratatui read the SGR codes as text: "[38;2;255;0;0mtea[0m ===   ".
    it "draws a Charming-styled label in its color, without escape codes" do
      bar = described_class.new(total: 4, label: Charming::UI::Style.new(foreground: "#ff0000").render("tea")).update(2)

      expect(screen_text(bar, width: 10, height: 1)).to eq("tea ===   \n")
      expect(foregrounds(bar, 0..3, width: 10)).to eq(["#ff0000"] * 3 + [nil])
    end
  end

  it "keeps Gauge's progress API" do
    bar = described_class.new(total: 10)
    bar.progress(Charming::Events::TaskProgressEvent.new(name: :copy, current: 3, total: 4))

    expect([bar.current, bar.total, bar.percent]).to eq([3, 4, 75])
  end

  describe "gradient" do
    it "colors each filled cell along the full line, so cells keep their color as the bar fills" do
      bar = described_class.new(total: 4, label: "", gradient: gradient).update(2)
      sweep = Charming::UI::Gradient.steps(*gradient, 8) # 9 columns minus the space after the empty label

      expect(foregrounds(bar, 1..8, width: 9)).to eq(sweep.first(4) + [:dark_gray] * 4)
      expect(screen_text(bar, width: 9, height: 1)).to eq(" ====    \n")

      bar.complete!
      expect(foregrounds(bar, 1..8, width: 9)).to eq(sweep)
    end

    it "paints no more cells than the gauge fills when the count falls between two cells" do
      bar = described_class.new(total: 3, label: "", gradient: gradient).update(1) # 2.67 of 8 cells

      expect(screen_text(bar, width: 9, height: 1)).to eq(" ==      \n")
      expect(foregrounds(bar, 1..8, width: 9)).to eq(Charming::UI::Gradient.steps(*gradient, 8).first(2) + [:dark_gray] * 6)
    end

    it "starts after the label, ratatui's default percentage included" do
      sweep = Charming::UI::Gradient.steps(*gradient, 8)

      labelled = described_class.new(total: 2, label: "ab", gradient: gradient).update(1)
      expect(foregrounds(labelled, 3..6, width: 11)).to eq(sweep.first(4))

      unlabelled = described_class.new(total: 2, gradient: gradient).update(1)
      expect(foregrounds(unlabelled, 5..8, width: 13)).to eq(sweep.first(4))
    end

    it "measures the label as ratatui draws it: control characters skipped, numbers and spans as text" do
      sweep = Charming::UI::Gradient.steps(*gradient, 7) # 10 columns minus a 2-column label and the space

      ["a\nb", 42, RatatuiRuby::Text::Span.new(content: "ab")].each do |label|
        bar = described_class.new(total: 1, label: label, gradient: gradient).complete!
        expect(foregrounds(bar, 2..9, width: 10)).to eq([nil] + sweep), "label #{label.inspect}"
      end
    end

    it "expands a tab in the label, the gradient starting after the expanded text" do
      bar = described_class.new(total: 1, label: "a\tb", gradient: gradient).complete!

      expect(screen_text(bar, width: 20, height: 1)).to eq("a       b ==========\n")
      expect(foregrounds(bar, 10..19, width: 20)).to eq(Charming::UI::Gradient.steps(*gradient, 10))
      expect(foregrounds(bar, 9..9, width: 20)).to eq([nil])
    end

    it "starts after an ANSI-styled label's visible text" do
      label = Charming::UI::Style.new(foreground: "#00ff00").render("tea")
      bar = described_class.new(total: 1, label: label, gradient: gradient).complete!

      expect(screen_text(bar, width: 10, height: 1)).to eq("tea ======\n")
      expect(foregrounds(bar, 0..9, width: 10)).to eq(["#00ff00"] * 3 + [nil] + Charming::UI::Gradient.steps(*gradient, 6))
    end

    it "sweeps from the first to the last color whatever the gradient's length, like Charming" do
      three = described_class.new(total: 1, label: "", gradient: ["#ff0000", "#00ff00", "#0000ff"]).complete!
      expect(foregrounds(three, 1..8, width: 9)).to eq(Charming::UI::Gradient.steps("#ff0000", "#0000ff", 8))

      one = described_class.new(total: 1, label: "", gradient: ["#ff0000"]).complete!
      expect(foregrounds(one, 1..8, width: 9)).to eq(["#ff0000"] * 8)
    end

    it "follows the gauge onto the visible part of a pane wider than the screen" do
      bar = described_class.new(total: 2, label: "", gradient: gradient).update(1)
      wide = RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 20, height: 1)

      # ClippedFrame draws the gauge on the 9 visible columns: 8 of line, 4 filled
      expect(foregrounds(bar, 1..8, width: 9, area: wide))
        .to eq(Charming::UI::Gradient.steps(*gradient, 8).first(4) + [:dark_gray] * 4)
    end

    it "paints the gradient over the gauge in a pane away from the origin" do
      bar = described_class.new(total: 2, label: "", gradient: gradient).update(1)
      pane = RatatuiRuby::Layout::Rect.new(x: 5, y: 1, width: 10, height: 1)

      rows = headless(20, 3) do
        RatatuiRuby.draw { |frame| bar.draw(Ratacharm::ClippedFrame.new(frame), pane) }
        (0..1).map { |y| (0..14).map { |x| RatatuiRuby.get_cell_at(x, y).fg } }
      end

      # 9 columns of line after the empty label and its space, 4 filled; nothing on the row above
      expect(rows[1]).to eq([nil] * 6 + Charming::UI::Gradient.steps(*gradient, 9).first(4) + [:dark_gray] * 5)
      expect(rows[0].compact).to be_empty
    end

    # ratatui always wrote 24-bit colors, wrong on a terminal without them.
    context "with fewer colors than 24 bit" do
      let(:bar) { described_class.new(total: 4, label: "", gradient: gradient).update(2) }

      after { Charming::UI::ColorSupport.level = :truecolor }

      it "paints Charming's indexed colors at level :color256" do
        Charming::UI::ColorSupport.level = :color256
        sweep = Charming::UI::Gradient.steps(*gradient, 8).map { |hex| :"indexed_#{Charming::UI::ColorSupport.hex_to_256(hex)}" }

        expect(sweep.first).to eq(:indexed_196)
        expect(foregrounds(bar, 1..8, width: 9)).to eq(sweep.first(4) + [:dark_gray] * 4)
        expect(screen_text(bar, width: 9, height: 1)).to eq(" ====    \n")
      end

      it "paints Charming's basic colors at level :color16" do
        Charming::UI::ColorSupport.level = :color16
        bar.complete!
        names = {31 => :red, 35 => :magenta, 34 => :blue}
        sweep = Charming::UI::Gradient.steps(*gradient, 8).map { |hex| names.fetch(Charming::UI::ColorSupport.hex_to_16(hex)) }

        expect(sweep.values_at(0, -1)).to eq(%i[red blue])
        expect(foregrounds(bar, 1..8, width: 9)).to eq(sweep)
        expect(screen_text(bar, width: 9, height: 1)).to eq(" ========\n")
      end

      it "leaves the cells as the gauge draws them at level :none" do
        Charming::UI::ColorSupport.level = :none
        plain = described_class.new(total: 4, label: "").update(2)

        expect(foregrounds(bar, 0..8, width: 9)).to eq(foregrounds(plain, 0..8, width: 9))
        expect(screen_text(bar, width: 9, height: 1)).to eq(" ====    \n")
      end
    end

    it "paints nothing outside the pane, on tiny or label-only areas" do
      bar = described_class.new(total: 2, gradient: gradient).complete!

      expect(screen_text(bar, width: 0, height: 0)).to eq("")
      expect(screen_text(bar, width: 1, height: 1)).to eq("1\n")
      expect(screen_text(bar, width: 5, height: 1)).to eq("100% \n")
      empty_pane = RatatuiRuby::Layout::Rect.new(x: 0, y: 1, width: 6, height: 0)
      expect(draw_text(width: 6, height: 2) { |frame, _area| bar.draw(frame, empty_pane) }).to eq("      \n      \n")
    end
  end
end
