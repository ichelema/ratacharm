# frozen_string_literal: true

require "spec_helper"

RSpec.describe Ratacharm::Ansi do
  # [[content, [fg, bg, modifiers] | nil], …] per line.
  def spans(string)
    described_class.text(string).map do |line|
      line.spans.map { |span| [span.content, span.style && [span.style.fg, span.style.bg, span.style.modifiers]] }
    end
  end

  it "turns plain text into unstyled lines" do
    expect(spans("one\ntwo")).to eq([[["one", nil]], [["two", nil]]])
    expect(spans("")).to eq([[]])
  end

  it "maps SGR attributes and basic/bright colors onto ratatui styles" do
    expect(spans("\e[1;31mred\e[0m plain")).to eq([[["red", [:red, nil, [:bold]]], [" plain", nil]]])
    expect(spans("\e[97;104mx")).to eq([[["x", [:white, :light_blue, []]]]])
    expect(spans("\e[37mx")).to eq([[["x", [:gray, nil, []]]]])
    expect(spans("\e[37;90mx")).to eq([[["x", [:dark_gray, nil, []]]]])
    expect(spans("\e[2;3;4;7;9mx")).to eq([[["x", [nil, nil, %i[dim italic underlined reversed crossed_out]]]]])
  end

  it "maps 256-color and truecolor sequences" do
    expect(spans("\e[38;5;202ma\e[48;2;1;2;3mb"))
      .to eq([[["a", ["202", nil, []]], ["b", ["202", "#010203", []]]]])
  end

  it "resets attributes and colors selectively" do
    expect(spans("\e[1;2mb\e[22mn")).to eq([[["b", [nil, nil, %i[bold dim]]], ["n", nil]]])
    expect(spans("\e[31;42mx\e[39my\e[49mz")).to eq([[["x", [:red, :green, []]], ["y", [nil, :green, []]], ["z", nil]]])
  end

  # tput sgr0 ends with the empty form.
  it "reads an SGR without parameters as a full reset" do
    expect(spans("\e[31mr\e[mp")).to eq([[["r", [:red, nil, []]], ["p", nil]]])
    expect(spans("\e[1;31;42mr\e[mp")).to eq([[["r", [:red, :green, [:bold]]], ["p", nil]]])
  end

  it "carries SGR state across lines, like a terminal" do
    expect(spans("\e[32mgreen\nstill\e[0m")).to eq([[["green", [:green, nil, []]]], [["still", [:green, nil, []]]]])
  end

  # ratatui drops "\t" from cell content.
  it "expands tabs to the next 8-column stop by display width, across styled runs" do
    expect(spans("a\tb\n\t\tc")).to eq([[["a       b", nil]], [["                c", nil]]])
    expect(spans("\e[1mab\e[0m\tc")).to eq([[["ab", [nil, nil, [:bold]]], ["      c", nil]]])
    expect(spans("日本\tx")).to eq([[["日本    x", nil]]])
  end

  # ratatui draws nothing for BINARY text, and split raised on stray bytes.
  it "reads binary text as UTF-8 and stray bytes as U+FFFD" do
    expect(spans("caf\xC3\xA9\n\e[1mok".b)).to eq([[["café", nil]], [["ok", [nil, nil, [:bold]]]]]) # File.binread, HTTP bodies
    expect(spans(String.new("caf\xC3\xA9 \xE9", encoding: Encoding::US_ASCII))).to eq([[["café \u{FFFD}", nil]]]) # File.read in a C locale
    expect(spans("Caf\xE9 au lait")).to eq([[["Caf\u{FFFD} au lait", nil]]]) # a Latin-1 file read as UTF-8
  end

  # split raised Encoding::CompatibilityError on UTF-16 text.
  it "transcodes UTF-16 text to UTF-8, broken code units as U+FFFD" do
    expect(spans("café\n\e[1mok".encode("UTF-16LE"))).to eq([[["café", nil]], [["ok", [nil, nil, [:bold]]]]])
    expect(spans("été".encode("UTF-16"))).to eq([[["été", nil]]]) # with a byte order mark
    expect(spans(String.new("\x00\xD8a\x00", encoding: Encoding::UTF_16LE))).to eq([[["\u{FFFD}a", nil]]]) # a lone surrogate
  end

  it "drops non-SGR escapes and carriage returns" do
    expect(spans("\e]0;title\aok\e[2K!\r")).to eq([[["ok!", nil]]])
    expect(spans("\e]8;;http://x\e\\link\e]8;;\e\\")).to eq([[["link", nil]]])
  end

  it "ignores malformed extended colors instead of raising" do
    expect(spans("\e[38;9mx")).to eq([[["x", nil]]])
  end

  it "strips every escape for plain text" do
    expect(described_class.strip("\e[1;31mred\e[0m\e]0;t\a!")).to eq("red!")
  end

  it "reads a Charming UI::Style back as the ratatui style it paints" do
    style = described_class.style(Charming::UI.style.foreground(:red).bold)

    expect([style.fg, style.modifiers]).to eq([:red, [:bold]])
    expect(described_class.style(Charming::UI.style)).to be_nil
  end

  it "finds the content style of bordered, padded styles" do
    style = described_class.style(Charming::UI.style.foreground("#112233").border(:rounded).padding(1))

    expect(style.fg).to eq("#112233")
  end
end
