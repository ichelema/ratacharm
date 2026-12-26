# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/status_bar"

RSpec.describe Ratacharm::Components::StatusBar do
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }

  def row(component, width) = screen_text(component, width: width, height: 1).chomp

  def cells(component, width:, height: 1)
    headless(width, height) do
      Ratacharm::Renderer.new.render(component)
      Array.new(height) { |y| Array.new(width) { |x| RatatuiRuby.get_cell_at(x, y) } }
    end
  end

  it "aligns the left, center and right segments on one row, centering like Charming" do
    bar = described_class.new(left: "NORMAL", center: "file.rb", right: "main")

    expect(row(bar, 30)).to eq("NORMAL#{" " * 5}file.rb#{" " * 8}main") # (30 - 7) / 2 = 11
  end

  it "lets the right segment win over the center, and the center over the left" do
    bar = described_class.new(left: "a" * 10, center: "bbbb", right: "cc")

    expect(row(bar, 10)).to eq("aaabbbbacc")
  end

  it "cuts a wide character under a stronger segment instead of hiding that segment's first cell" do
    expect(row(described_class.new(left: "ファイル.rb", right: "main"), 11)).to eq("ファイ main")
    expect(row(described_class.new(left: "日本語日", center: "x"), 8)).to eq("日 x語日")
  end

  describe "hints" do
    it "fill the center as key description pairs" do
      bar = described_class.new(left: "L", hints: [["q", "quit"], ["?", "help"]])

      expect(row(bar, 20)).to eq("L  q quit  ? help   ")
    end

    it "give way to an explicit center" do
      expect(row(described_class.new(center: "busy", hints: [["q", "quit"]]), 8)).to eq("  busy  ")
    end

    it "accept a controller's key bindings" do
      controller = Class.new(Charming::Controller) do
        key "q", :quit
        key "ctrl+p", :palette
      end

      expect(row(described_class.new(hints: controller.key_bindings), 24).strip).to eq("q quit  ctrl+p palette")
    end
  end

  it "re-reads callable segments and hints on every draw" do
    mode = "normal"
    bar = described_class.new(left: -> { mode.upcase }, hints: -> { [["i", mode]] }, right: -> { mode.size })
    expect(row(bar, 24)).to eq("NORMAL  i normal       6")

    mode = "insert"
    expect(row(bar, 24)).to eq("INSERT  i insert       6")
  end

  # Charming raised ArgumentError (invalid byte sequence in US-ASCII) measuring such segments.
  it "draws segments and hints read in a C locale or as bytes as UTF-8" do
    bar = described_class.new(
      left: String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII), # File.read in a C locale
      right: "\xC3\xA9t\xC3\xA9".b, # ENV, File.binread
      hints: [["\xC3\xA9".b, String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII)]]
    )

    expect(row(bar, 30)).to eq("café        é café         été")
  end

  # Charming's UTF-8 regexps raised Encoding::CompatibilityError on such segments.
  it "draws segments and hints in ISO-8859-1 or Windows-1252" do
    bar = described_class.new(
      left: "Caffè".encode("ISO-8859-1"),
      right: "“Tè” –".encode("Windows-1252"),
      hints: [["è".encode("ISO-8859-1"), "“è”".encode("Windows-1252")]]
    )

    expect(row(bar, 30)).to eq("Caffè       è “è”       “Tè” –")
  end

  it "shows no hints when a hints callable returns nil or false" do
    expect([nil, false].map { |hints| row(described_class.new(left: "L", hints: -> { hints }), 4) }).to all(eq("L   "))
  end

  it "turns ANSI styling into cell styles instead of printing escape codes" do
    bar = described_class.new(left: "\e[1;31mERR\e[0m ok")

    expect(row(bar, 8)).to eq("ERR ok  ")
    first = cells(bar, width: 8).first.first
    expect([first.fg, first.modifiers]).to match([:red, contain_exactly(:bold, :reversed)])
  end

  # Charming measures "\t" as one column, then Ansi.text expands it and pushes the rest of the row out.
  it "expands tabs in the segments before Charming lays out the row" do
    expect(row(described_class.new(left: "a\tb", right: "R"), 30)).to eq("a       b#{" " * 20}R")
    expect(row(described_class.new(center: "a\tb"), 30)).to eq("#{" " * 10}a       b#{" " * 11}")
    expect(row(described_class.new(right: "a\tb"), 30)).to eq("#{" " * 21}a       b")
    expect(row(described_class.new(left: "12345678\t\tb", right: "R"), 30)).to eq("12345678#{" " * 16}b#{" " * 4}R")
    expect(row(described_class.new(right: "R\t"), 30)).to eq("#{" " * 22}R#{" " * 7}") # the last tab keeps its spaces
  end

  it "expands tabs in hints from the key's and the description's own column" do
    bar = described_class.new(left: "L", hints: [["a\tb", "d\te"]])

    expect(row(bar, 30)).to eq("L    a       b d       e#{" " * 6}")
  end

  it "counts no columns for SGR escapes before a tab, keeping the color on the text before it" do
    bar = described_class.new(left: "\e[31ma\e[0m\tb", right: "R")

    expect(row(bar, 30)).to eq("a       b#{" " * 20}R")
    drawn = cells(bar, width: 30).first
    expect(drawn[0].fg).to eq(:red)
    expect([drawn[8].char, drawn[8].fg]).to eq(["b", nil])
  end

  # Charming counts "\e[38:5:196m" as 11 columns of text.
  it "draws an SGR with colon sub-parameters in its style, the right segment in place" do
    bar = described_class.new(left: "\e[1;38:5:196ma\e[4:3mb", center: "\e[48:2::10:20:30mc\e[0m", right: "\e[38:2:0:0:255mR")
    drawn = cells(bar, width: 9).first

    expect(row(bar, 9)).to eq("ab  c   R")
    expect([drawn[0].fg, drawn[0].modifiers]).to match([:indexed_196, contain_exactly(:bold, :reversed)])
    expect(drawn[1].modifiers).to contain_exactly(:bold, :underlined, :reversed)
    expect([drawn[4].bg, drawn[8].fg]).to eq(["#0a141e", "#0000ff"])
  end

  # An SGR left without codes read as "\e[m", a reset.
  it "drops an SGR of unknown colon groups, and keeps a reset without parameters" do
    drawn = cells(described_class.new(left: "\e[31ma\e[38:1mb\e[mc", right: "R"), width: 6).first

    expect(drawn.map(&:char).join).to eq("abc  R")
    expect(drawn.first(3).map(&:fg)).to eq([:red, :red, nil])
  end

  it "counts no columns for an OSC 8 link before a tab" do
    bar = described_class.new(left: "\e]8;;http://x\e\\ab\e]8;;\e\\\tc", right: "R")

    expect(row(bar, 30)).to eq("ab      c#{" " * 20}R")
  end

  # Charming drops a line break and ratatui a NUL: neither takes a column.
  it "counts no columns for control characters before a tab" do
    expect(row(described_class.new(left: "a\nb\tc", right: "R"), 30)).to eq("ab      c#{" " * 20}R")
    expect(row(described_class.new(left: "a\0\tb", right: "R"), 30)).to eq("a       b#{" " * 20}R")
  end

  # The spaces of the tab ended an escape cut off before it, which took the text after them;
  # Charming counts the "(B" of a tput sgr0, and drops the "\n" that ends an escape.
  it "keeps the text after an escape that is no color, and the right segment in place" do
    {
      "a\e\tb" => "a       b",
      "a\e[31\tb" => "a[31    b",
      "a\e(\tb" => "a(      b",
      "a\e(B\tb" => "a       b",
      "a\e(Bb" => "ab",
      "a\e\nb" => "ab"
    }.each do |left, drawn|
      expect(row(described_class.new(left: left, right: "R"), 30)).to eq("#{drawn.ljust(29)}R")
    end
    expect(row(described_class.new(center: "\e(Bab", right: "\e(BR"), 30)).to eq("#{" " * 14}ab#{" " * 13}R")
    expect(row(described_class.new(hints: [["q\e(B", "quit\e(B"]], right: "R"), 30)).to eq("#{" " * 12}q quit#{" " * 11}R")
  end

  it "fills its row, gaps included, with the bar style: reversed without a theme, :footer with one" do
    bar = described_class.new(left: "a", right: "b")
    expect(cells(bar, width: 6).first.map(&:modifiers)).to all(eq([:reversed]))

    footer = Ratacharm::Theme.style(nord, :footer)
    bar.app_theme = nord
    expect(cells(bar, width: 6).first.map { |cell| [cell.fg, cell.bg] }).to all(eq([footer.fg, footer.bg]))
  end

  it "draws on the first row only" do
    expect(cells(described_class.new(left: "a"), width: 4, height: 2).last.map(&:modifiers)).to all(eq([]))
  end

  it "handles no keys and no mouse" do
    bar = described_class.new(left: "a")

    expect(bar.handle_key(key_event("q"))).to be_nil
    expect(bar.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0))).to be_nil
  end

  it "never raises on tiny areas" do
    bar = described_class.new(left: "NORMAL", center: "file.rb", right: "main")

    [[0, 0], [1, 1]].each do |width, height|
      expect {
        draw_text(width: 2, height: 2) { |frame, _| bar.draw(frame, RatatuiRuby::Layout::Rect.new(width: width, height: height)) }
      }.not_to raise_error
    end
  end
end
