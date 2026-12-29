# frozen_string_literal: true

require "spec_helper"

RSpec.describe Ratacharm::Ansi do
  # [[content, [fg, bg, modifiers] | nil], …] per line.
  def spans(string)
    described_class.text(string).map do |line|
      line.spans.map { |span| [span.content, span.style && [span.style.fg, span.style.bg, span.style.modifiers]] }
    end
  end

  # [[content, [fg, bg, underline color, modifiers] | nil], …] of a one-line string.
  def underline_spans(string)
    described_class.text(string).first.spans.map do |span|
      [span.content, span.style && [span.style.fg, span.style.bg, span.style.underline_color, span.style.modifiers]]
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
    expect(spans("\e[38;2;300;0;0mx")).to eq([[["x", ["#ff0000", nil, []]]]]) # clamped to 255
  end

  it "resets attributes and colors selectively" do
    expect(spans("\e[1;2mb\e[22mn")).to eq([[["b", [nil, nil, %i[bold dim]]], ["n", nil]]])
    expect(spans("\e[31;42mx\e[39my\e[49mz")).to eq([[["x", [:red, :green, []]], ["y", [nil, :green, []]], ["z", nil]]])
  end

  # tput sgr0 emits the empty form.
  it "reads an SGR without parameters as a full reset" do
    expect(spans("\e[31mr\e[mp")).to eq([[["r", [:red, nil, []]], ["p", nil]]])
    expect(spans("\e[1;31;42mr\e[mp")).to eq([[["r", [:red, :green, [:bold]]], ["p", nil]]])
  end

  # ECMA-48: an empty parameter is 0. The last one was dropped.
  it "reads an empty parameter as 0, also the last one" do
    expect(spans("\e[1;31;42;mx")).to eq([[["x", nil]]])
    expect(spans("\e[1;;31mx")).to eq([[["x", [:red, nil, []]]]])
  end

  it "carries SGR state across lines, like a terminal" do
    expect(spans("\e[32mgreen\nstill\e[0m")).to eq([[["green", [:green, nil, []]]], [["still", [:green, nil, []]]]])
  end

  # ratatui drops what a span starts with when it has no width: "cafe" showed for "café" with an SGR after its "e".
  it "keeps a grapheme an SGR cuts whole, in the span it starts in and in its style" do
    red = [:red, nil, []]

    expect(spans("caf\e[31me\e[0ḿ au lait")).to eq([[["caf", nil], ["é", red], [" au lait", nil]]])
    expect(spans("\e[31mo\e[1m̂\e[4ṃ\e[0mx")).to eq([[["ộ", red], ["x", nil]]]) # cut twice: no span is left of the marks
    expect(spans("\e[31mｶ\e[0mﾞ!")).to eq([[["ｶﾞ", red], ["!", nil]]]) # a halfwidth dakuten is a letter (Lm), not a mark
    expect(spans("\e[31m؀\e[0m1 x")).to eq([[["؀1", red], [" x", nil]]]) # an ASCII digit after an Arabic number sign
    expect(spans("\e[31ḿx")).to eq([[["́x", red]]]) # no letter before it on the line
  end

  # A mark is not always part of the letter before it: U+102B has a cell of its own, and so has a third regional indicator.
  it "leaves a grapheme that starts after an SGR in its own style" do
    red, blue = [:red, nil, []], [:blue, nil, []]

    expect(spans("\e[31mက\e[34mါ\e[0m!")).to eq([[["က", red], ["ါ", blue], ["!", nil]]])
    expect(spans("\e[31m\u{1F1EE}\e[0m\u{1F1F9}\e[34m\u{1F1EB}")).to eq([[["\u{1F1EE}\u{1F1F9}", red], ["\u{1F1EB}", blue]]])
  end

  # The tab was measured on the cut pieces: U+2708 is one column wide, and two with its U+FE0F.
  it "puts the tab stop after a grapheme an SGR cuts at its whole width" do
    expect(spans("A\e[31m✈\e[0m️\tX")).to eq([[["A", nil], ["✈️", [:red, nil, []]], ["     X", nil]]])
    expect(spans("A\e[31m✈\e[0m️\e[1m\tX")).to eq([[["A", nil], ["✈️", [:red, nil, []]], ["     X", [nil, nil, [:bold]]]]])
  end

  # ratatui drops "\t" from cell content.
  it "expands tabs to the next 8-column stop by display width, across styled runs" do
    expect(spans("a\tb\n\t\tc")).to eq([[["a       b", nil]], [["                c", nil]]])
    expect(spans("\e[1mab\e[0m\tc")).to eq([[["ab", [nil, nil, [:bold]]], ["      c", nil]]])
    expect(spans("日本\tx")).to eq([[["日本    x", nil]]])
  end

  # ratatui draws no control character, but Text.width counts a column for each one.
  it "does not count control characters for a tab stop" do
    expect(spans("a\0\b\tb\e[1m\0\tc")).to eq([[["a\0\b       b", nil], ["\0       c", [nil, nil, [:bold]]]]])
  end

  describe ".expand_row" do
    let(:text) { RatatuiRuby::Text }
    let(:red) { RatatuiRuby::Style::Style.new(fg: :red) }
    let(:blue) { RatatuiRuby::Style::Style.new(fg: :blue) }

    it "expands the tabs of a String, read as UTF-8, and returns one without tabs as it is" do
      expect(described_class.expand_row("Go\thome")).to eq("Go      home")
      expect(described_class.expand_row("caf\xC3\xA9\tx".b)).to eq("caf\u00E9    x")
      expect(described_class.expand_row("a\tb".encode("UTF-16LE"))).to eq("a       b")
      expect(described_class.expand_row("plain")).to eq("plain")
    end

    # ratatui draws a title or a List row on one row: "\n" is dropped there, not a new row.
    it "goes on with the column after a line break" do
      expect(described_class.expand_row("ab\nc\td")).to eq("ab\nc     d")
    end

    it "expands a Span and keeps its style" do
      expect(described_class.expand_row(text::Span.new(content: "a\tb", style: red))).to eq(text::Span.new(content: "a       b", style: red))
    end

    it "goes on with the column from a span of a Line to the next, and keeps the styles and the alignment" do
      line = text::Line.new(spans: [text::Span.new(content: "abc", style: red), text::Span.new(content: "\tx\ty", style: blue)], alignment: :right, style: red)

      expect(described_class.expand_row(line)).to eq(
        text::Line.new(spans: [text::Span.new(content: "abc", style: red), text::Span.new(content: "     x       y", style: blue)], alignment: :right, style: red)
      )
    end

    # ratatui takes Strings among the spans and any content by its to_s.
    it "takes every Line and Span ratatui draws" do
      utf16 = text::Span.new(content: "a\tb".encode("UTF-16LE"))

      expect(described_class.expand_row(text::Line.new(spans: ["ab\t", text::Span.new(content: "c")]))).to eq(text::Line.new(spans: ["ab      ", text::Span.new(content: "c")]))
      expect(described_class.expand_row(utf16).content).to eq("a       b")
      [text::Line.new, text::Span.new(content: nil), text::Span.new(content: 42)].each do |styled|
        expect(described_class.expand_row(styled)).to eq(styled)
      end
    end

    # ratatui draws both as an empty Line, but a caller reads the spans.
    it "gives a Line without spans an empty list of them" do
      expect(described_class.expand_row(text::Line.new(spans: nil, alignment: :right))).to eq(text::Line.new(spans: [], alignment: :right))
    end

    it "leaves a Line without tabs and any other object as they are" do
      line = text::Line.new(spans: [text::Span.new(content: "caf\xC3\xA9".b)])

      expect(described_class.expand_row(line)).to equal(line) # a list builds no new Line for it on every frame
      expect(described_class.expand_row(nil)).to be_nil
      expect(described_class.expand_row(:title)).to eq(:title)
    end
  end

  # A label: ratatui drops the "\n" there, and a color left open ends with the label.
  describe ".row" do
    it "gives one Line for any object, in its colors, with the tabs expanded across a line break" do
      line = described_class.row("\e[31ma\nb\tc\e[0m d")

      expect(line.spans.map { |span| [span.content, span.style&.fg] }).to eq([["a\nb      c", :red], [" d", nil]])
      expect(described_class.row(:"\e[1mx").spans.map(&:content)).to eq(["x"])
      expect(described_class.row("caf\xC3\xA9".b).spans.map(&:content)).to eq(["caf\u00E9"])
      expect(described_class.row("").spans).to eq([])
    end
  end

  describe ".content" do
    it "joins the text of a Line's spans" do
      expect(described_class.content(described_class.row("\e[31mERR\e[0m ok"))).to eq("ERR ok")
      expect(described_class.content(described_class.row(""))).to eq("")
    end
  end

  describe ".plain" do
    span = RatatuiRuby::Text::Span.new(content: "red", style: {fg: :red})

    it "reads the text of a ratatui label, whatever wraps it" do
      line = RatatuiRuby::Text::Line.new(spans: [span, " or ", "caf\xC3\xA9".b])
      labels = [span, line, RatatuiRuby::Widgets::ListItem.new(content: line), RatatuiRuby::Widgets::Cell.new(content: span),
        RatatuiRuby::Widgets::Paragraph.new(text: "note"), RatatuiRuby::Text::Line.new(spans: nil)]

      expect(labels.map { |label| described_class.plain(label) }).to eq(["red", "red or caf\u00E9", "red or caf\u00E9", "red", "note", ""])
    end

    it "reads a Style, a Table cell drawn empty in its colors, as empty text" do
      style = RatatuiRuby::Style::Style.new(bg: :red)

      expect([style, RatatuiRuby::Widgets::Cell.new(content: style)].map { |label| described_class.plain(label) }).to eq(["", ""])
    end

    it "reads anything else as its to_s, in UTF-8" do
      expect([:sym, 42, nil, "caf\xC3\xA9".b].map { |label| described_class.plain(label) }).to eq(["sym", "42", "", "caf\u00E9"])
    end
  end

  describe ".expand_rows" do
    it "starts the tab stops again on every line, and keeps the empty ones" do
      expect(described_class.expand_rows("abc\nx\ty\n\n\tz\n")).to eq("abc\nx       y\n\n        z\n")
    end

    it "reads the text as UTF-8, and returns one without tabs as it is" do
      expect(described_class.expand_rows("caf\xC3\xA9\tx".b)).to eq("caf\u00E9    x")
      expect(described_class.expand_rows("one\ntwo\n")).to eq("one\ntwo\n")
      expect(described_class.expand_rows("")).to eq("")
    end
  end

  describe ".paragraph_text" do
    let(:span) { RatatuiRuby::Text::Span.new(content: "a\tb") }

    it "expands the tabs of a String line by line, and leaves a Line or a Span as it is" do
      expect(described_class.paragraph_text("abc\nx\ty")).to eq("abc\nx       y")
      expect(described_class.paragraph_text(:"a\tb")).to eq("a       b")
      expect(described_class.paragraph_text(span)).to equal(span)
    end

    # An element of an Array is one row: ratatui drops its "\n".
    it "expands the tabs of the elements of an Array, each on its row" do
      expect(described_class.paragraph_text(["ab\nc\td", nil, 1, span])).to eq(["ab\nc     d", "1", span])
    end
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

  # Text in another ASCII-compatible encoding came back as it was: Select raised
  # Encoding::CompatibilityError joining it to its UTF-8 arrow.
  it "transcodes ISO-8859-1, Windows-1252 and Shift_JIS text to UTF-8" do
    {
      "Caffè".encode("ISO-8859-1") => "Caffè", # File.read(path, encoding: "ISO-8859-1"), a Latin-1 locale
      "“Caffè” –".encode("Windows-1252") => "“Caffè” –",
      "日本".encode("Shift_JIS") => "日本"
    }.each do |text, utf8|
      expect(described_class.utf8(text)).to eq(utf8).and have_attributes(encoding: Encoding::UTF_8)
    end
    expect(spans("Caffè\n\e[1mok".encode("ISO-8859-1"))).to eq([[["Caffè", nil]], [["ok", [nil, nil, [:bold]]]]])
  end

  # ratatui drew a line holding a character with no Unicode mapping as an empty line.
  it "reads characters an encoding leaves undefined, and its broken bytes, as U+FFFD" do
    expect(described_class.utf8(String.new("a\x81\xADb", encoding: Encoding::Windows_31J))).to eq("a\u{FFFD}b")
    expect(described_class.utf8(String.new("caf\xE9 \x81", encoding: Encoding::Windows_1252))).to eq("café \u{FFFD}")
    expect(described_class.utf8(String.new("\x93\xFA\x96", encoding: Encoding::Shift_JIS))).to eq("日\u{FFFD}") # cut off
  end

  # Ruby has no table from these encodings to UTF-8: encode raised Encoding::ConverterNotFoundError.
  it "keeps the ASCII of text Ruby cannot transcode, with one U+FFFD for every other character" do
    expect(described_class.utf8(String.new("Vi\xEAt Nam", encoding: "Windows-1258"))).to eq("Vi\u{FFFD}t Nam")
    expect(described_class.utf8(String.new("a\x83\x5Cb", encoding: "MacJapanese"))).to eq("a\u{FFFD}b") # ソ: its second byte is "\\"
    expect(described_class.utf8(String.new("Hi +AOk-", encoding: "UTF-7"))).to eq("Hi +AOk-").and have_attributes(encoding: Encoding::UTF_8)
  end

  it "drops non-SGR escapes and carriage returns" do
    expect(spans("\e]0;title\aok\e[2K!\r")).to eq([[["ok!", nil]]])
    expect(spans("\e]8;;http://x\e\\link\e]8;;\e\\")).to eq([[["link", nil]]])
    expect(spans("a\e@b\eMc\eZd\e\\x\e]y")).to eq([[["abcdxy", nil]]]) # C1 controls as two bytes
    expect(spans("a\e[12")).to eq([[["a\e[12", nil]]]) # a CSI cut off before its final byte stays
  end

  # ESC ( B, ESC 7, ESC 8 and ESC c stayed in the text: ratatui drew "(B", "7", "8" and "c".
  it "drops the escapes of a tput log that are not CSI" do
    expect(spans("\e[31merror\e(B\e[m done")).to eq([[["error", [:red, nil, []]], [" done", nil]]]) # tput setaf 1, tput sgr0
    expect(spans("\e7progress 50%\e8")).to eq([[["progress 50%", nil]]]) # tput sc, tput rc
    expect(spans("\ecafter reset")).to eq([[["after reset", nil]]])
  end

  # ECMA-35: nF is ESC, intermediates (0x20-0x2F) and a final (0x30-0x7E); Fp and
  # Fs are ESC and one byte (0x30-0x3F, 0x60-0x7E).
  it "drops the nF, Fp and Fs escapes, from the first byte of each range to the last" do
    expect(spans("a\e(0b\e(~c\e Fd\e/Be")).to eq([[["abcde", nil]]])
    expect(spans("a\e$(Cb\e#8c")).to eq([[["abc", nil]]]) # two intermediates, DECALN
    expect(spans("a\e0b\e?c\e=d\e>e")).to eq([[["abcde", nil]]])
    expect(spans("a\e`b\e~c\enx")).to eq([[["abcx", nil]]])
  end

  # Only the introducer went: the payload stayed in the text.
  it "drops DCS, APC, PM and SOS strings up to their ST, payload included" do
    expect(spans("a\eP1$r0m\e\\b")).to eq([[["ab", nil]]]) # a DECRQSS reply
    expect(spans("a\e_Ga=T;AAAA\e\\img")).to eq([[["aimg", nil]]]) # a Kitty image transmit
    expect(spans("a\e^note\e\\b\eXnote\e\\c")).to eq([[["abc", nil]]])
  end

  # As an OSC without its terminator. ECMA-48 has no ESC in a payload: the next escape ends it.
  it "drops only the introducer of a string without ST, not the rest of the line" do
    expect(spans("a\ePpayload rest")).to eq([[["apayload rest", nil]]])
    expect(spans("a\e_one \eP1$r\e\\b")).to eq([[["aone b", nil]]])
    expect(spans("a\ePx\e]0;t\e\\b")).to eq([[["axb", nil]]]) # the ST ends the OSC
    expect(spans("a\ePone\ab\e_two\ac")).to eq([[["aone\abtwo\ac", nil]]]) # BEL ends an OSC only
  end

  # Ansi.text converts line by line: there the string has no ST on its line.
  it "drops a string over several lines in strip, and only its introducer in the lines" do
    expect(described_class.strip("a\ePone\ntwo\e\\b")).to eq("ab")
    expect(spans("a\ePone\ntwo\e\\b")).to eq([[["aone", nil]], [["twob", nil]]])
  end

  it "ignores malformed extended colors instead of raising" do
    expect(spans("\e[38;9mx")).to eq([[["x", nil]]])
  end

  # A 38, 48 or 58 without a known selector assigned nil: it cleared the color in use.
  it "keeps the color in use on a malformed extended color" do
    kept = [:red, :green, "31", [:underlined]]

    expect(underline_spans("\e[31;42;4;58;5;31mx\e[38;9;48;9;58;9my\e[58mz\e[59mw"))
      .to eq([["x", kept], ["y", kept], ["z", kept], ["w", [:red, :green, nil, [:underlined]]]])
  end

  # Fewer than three components raised ArgumentError.
  it "reads the empty or missing components of a truecolor as 0" do
    expect(spans("\e[38;2;255;;mx")).to eq([[["x", ["#ff0000", nil, []]]]])
    expect(spans("\e[38;2;255;0mx")).to eq([[["x", ["#ff0000", nil, []]]]])
    expect(spans("\e[48;2;0;128mx")).to eq([[["x", [nil, "#008000", []]]]])
    expect(spans("\e[38;2;255mx")).to eq([[["x", ["#ff0000", nil, []]]]])
    expect(spans("\e[38;2mx")).to eq([[["x", ["#000000", nil, []]]]])
    expect(spans("\e[38;2;1;2;3;1mx")).to eq([[["x", ["#010203", nil, [:bold]]]]]) # the next parameter still applies
  end

  # SGR 58 took one parameter: the rest read as blink, red or resets.
  it "reads SGR 58 as the underline color only" do
    expect(underline_spans("\e[58;5;31mx")).to eq([["x", [nil, nil, "31", []]]])
    expect(underline_spans("\e[1;58;2;0;0;0mx")).to eq([["x", [nil, nil, "#000000", [:bold]]]])
    expect(underline_spans("\e[58;5;31;1mx")).to eq([["x", [nil, nil, "31", [:bold]]]])
    expect(underline_spans("\e[58;2;255mx")).to eq([["x", [nil, nil, "#ff0000", []]]])
  end

  it "resets only the underline color on SGR 59, and it too on a full reset" do
    expect(underline_spans("\e[4;58;5;31mx\e[59my"))
      .to eq([["x", [nil, nil, "31", [:underlined]]], ["y", [nil, nil, nil, [:underlined]]]])
    expect(underline_spans("\e[31;42;58;5;33mx\e[59my"))
      .to eq([["x", [:red, :green, "33", []]], ["y", [:red, :green, nil, []]]])
    expect(underline_spans("\e[58;5;31mx\e[59my\e[58;5;31mz\e[0mw"))
      .to eq([["x", [nil, nil, "31", []]], ["y", nil], ["z", [nil, nil, "31", []]], ["w", nil]])
  end

  # ITU T.416: ":" separates the sub-parameters of a code. The whole sequence was dropped, with the codes next to it.
  describe "an SGR with colon sub-parameters" do
    it "reads an indexed color as with semicolons, for 38, 48 and 58" do
      expect(underline_spans("\e[38:5:196mx")).to eq([["x", ["196", nil, nil, []]]])
      expect(underline_spans("\e[48:5:22mx")).to eq([["x", [nil, "22", nil, []]]])
      expect(underline_spans("\e[58:5:31mx")).to eq([["x", [nil, nil, "31", []]]])
    end

    it "reads a truecolor with and without the color space" do
      expect(underline_spans("\e[38:2::10:20:30mx")).to eq([["x", ["#0a141e", nil, nil, []]]])
      expect(underline_spans("\e[38:2:10:20:30mx")).to eq([["x", ["#0a141e", nil, nil, []]]])
      expect(underline_spans("\e[48:2:1:10:20:30mx\e[48:2:40:50:60my")).to eq([["x", [nil, "#0a141e", nil, []]], ["y", [nil, "#28323c", nil, []]]])
      expect(underline_spans("\e[58:2::10:20:30mx\e[58:2:40:50:60my")).to eq([["x", [nil, nil, "#0a141e", []]], ["y", [nil, nil, "#28323c", []]]])
      expect(underline_spans("\e[38:2::10:20:30::1:1mx")).to eq([["x", ["#0a141e", nil, nil, []]]]) # T.416's tolerance after the color
    end

    it "reads a missing component as 0, and takes none from the next parameter" do
      expect(spans("\e[38:2:10mx")).to eq([[["x", ["#0a0000", nil, []]]]])
      expect(spans("\e[38:2:10;1mx")).to eq([[["x", ["#0a0000", nil, [:bold]]]]])
      expect(spans("\e[38:2mx")).to eq([[["x", ["#000000", nil, []]]]])
      expect(spans("\e[38:5;7mx")).to eq([[["x", ["0", nil, [:reversed]]]]])
      expect(spans("\e[38:2:300:0:0mx")).to eq([[["x", ["#ff0000", nil, []]]]]) # clamped to 255
    end

    it "reads every underline style as underlined, and 4:0 as none" do
      (1..5).each { |style| expect(spans("\e[4:#{style}mx")).to eq([[["x", [nil, nil, [:underlined]]]]]) }
      expect(spans("\e[1;4mx\e[4:0my")).to eq([[["x", [nil, nil, %i[bold underlined]]], ["y", [nil, nil, [:bold]]]]])
    end

    it "reads an unknown underline style as underlined, and an empty one as 0" do
      expect(spans("\e[4:6mx\e[4:my")).to eq([[["x", [nil, nil, [:underlined]]], ["y", nil]]])
    end

    it "keeps the other codes of the sequence, before and after" do
      expect(spans("\e[1;4:3mx")).to eq([[["x", [nil, nil, %i[bold underlined]]]]])
      expect(spans("\e[4:3;31mx")).to eq([[["x", [:red, nil, [:underlined]]]]])
      expect(underline_spans("\e[4:3;58:2::255:0:0;1mx\e[4:0;59my")).to eq([["x", [nil, nil, "#ff0000", %i[underlined bold]]], ["y", [nil, nil, nil, [:bold]]]])
    end

    # A 38 cut off before them read "4:3" as its color.
    it "does not take a group for a parameter of the code before it" do
      expect(spans("\e[38;5;4:3mx")).to eq([[["x", ["0", nil, [:underlined]]]]])
    end

    it "ignores an unknown group alone: it is no reset, and its sub-parameters are no codes" do
      red = [:red, nil, []]

      %w[38:1 38:3:1:2:3 1:2 0:0 :].each { |group| expect(spans("\e[31m\e[#{group}mx")).to eq([[["x", red]]]), group }
      expect(spans("\e[1;38:1;31mx")).to eq([[["x", [:red, nil, [:bold]]]]])
    end

    it "strips to the same text" do
      expect(described_class.strip("a\e[58:2::10:20:30mb\e[1;4:3mc\e[4:0m")).to eq("abc")
    end
  end

  it "strips every escape for plain text" do
    expect(described_class.strip("\e[1;31mred\e[0m\e]0;t\a!")).to eq("red!")
    expect(described_class.strip("bold\e(B plain")).to eq("bold plain")
    expect(described_class.strip("\e7a\e8\ec\eP1$r0m\e\\b\e_Ga=T;AAAA\e\\")).to eq("ab")
  end

  # strip took the SGRs first: "\e(" and the "B" left next to it read as one escape.
  it "strips the escapes of the text as it is, not of what its SGRs leave side by side" do
    expect(described_class.strip("cut \e(\e[31mBeta\e[0m")).to eq("cut \e(Beta")
    expect(described_class.strip("cut \e\e[31mbeta")).to eq("cut \ebeta")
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
