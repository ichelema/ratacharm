# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/activity_indicator"

RSpec.describe Ratacharm::Components::ActivityIndicator do
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }

  def row(component, width) = screen_text(component, width: width, height: 1).chomp

  # Drawn as a view draws it, into a pane: no background painted for it.
  def cell_at(component, x, width:)
    headless(width, 1) do
      Ratacharm::Renderer.new.render(->(frame) { component.draw(frame, frame.area) })
      RatatuiRuby.get_cell_at(x, 0)
    end
  end

  it "spans the pane with Charming's hashed glyphs, width: narrowing it" do
    charming = Charming::Components::ActivityIndicator.new(width: 12, seed: 1)
    expect(row(described_class.new(seed: 1), 12)).to eq(Ratacharm::Ansi.strip(charming.render))

    expect(row(described_class.new(width: 4, chars: %w[#]), 10)).to eq("####      ")
  end

  it "caps width: at the pane, so the gradient still ends on its last color" do
    wide = described_class.new(width: 20, chars: %w[#])

    expect(row(wide, 10)).to eq("#" * 10)
    expect(cell_at(wide, 9, width: 10).fg).to eq("#6fd0e3")
    expect(row(described_class.new(width: "20", chars: %w[#]), 4)).to eq("####") # to_i, like Charming
  end

  it "colors the glyphs along the gradient, Charming's red to cyan by default" do
    expect([cell_at(described_class.new, 0, width: 8).fg, cell_at(described_class.new, 7, width: 8).fg]).to eq(["#ff0000", "#6fd0e3"])

    custom = described_class.new(gradient: %w[#000000 #ffffff])
    expect([cell_at(custom, 0, width: 8).fg, cell_at(custom, 7, width: 8).fg]).to eq(["#000000", "#ffffff"])
  end

  it "shrinks the bar so a label and the widest ellipsis fit in the pane" do
    expect(row(described_class.new(label: "Working", chars: %w[#]), 20)).to eq("######### Working.  ")
    expect(row(described_class.new(width: 4, label: "Working", chars: %w[#]), 20)).to eq("#### Working.       ")
    expect(row(described_class.new(width: 4, label: "Working", chars: %w[#]), 14)).to eq("### Working.  ")
    expect(row(described_class.new(label: "Working", max_width: 12, chars: %w[#]), 30)).to eq("# Working.".ljust(30))
  end

  # Charming counted every glyph as one column: a bar of wide ones took twice
  # its width and pushed the label out of the pane.
  it "counts a wide glyph's columns, a space where one does not fit" do
    expect(row(described_class.new(label: "Working", chars: %w[漢]), 20)).to eq("漢漢漢漢  Working.  ")
    expect(row(described_class.new(width: 4, chars: %w[漢]), 8)).to eq("漢漢    ")
    expect(row(described_class.new(width: 1, label: "Working", chars: %w[漢]), 12)).to eq("  Working.  ")
  end

  # Charming::UI::Width gives a skin-toned emoji four columns, ratatui draws two.
  it "counts the columns ratatui draws" do
    expect(row(described_class.new(width: 4, chars: %w[👍🏽]), 6)).to eq("👍🏽👍🏽  ")
  end

  it "stops at the first glyph that does not fit, even when a narrower one follows" do
    expect(row(described_class.new(width: 5, chars: %w[a b]), 5)).to eq("babab")
    expect(row(described_class.new(width: 5, chars: %w[漢 a]), 7)).to eq("a漢a   ")
  end

  # ratatui draws graphemes: a skin tone or a variation selector joins the glyph
  # before it, and "لا" is two cells though its string measures one.
  it "keeps its width in every frame when glyphs join, or take no column" do
    lines = "👩\u200D\n💻\n漢\n字\n".lines # File.readlines keeps the newlines, Charming's style drops them
    ["⚔️👍🏽".chars, %w[👍 🏽], ["", "漢"], %w[ل ا 漢], [""], lines].each do |chars|
      labels = Array.new(10) { |index| cell_at(described_class.new(width: 6, chars: chars, index: index, label: "Q"), 7, width: 12).symbol }

      expect(labels).to all(eq("Q")), "#{chars.inspect}: #{labels.inspect}"
    end
  end

  it "keeps what joins the glyph in the last column: a skin tone, styled or not, or a selector that narrows it" do
    [%w[👍 🏽 漢 字], ["\e[1m👍\e[0m", "\e[1m🏽\e[0m", "漢", "字"]].each do |chars|
      toned = described_class.new(width: 4, chars: chars)
      expect([cell_at(toned, 0, width: 6).symbol, cell_at(toned, 2, width: 6).symbol]).to eq(%w[字 👍🏽])
    end

    as_text = described_class.new(width: 2, seed: 1, chars: ["☕", "\u{FE0E}"], label: "Q")
    expect([cell_at(as_text, 0, width: 8).symbol, cell_at(as_text, 3, width: 8).symbol]).to eq(["☕\u{FE0E}", "Q"])
  end

  it "counts no column for the style of a glyph" do
    expect(row(described_class.new(width: 4, chars: ["\e[1m漢\e[0m"]), 6)).to eq("漢漢  ")
  end

  it "keeps Charming's glyph sequence and the gradient's columns when it shortens a wide bar" do
    narrow_glyphs = row(described_class.new(chars: %w[a b]), 5)
    expect(narrow_glyphs).to include("a").and include("b")
    expect(row(described_class.new(chars: %w[漢 字]), 10)).to eq(narrow_glyphs.tr("ab", "漢字"))

    wide = described_class.new(chars: %w[漢], gradient: %w[#000000 #ffffff])
    narrow = described_class.new(chars: %w[#], gradient: %w[#000000 #ffffff])
    expect(cell_at(wide, 6, width: 8).fg).to eq(cell_at(narrow, 6, width: 8).fg)
  end

  it "swaps in the fallback label when the label cannot fit the pane" do
    indicator = described_class.new(label: "Loading Very Long Feed Name", fallback_label: "Working", chars: %w[#])

    expect(row(indicator, 20)).to eq("######### Working.  ")
    expect(row(indicator, 40)).to eq("######### Loading Very Long Feed Name.  ")
  end

  it "paints the label with label_style, Charming's gray without one" do
    expect(cell_at(described_class.new(width: 1, label: "go"), 2, width: 8).fg).to eq("#cccccc")

    styled = described_class.new(width: 1, label: "go", label_style: Charming::UI::Style.new.foreground("#888888"))
    expect(cell_at(styled, 2, width: 8).fg).to eq("#888888")
  end

  it "with a theme paints the pane as :text and the label as :muted, label_style still winning" do
    themed = described_class.new(width: 1, label: "go", theme: nord)
    expect(cell_at(themed, 2, width: 8).fg).to eq(Ratacharm::Theme.style(nord, :muted).fg)
    expect(cell_at(themed, 7, width: 8).bg).to eq(Ratacharm::Theme.style(nord, :text).bg)

    styled = described_class.new(width: 1, label: "go", label_style: Charming::UI::Style.new.foreground("#888888"), theme: nord)
    expect(cell_at(styled, 2, width: 8).fg).to eq("#888888")

    no_muted = Charming::UI::Theme.new({text: {foreground: "#ffffff"}})
    expect(cell_at(described_class.new(width: 1, label: "go", theme: no_muted), 2, width: 8).fg).to eq("#cccccc")
  end

  it "advances on tick, by a count, returning itself; glyphs loop every ten frames, the ellipsis every four ticks" do
    indicator = described_class.new(seed: "demo")
    first = row(indicator, 8)

    expect(indicator.tick).to equal(indicator)
    expect(indicator.index).to eq(1)
    expect(row(indicator, 8)).not_to eq(first)
    expect(indicator.tick(9).index).to eq(10)
    expect(row(indicator, 8)).to eq(first)

    expect(row(described_class.new(label: "Working", chars: %w[#]).tick(8), 20)).to eq("######### Working...")
  end

  it "reads its options back" do
    style = Charming::UI::Style.new.bold
    indicator = described_class.new(width: 6, label: "a", index: 3, seed: 7, chars: %w[x y], gradient: %w[#000000 #ffffff],
      label_style: style, max_width: 30, fallback_label: "b", theme: nord)

    expect([indicator.width, indicator.label, indicator.index, indicator.seed, indicator.chars, indicator.gradient])
      .to eq([6, "a", 3, 7, %w[x y], %w[#000000 #ffffff]])
    expect([indicator.label_style, indicator.max_width, indicator.fallback_label, indicator.theme]).to eq([style, 30, "b", nord])
    expect(described_class.new.width).to be_nil
  end

  it "rejects empty chars and unknown keywords, like Charming" do
    expect { described_class.new(chars: []) }.to raise_error(ArgumentError, "chars cannot be empty")
    expect { described_class.new(colour: :red) }.to raise_error(ArgumentError, /colour/)
  end

  it "is display only" do
    indicator = described_class.new

    expect(indicator.handle_key(key_event("enter"))).to be_nil
    expect(indicator.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0))).to be_nil
  end

  # Charming raised ArgumentError (invalid byte sequence in US-ASCII) measuring the label.
  it "draws the label and the fallback label read in a C locale or as bytes as UTF-8, the label staying the app's" do
    read = String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII) # File.read in a C locale
    bytes = "\xC3\xA9t\xC3\xA9".b # ENV, File.binread

    [read, bytes].each do |text|
      shown = text.b.force_encoding(Encoding::UTF_8)
      indicator = described_class.new(label: text, chars: %w[#], width: 4)
      fallback = described_class.new(label: "Loading Very Long Feed Name", fallback_label: text, chars: %w[#], width: 4)

      expect(row(indicator, 20)).to eq("#### #{shown}.".ljust(20))
      expect(row(fallback, 14)).to eq("#### #{shown}.".ljust(14))
      expect(indicator.label).to equal(text)
      expect(fallback.fallback_label).to equal(text)
    end
  end

  it "draws on tiny areas without raising" do
    indicator = described_class.new(label: "Working", fallback_label: "W", chars: %w[#])

    expect(screen_text(indicator, width: 0, height: 0)).to eq("")
    expect(screen_text(indicator, width: 1, height: 1)).to eq("#\n")
    expect {
      draw_text(width: 2, height: 2) { |frame, _| indicator.draw(frame, RatatuiRuby::Layout::Rect.new(width: 0, height: 0)) }
    }.not_to raise_error
  end
end
