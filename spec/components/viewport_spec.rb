# frozen_string_literal: true

require "spec_helper"

RSpec.describe Ratacharm::Components::Viewport do
  let(:result) { Charming::Components::Result }
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }
  let(:viewport) { described_class.new(content: numbered(30).join("\n")) }
  let(:red) { RatatuiRuby::Text::Line.new(spans: [RatatuiRuby::Text::Span.new(content: "err", style: RatatuiRuby::Style::Style.new(fg: :red))]) }

  def key(name) = Charming::Events::KeyEvent.new(key: name)

  def numbered(count) = (1..count).map { |n| "line #{n}" }

  def shown(component, width: 12, height: 4) = screen_text(component, width: width, height: height).lines.map(&:rstrip)

  # The rows' text without the scrollbar's column.
  def texts(component, width: 12, height: 4) = shown(component, width: width, height: height).map { |row| row[0, width - 1].rstrip }

  def bar(component, height:) = shown(component, height: height).map { |row| row[-1] }.join

  def cell(component, x, y, width: 12, height: 4)
    headless(width, height) do
      Ratacharm::Renderer.new.render(component)
      RatatuiRuby.get_cell_at(x, y)
    end
  end

  it "scrolls with keys and clamps at both ends" do
    viewport.handle_key(key(:page_down))
    expect(viewport.offset).to eq(10)

    viewport.handle_key(key(:end))
    expect(viewport.offset).to eq(29)

    viewport.handle_key(key(:down))
    expect(viewport.offset).to eq(29)

    viewport.handle_key(key(:home))
    expect(viewport.offset).to eq(0)
    expect(viewport.handle_key(key(:up))).to eq(result.handled)
    expect(viewport.offset).to eq(0)
  end

  it "scrolls with the mouse wheel and ignores clicks" do
    wheel = Charming::Events::MouseEvent.new(button: 65, x: 0, y: 0)
    expect(viewport.handle_mouse(wheel)).to eq(result.handled)
    expect(viewport.offset).to eq(3)

    expect(viewport.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0))).to be_nil
  end

  it "draws only the rows in view: offsets past ratatui's u16 scroll do not crash" do
    log = described_class.new(content: (1..70_000).map { |n| "log #{n}" }.join("\n"))
    shown(log, height: 3)
    log.handle_key(key(:end))

    expect(texts(log, height: 3)).to eq(["log 69998", "log 69999", "log 70000"])
  end

  it "stops at the last screenful once drawn, re-clamping on draw and on content=" do
    shown(viewport, height: 5)
    viewport.handle_key(key(:end))
    viewport.handle_mouse(Charming::Events::MouseEvent.new(button: 65, x: 0, y: 0))

    expect([viewport.offset, texts(viewport, height: 5)]).to eq([25, numbered(30).last(5)])
    expect(texts(viewport, height: 10).first).to eq("line 21")
    viewport.content = "a\nb\nc" # shorter than the pane: nothing to scroll
    expect(viewport.offset).to eq(0)
    viewport.handle_key(key(:down))
    expect([viewport.offset, shown(viewport)]).to eq([0, ["a", "b", "c", ""]])
  end

  it "pages by the pane height less one line once drawn" do
    shown(viewport, height: 4)
    expect(viewport.handle_key(key(:page_down))).to eq(result.handled)
    expect(texts(viewport, height: 4)).to eq(numbered(30)[3, 4])

    shown(viewport, height: 8)
    viewport.handle_key(key(:page_down))
    expect(viewport.offset).to eq(10)
    viewport.handle_key(key(:page_up))
    expect(viewport.offset).to eq(3)
  end

  it "scrolls long lines sideways with left/right and h/l up to their end; home goes back to the top-left" do
    wide = described_class.new(content: "0123456789ABCDEF<END\nshort")
    shown(wide, width: 10, height: 2)

    expect(wide.handle_key(key(:right))).to eq(result.handled)
    expect(wide.handle_key(key(:l))).to eq(result.handled)
    expect(shown(wide, width: 10, height: 2)).to eq(%w[23456789AB ort])
    30.times { wide.handle_key(key(:right)) }
    expect([wide.column, shown(wide, width: 10, height: 2).first]).to eq([10, "ABCDEF<END"])
    wide.handle_key(key(:h))
    wide.handle_key(key(:left))
    expect(wide.column).to eq(8)

    wide.handle_key(key(:down))
    wide.handle_key(key(:home))
    expect([wide.offset, wide.column]).to eq([0, 0])
  end

  it "wraps lines at the pane width with wrap: true and scrolls by screen rows" do
    wrapped = described_class.new(content: "0123456789ABCDEF<END\nshort\nlast", wrap: true)
    expect(shown(wrapped, width: 10, height: 4)).to eq(%w[0123456789 ABCDEF<END short last])

    shown(wrapped, width: 10, height: 3) # 4 rows overflow: the scrollbar takes a column, 5 rows at 9
    wrapped.handle_key(key(:end))
    wrapped.handle_key(key(:right))
    expect([wrapped.column, texts(wrapped, width: 10, height: 3)]).to eq([0, %w[ND short last]])
    wrapped.handle_key(key(:up))
    expect(texts(wrapped, width: 10, height: 3)).to eq(%w[9ABCDEF<E ND short])
  end

  it "shows Array content one line per element: Strings, styled Lines and Spans, anything else as to_s" do
    array = described_class.new(content: ["a", red, RatatuiRuby::Text::Span.new(content: "span"), 42])

    expect(shown(array)).to eq(%w[a err span 42])
    expect(cell(array, 0, 1).fg).to eq(:red)
    expect(array.handle_key(key(:down))).to eq(result.handled)
    expect(shown(described_class.new(content: red), height: 1)).to eq(["err"])
  end

  it "expands hard tabs, which ratatui cells drop, to 8-column stops" do
    code = described_class.new(content: "func main() {\n\tif x {\n\t\treturn\n\t}")

    expect(shown(code, width: 24)).to eq(["func main() {", "        if x {", "                return", "        }"])
    expect(shown(described_class.new(content: ["ab\tc"]), height: 1)).to eq(["ab      c"])
  end

  it "draws nothing in a zero-width pane, its scrollbar included" do
    [0, 3].each do |x|
      screen = draw_text(width: 6, height: 4) { |frame, _| viewport.draw(frame, RatatuiRuby::Layout::Rect.new(x: x, y: 0, width: 0, height: 4)) }

      expect(screen).to eq("      \n" * 4)
    end
  end

  describe "in a pane past the screen's edge" do
    # A 16x6 screen with the pane drawn at the origin, rows without trailing blanks.
    def on_screen(component, width: 16, height: 10)
      draw_text(width: 16, height: 6) { |frame, _| component.draw(frame, RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: width, height: height)) }
        .lines.map(&:rstrip)
    end

    def last_text(component, **pane) = on_screen(component, **pane).last[0, 15].rstrip

    let(:twenty) { described_class.new(content: numbered(20).join("\n")) }

    it "scrolls to the last line the screen shows: at_bottom? only once it shows" do
      on_screen(twenty)
      13.times { twenty.handle_key(key(:down)) }
      expect([last_text(twenty), twenty.at_bottom?]).to eq(["line 19", false])

      twenty.handle_key(key(:end))
      expect([last_text(twenty), twenty.at_bottom?]).to eq(["line 20", true])

      twenty.handle_key(key(:up))
      expect([last_text(twenty), twenty.at_bottom?]).to eq(["line 19", false])
    end

    it "measures a pane one row past the bottom edge as the rows on the screen" do
      on_screen(twenty, height: 7)
      twenty.handle_key(key(:end))

      expect(last_text(twenty, height: 7)).to eq("line 20")
    end

    it "keeps the newest line on the screen with follow: true" do
      log = described_class.new(content: numbered(20).join("\n"), follow: true)
      expect(last_text(log)).to eq("line 20")

      log.content = numbered(21).join("\n")
      expect(last_text(log)).to eq("line 21")
    end

    it "draws the scrollbar on the last column the screen shows" do
      expect(on_screen(twenty, width: 30, height: 6).map { |row| row[15] }.join).to eq("▲█║║║▼")
    end
  end

  it "keeps the scrollbar out of the text's last column" do
    rows = (1..6).map { |n| format("row%02d-ABCDEFGHIJ", n) } # 16 columns
    wide = described_class.new(content: rows.join("\n"))
    shown(wide, width: 16, height: 3)
    2.times { wide.handle_key(key(:right)) }
    expect(shown(wide, width: 16, height: 3).first).to eq("ow01-ABCDEFGHIJ▲")
    expect(shown(wide, width: 16, height: 2).first).to eq("row01-ABCDEFGHIJ") # no bar fits: all columns are text

    wrapped = described_class.new(content: (["ABCDEFGHIJKL"] * 5).join("\n"), wrap: true)
    expect(shown(wrapped, width: 6, height: 3)).to eq(["ABCDE▲", "FGHIJ█", "KL   ▼"])
  end

  it "puts the scrollbar thumb at the bottom of the track on the last screenful" do
    shown(viewport, height: 8)
    viewport.handle_key(key(:end))
    expect(bar(viewport, height: 8)).to eq("▲║║║║██▼")

    viewport.handle_key(key(:home))
    expect(bar(viewport, height: 8)).to eq("▲██║║║║▼")
  end

  it "shows the focus with the focus style, also when the content fits" do
    short = described_class.new(content: "a\nb")
    expect(cell(short, 0, 0).fg).to be_nil

    short.focused = true
    expect([cell(short, 0, 0).fg, cell(short, 0, 0).modifiers]).to eq([:yellow, [:bold]])
    short.app_theme = nord
    expect(cell(short, 0, 0).fg).to eq(Ratacharm::Theme.style(nord, :title).fg)
  end

  it "follows a growing content with follow: true, stops when scrolled up and follows again from the bottom" do
    log = described_class.new(content: numbered(10).join("\n"), follow: true)
    expect([texts(log, height: 3), log.at_bottom?]).to eq([numbered(10).last(3), true])

    log.content = numbered(12).join("\n")
    expect(texts(log, height: 3)).to eq(numbered(12).last(3))

    log.handle_key(key(:up))
    log.content = numbered(20).join("\n")
    expect([log.at_bottom?, texts(log, height: 3).first]).to eq([false, "line 9"])

    log.handle_key(key(:end))
    log.content << "\nline 21" # edited in place
    expect(texts(log, height: 3).last).to eq("line 21")
  end

  # The view came back to the bottom but the follow stayed off, so new lines went out of view.
  it "follows again when a taller pane or an emptied log brings the view back to the bottom, not before" do
    log = described_class.new(content: numbered(10).join("\n"), follow: true)
    texts(log, height: 3)
    log.handle_key(key(:up))
    expect([texts(log, height: 4).last, log.at_bottom?]).to eq(["line 10", true]) # one row more is enough
    log.content = numbered(30).join("\n")
    expect([texts(log, height: 3), log.at_bottom?]).to eq([numbered(30).last(3), true])

    2.times { log.handle_key(key(:up)) }
    expect([texts(log, height: 4).last, log.at_bottom?]).to eq(["line 29", false])
    log.content = numbered(40).join("\n")
    expect(texts(log, height: 3).last).to eq("line 28")

    log.content = ""
    numbered(20).each { |line| log.content += "#{line}\n" }
    expect(texts(log, height: 3)).to eq(numbered(20).last(3))
  end

  it "does not start to follow at the bottom without follow: true" do
    page = described_class.new(content: numbered(3).join("\n"))
    shown(page, height: 3)
    page.content = numbered(20).join("\n")

    expect(texts(page, height: 3)).to eq(numbered(3))
  end

  it "takes Charming's offset:, column: and keymap: nil, and still accepts other keywords" do
    page = (["0123456789ABCDEF"] * 10).join("\n")
    started = described_class.new(content: page, offset: 4, column: 3, height: 9, width: 40)
    expect([shown(started, width: 10, height: 3).first, started.offset, started.column]).to eq(["3456789AB▲", 4, 3])

    plain = described_class.new(content: page, keymap: nil)
    shown(plain, width: 10, height: 2)
    expect(%i[j k h l].map { |name| plain.handle_key(key(name)) }).to eq([nil] * 4)
    expect([plain.handle_key(key(:down)), plain.handle_key(key(:right))]).to eq([result.handled] * 2)
    expect([plain.offset, plain.column]).to eq([1, 1])
  end

  it "ignores column: with wrap: true, so the wrapped rows keep their first columns" do
    wrapped = described_class.new(content: "0123456789ABCDEFGHIJ", wrap: true, column: 3)

    expect(shown(wrapped, width: 10, height: 2)).to eq(%w[0123456789 ABCDEFGHIJ])
    expect(wrapped.column).to eq(0)
  end

  it "scrolls a Span sideways and wraps it, like a String" do
    content = [RatatuiRuby::Text::Span.new(content: "0123456789ABCDEFGHIJ"), "x"]
    sideways = described_class.new(content: content)
    shown(sideways, width: 10, height: 2)
    sideways.handle_key(key(:right))

    expect(shown(sideways, width: 10, height: 2)).to eq(["123456789A", ""])
    expect(shown(described_class.new(content: content, wrap: true), width: 10, height: 3)).to eq(%w[0123456789 ABCDEFGHIJ x])
  end

  it "starts at the bottom with follow: true and clamps offset: from the start, as Charming does" do
    log = described_class.new(content: numbered(10).join("\n"), follow: true)

    expect([log.offset, log.at_bottom?]).to eq([9, true]) # no pane yet: one row
    expect(described_class.new(content: "a\nb", offset: 5).offset).to eq(1)
  end

  it "clamps a negative column: to the first column instead of raising at draw" do
    expect(shown(described_class.new(content: "abcdef", column: -2), width: 4, height: 1)).to eq(["abcd"])
  end

  it "wraps a wide glyph across the pane edge onto the next row, losing none" do
    wrapped = described_class.new(content: "abcd中ef文g", wrap: true)

    expect(shown(wrapped, width: 5, height: 4)).to eq(["abcd", "中ef", "文g", ""])
  end

  it "scrolls sideways past a wide glyph cut at the left edge, which stays blank, up to the line's end" do
    wide = described_class.new(content: "a中中中\nab中中")
    shown(wide, width: 5, height: 2)
    5.times { wide.handle_key(key(:right)) }

    expect([wide.column, shown(wide, width: 5, height: 2)]).to eq([2, [" 中中", "中中"]])
  end

  # ratatui draws no control character, but Text.width counts a column for each one.
  describe "with control characters" do
    let(:span) { RatatuiRuby::Text::Span }
    let(:line) { RatatuiRuby::Text::Line }

    it "wraps the visible text only: no blank rows" do
      ["abc\0\0\0def\0\0\0ghi", span.new(content: "abc\r\b\0def\u0085ghi"),
        line.new(spans: [span.new(content: "ab\0"), span.new(content: "c\0de\tf\0ghi")])].each do |content|
        wrapped = described_class.new(content: content, wrap: true)
        expect(shown(wrapped, width: 3, height: 3)).to eq(%w[abc def ghi])

        wrapped.handle_key(key(:end))
        expect(shown(wrapped, width: 3, height: 2)).to eq(%w[abc def])
        wrapped.handle_key(key(:end))
        expect(shown(wrapped, width: 3, height: 2)).to eq(%w[def ghi])
      end
    end

    it "scrolls sideways up to the end of the visible text" do
      text = "0123456789#{"\x01" * 30}"
      [text, "\e[31m#{text}", span.new(content: text), line.new(spans: [span.new(content: "0\x00123"), span.new(content: "456789\0\0")]), ["0123456789", "short#{"\x01" * 30}"]].each do |content|
        wide = described_class.new(content: content)
        shown(wide, width: 5, height: 1)
        50.times { wide.handle_key(key(:right)) }

        expect([wide.column, shown(wide, width: 5, height: 1)]).to eq([5, ["56789"]])
      end
    end

    it "puts a tab stop after them where the visible text reaches it" do
      expect(shown(described_class.new(content: ["a\0\tb", "\e[31ma\0\tb"]), height: 2)).to eq(["a       b"] * 2)
    end
  end

  # ratatui scrolls a Paragraph by a u16: the columns past 65,535 were out of reach, and wrap: true dropped them.
  describe "with a line of 100,000 columns" do
    let(:digits) { Array.new(20_000) { |n| format("%05d", n) }.join }
    let(:accents) { digits.tr("0", "é") }
    let(:styled) do
      spans = {red: accents[0, 99_993], blue: accents[99_993..]}.map do |color, content|
        RatatuiRuby::Text::Span.new(content: content, style: RatatuiRuby::Style::Style.new(fg: color))
      end
      RatatuiRuby::Text::Line.new(spans: spans)
    end

    it "scrolls sideways to its end, a String or a Line, which keeps its styles" do
      [digits, accents, styled].each do |content|
        wide = described_class.new(content: content, column: 200_000)
        expect([shown(wide, width: 10, height: 1), wide.column]).to eq([["1999819999"], 99_990])
        wide.handle_key(key(:right))
        expect(wide.column).to eq(99_990)
      end
      wide = described_class.new(content: styled, column: 200_000)
      expect([2, 3].map { |x| cell(wide, x, 0, width: 10, height: 1).fg }).to eq(%i[red blue])
    end

    it "shows every wrapped row" do
      {digits => %w[1310613107 1310813109], accents => %w[131é6131é7 131é8131é9]}.each do |content, middle|
        wrapped = described_class.new(content: content, wrap: true, offset: 6_553)
        shown(wrapped, width: 10, height: 2)
        wrapped.scroll_to(6_553) # the row across the column 65,535
        expect(shown(wrapped, width: 10, height: 2)).to eq(middle)

        wrapped.handle_key(key(:end))
        expect([wrapped.offset, shown(wrapped, width: 10, height: 2)]).to eq([9_998, %w[1999619997 1999819999]])
      end
    end

    it "leaves blank the lines that end before the first column in view" do
      wide = described_class.new(content: [digits, "short", "été", "\e[31mété", RatatuiRuby::Text::Span.new(content: "été")], column: 66_000)

      expect(shown(wide, width: 10, height: 5)).to eq(["1320013201", "", "", "", ""])
    end
  end

  # ratatui does not scroll a line aligned right or center: every wrapped row showed its first columns.
  it "wraps and scrolls sideways a Line aligned right or center" do
    %i[right center].each do |alignment|
      content = RatatuiRuby::Text::Line.new(spans: [RatatuiRuby::Text::Span.new(content: "0123456789ABCDE")], alignment: alignment)
      expect(shown(described_class.new(content: content, wrap: true), width: 5, height: 3)).to eq(%w[01234 56789 ABCDE])
      expect(shown(described_class.new(content: content, column: 7), width: 5, height: 1)).to eq(["789AB"])
    end
  end

  it "cuts a styled Line between and inside its spans, the wide glyph at the edge blank, and leaves it as it was" do
    spans = {red: "ab", blue: "c中d", green: "éf"}.map { |color, content| RatatuiRuby::Text::Span.new(content: content, style: RatatuiRuby::Style::Style.new(fg: color)) }
    content = RatatuiRuby::Text::Line.new(spans: spans.freeze).freeze
    seen = lambda do |column|
      wide = described_class.new(content: content, column: column)
      [shown(wide, width: 4, height: 1).first, cell(wide, 0, 0, width: 4, height: 1).fg]
    end

    expect([1, 2, 3, 4].map(&seen)).to eq([["bc中", :red], ["c中d", :blue], ["中dé", :blue], [" déf", nil]])
    expect(content.spans.map(&:content)).to eq(%w[ab c中d éf])
  end

  it "wraps and scrolls a Span in UTF-16, alone or in a Line" do
    span = RatatuiRuby::Text::Span.new(content: "été au café".encode("UTF-16LE"))

    [span, RatatuiRuby::Text::Line.new(spans: [span])].each do |content|
      expect(shown(described_class.new(content: content, wrap: true), width: 7, height: 2)).to eq(["été au", "café"])
      expect(shown(described_class.new(content: content, column: 4), width: 7, height: 1)).to eq(["au café"])
    end
  end

  it "reads binary and broken bytes as UTF-8: no blank line, no error when wrapping or scrolling sideways" do
    expect(shown(described_class.new(content: "caf\xC3\xA9\nab\xFF\tcd".b), height: 2)).to eq(["café", "ab\u{FFFD}     cd"]) # File.binread
    broken = "0123456789\xFF".dup.force_encoding(Encoding::UTF_8)
    expect(shown(described_class.new(content: broken, wrap: true), width: 6, height: 2)).to eq(["012345", "6789\u{FFFD}"])

    wide = described_class.new(content: broken)
    shown(wide, width: 6, height: 1)
    expect(wide.handle_key(key(:right))).to eq(result.handled)
  end

  # Looking for "\n" and "\e" raised Encoding::CompatibilityError on UTF-16 text.
  it "transcodes UTF-16 content, a String or Array Strings, to UTF-8" do
    expect(shown(described_class.new(content: "café\n\e[1mok\e[0m".encode("UTF-16LE")), height: 2)).to eq(["café", "ok"])
    expect(shown(described_class.new(content: ["été\nx".encode("UTF-16"), "plain"]), height: 3)).to eq(["été", "x", "plain"])
    expect(shown(described_class.new(content: "été au café".encode("UTF-16LE"), wrap: true), width: 7, height: 2)).to eq(["été au", "café"])
  end

  it "splits Array Strings at their own newlines" do
    expect(shown(described_class.new(content: ["one\ntwo", "", "three\n"]), height: 4)).to eq(["one", "two", "", "three"])
  end

  # The cache copied the Array only: its Strings stayed shared, so they never changed.
  it "sees Array Strings edited in place: wrapped again and split at a new newline" do
    log = [+"abc", +"x"]
    viewport = described_class.new(content: log, wrap: true)
    shown(viewport, width: 4, height: 5)

    log.first << "defgh" # streamed output appended to a line
    viewport.content = log
    expect(shown(viewport, width: 4, height: 5)).to eq(%w[abcd efgh x] + ["", ""])
    log.first << "\nnew"
    viewport.content = log
    expect(shown(viewport, width: 4, height: 5)).to eq(%w[abcd efgh new x] + [""])
  end

  it "keeps the colors of ANSI-styled content, as Charming's Viewport does, also wrapped and scrolled sideways" do
    colored = described_class.new(content: "\e[31mred\e[0m plain\n\e[1;32mgo\tbold\e[0m\nab\xFF\e[33my\e[0m".b)

    expect(shown(colored, width: 14, height: 3)).to eq(["red plain", "go      bold", "ab\u{FFFD}y"])
    expect(cell(colored, 0, 0, height: 3).fg).to eq(:red)
    expect(cell(colored, 4, 0, height: 3).fg).not_to eq(:red)
    expect(cell(colored, 0, 1, height: 3).modifiers).to include(:bold)
    shown(colored, width: 8, height: 3)
    colored.handle_key(key(:right))
    expect(shown(colored, width: 8, height: 3).first).to eq("ed plain")
    expect(cell(colored, 0, 0, width: 8, height: 3).fg).to eq(:red)

    wrapped = described_class.new(content: "\e[34mABCDEFGH\e[0m", wrap: true)
    expect(shown(wrapped, width: 5, height: 2)).to eq(%w[ABCDE FGH])
    expect(cell(wrapped, 0, 1, width: 5, height: 2).fg).to eq(:blue)
  end

  # Ansi.line raised ArgumentError: the draw ended on the error screen.
  it "draws a truecolor SGR with empty or missing components" do
    truncated = described_class.new(content: "\e[38;2;255;;mred\e[0m\n\e[48;2;0;128mgreen")

    expect(shown(truncated, height: 2)).to eq(%w[red green])
    expect([cell(truncated, 0, 0, height: 2).fg, cell(truncated, 0, 1, height: 2).bg]).to eq(["#ff0000", "#008000"])
  end

  # ESC ( B, ESC 7 and ESC 8 stayed in the text: "error(B done" and "7progress 50%8".
  it "drops the escapes of a tput log that are not CSI" do
    log = described_class.new(content: "\e[31merror\e(B\e[m done\n\e7progress 50%\e8")

    expect(shown(log, width: 14, height: 2)).to eq(["error done", "progress 50%"])
    expect([cell(log, 0, 0, width: 14, height: 2).fg, cell(log, 6, 0, width: 14, height: 2).fg]).to eq([:red, nil])
  end

  it "shows content that responds to render (a Charming component or view), as Charming does" do
    source = Struct.new(:text) { def render = text }.new("\e[33mfirst\e[0m\nsecond")
    viewport = described_class.new(content: source)

    expect(shown(viewport, height: 2)).to eq(%w[first second])
    expect(cell(viewport, 0, 0, height: 2).fg).to eq(:yellow)
    source.text = "changed"
    expect(shown(viewport, height: 2)).to eq(["changed", ""])
  end

  it "converts each ANSI line once, colors carried across lines: a growing log converts only its new lines" do
    text = +"\e[31ma\nb\e[0m\n"
    log = described_class.new(content: text)
    allow(Ratacharm::Ansi).to receive(:line).and_call_original
    allow(text).to receive(:lines).and_call_original

    expect(shown(log, height: 3)).to eq(["a", "b", ""])
    expect(cell(log, 0, 1, height: 3).fg).to eq(:red)
    expect(Ratacharm::Ansi).not_to have_received(:line)
    expect(text).not_to have_received(:lines) # drawn from the cache
    log.content << "\e[32mc\e[0m"
    expect(shown(log, height: 3)).to eq(%w[a b c])
    expect(cell(log, 0, 2, height: 3).fg).to eq(:green)
    expect(Ratacharm::Ansi).to have_received(:line).once
  end

  it "converts an unchanged line again when the underline color it inherits changes" do
    log = described_class.new(content: "\e[4;58;5;31mx\ny")

    expect(cell(log, 0, 1, height: 2).underline_color).to eq(:indexed_31)
    log.content = "\e[4;58;5;35mx\ny"
    expect(cell(log, 0, 1, height: 2).underline_color).to eq(:indexed_35)
  end

  # Unlike an Array, a String with an escape converts all its lines: left a String,
  # the plain line would count its "\r" as a column and wrap one glyph early.
  it "converts every line of a String with an escape, the plain ones too" do
    log = described_class.new(content: "\e[31mx\e[0m\nab\rcd\nend", wrap: true)

    expect(shown(log, width: 4, height: 4)).to eq(["x", "abcd", "end", ""])
  end

  # The Strings of an Array were only split at "\n": ratatui dropped the ESC and showed "[31mred[0m line".
  it "shows the ANSI colors of the Strings of an Array, as a String content does" do
    log = described_class.new(content: ["\e[31mred\e[0m line", "plain"])

    expect(shown(log, height: 2)).to eq(["red line", "plain"])
    expect([cell(log, 0, 0, height: 2).fg, cell(log, 4, 0, height: 2).fg, cell(log, 0, 1, height: 2).fg]).to eq([:red, nil, nil])
  end

  it "carries a color left open to the next Strings of an Array, past the elements that are not Strings" do
    carried = described_class.new(content: ["\e[32mok", "still\e[0m", "plain"])
    expect(shown(carried, height: 3)).to eq(%w[ok still plain])
    expect((0..2).map { |y| cell(carried, 0, y, height: 3).fg }).to eq([:green, :green, nil])

    span = RatatuiRuby::Text::Span.new(content: "span", style: RatatuiRuby::Style::Style.new(fg: :blue))
    mixed = described_class.new(content: ["\e[32mok", "mid", red, span, 42, "", "end\e[0m", "plain"])
    expect(shown(mixed, height: 8)).to eq(["ok", "mid", "err", "span", "42", "", "end", "plain"])
    # A String without an escape takes the open color; the Line and the Span keep their own, the number takes none.
    expect((0..7).map { |y| cell(mixed, 0, y, height: 8).fg }).to eq([:green, :green, :red, :blue, nil, nil, :green, nil])
  end

  # The state left open is not only a foreground: each of the others carries alone, too.
  it "carries a background, a modifier or an underline color left open alone to the next String of an Array" do
    seen = lambda do |sgr|
      log = described_class.new(content: ["\e[#{sgr}mopen", "next", "\e[0mplain"])
      (1..2).map { |y| cell(log, 0, y, height: 3).then { |at| [at.bg, at.modifiers, at.underline_color] } }
    end

    expect(seen["44"]).to eq([[:blue, [], nil], [nil, [], nil]])
    expect(seen["1"]).to eq([[nil, [:bold], nil], [nil, [], nil]])
    expect(seen["58;5;31"]).to eq([[nil, [], :indexed_31], [nil, [], nil]])
  end

  it "converts Array Strings with newlines of their own and byte reads with escapes" do
    log = described_class.new(content: [
      "\e[32mok\e[0m\n\e[33mwarn",
      "caf\xC3\xA9\e[0m \e[31mx\e[0m".b, # File.binread
      "caf\xC3\xA9 \e[31mx\e[0m".dup.force_encoding(Encoding::US_ASCII), # File.read in a C locale
      "ab\xFF\e[34my\e[0m", # a stray byte: Ansi.line's split raises on it
      "\e[1mbold\e[0m".encode("UTF-16LE")
    ])

    expect(shown(log, height: 6)).to eq(["ok", "warn", "café x", "café x", "ab\u{FFFD}y", "bold"])
    expect([[0, 0], [0, 1], [0, 2], [5, 2], [5, 3], [3, 4]].map { |x, y| cell(log, x, y, height: 6).fg })
      .to eq(%i[green yellow yellow red red blue])
    expect(cell(log, 0, 5, height: 6).modifiers).to include(:bold)
  end

  it "converts only the Array Strings with an escape or under an open color, once: a growing log converts only its new colored line" do
    log = ["plain", "\e[31ma", "b\e[0m"]
    viewport = described_class.new(content: log)
    allow(Ratacharm::Ansi).to receive(:line).and_call_original

    log << "more"
    viewport.content = log
    expect(shown(viewport, height: 5)).to eq(["plain", "a", "b", "more", ""])
    expect(cell(viewport, 0, 2, height: 5).fg).to eq(:red)
    expect(Ratacharm::Ansi).not_to have_received(:line) # a and b come from the cache, more stays a String
    log << "\e[32mc\e[0m"
    viewport.content = log
    expect(shown(viewport, height: 5)).to eq(%w[plain a b more c])
    expect(cell(viewport, 0, 4, height: 5).fg).to eq(:green)
    expect(Ratacharm::Ansi).to have_received(:line).once
  end

  # The cache key held the line as given: the same bytes read again as BINARY converted a second time.
  it "finds a converted line again when the log comes in another encoding, a String or an Array: only the new line converts" do
    text = "\e[31mcafé\e[0m"
    string = described_class.new(content: text)
    array = described_class.new(content: [text])
    allow(Ratacharm::Ansi).to receive(:line).and_call_original

    string.content = "#{text}\n".b + "\e[32mnew\e[0m" # File.binread after File.read
    array.content = [text.b, "\e[32mnew\e[0m"]
    [string, array].each do |log|
      expect(shown(log, height: 2)).to eq(%w[café new])
      expect([cell(log, 0, 0, height: 2).fg, cell(log, 0, 1, height: 2).fg]).to eq(%i[red green])
    end
    expect(Ratacharm::Ansi).to have_received(:line).twice # new, once in each log
  end

  # A content without ANSI skipped the cache, which went on holding every line of the log before it.
  it "keeps no converted line of a log once the content has no ANSI, a String or an Array: they convert again" do
    colored = "\e[31ma\e[0m"
    string = described_class.new(content: colored)
    array = described_class.new(content: [colored])
    allow(Ratacharm::Ansi).to receive(:line).and_call_original

    string.content = "cleared"
    array.content = [] # the log is emptied
    expect(shown(string, height: 1)).to eq(["cleared"])
    expect(Ratacharm::Ansi).not_to have_received(:line)
    string.content = colored
    array.content = [colored]
    expect([string, array].map { |log| cell(log, 0, 0, height: 1).fg }).to eq(%i[red red])
    expect(Ratacharm::Ansi).to have_received(:line).twice # once in each log
  end

  # Ansi.line cut the grapheme at the SGR, and ratatui dropped the mark its span started with: "cafe".
  it "keeps a grapheme an SGR cuts whole in its first style, a String or an Array, and the next tab stop with it" do
    lines = [
      "caf\e[31me\e[0ḿ au lait", # the reset comes between the e and its U+0301
      "\e[31mｶ\e[0mﾞ!", # a halfwidth dakuten
      "\e[31mက\e[34mါ\e[0m!", # U+102B has a cell of its own: it stays blue
      "A\e[31m✈\e[0m️\tX" # with its U+FE0F the airplane is two columns wide
    ]

    [lines.join("\n"), lines].each do |content|
      log = described_class.new(content: content)
      seen = ->(x, y) { cell(log, x, y, width: 9, height: 4).then { |at| [at.symbol, at.fg] } }

      expect(shown(log, width: 14, height: 4).first).to eq("café au lait")
      expect(seen[3, 0]).to eq(["é", :red])
      expect(seen[0, 1]).to eq(["ｶﾞ", :red])
      expect([seen[0, 2], seen[1, 2]]).to eq([["က", :red], ["ါ", :blue]])
      expect([seen[1, 3], seen[8, 3]]).to eq([["✈️", :red], ["X", nil]]) # X is in view in a pane 9 columns wide
    end
  end

  it "measures only the new lines when a wrapped log grows" do
    log = described_class.new(content: numbered(50).join("\n"), wrap: true, follow: true)
    shown(log, width: 10, height: 5)
    allow(RatatuiRuby::Text).to receive(:width).and_call_original

    log.content += "\nline 51"
    expect(texts(log, width: 10, height: 5).last).to eq("line 51")
    expect(RatatuiRuby::Text).to have_received(:width).once
  end
end
