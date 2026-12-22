# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/markdown"

RSpec.describe Ratacharm::Components::Markdown do
  let(:result) { Charming::Components::Result }
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }
  let(:doc) { "# Title\n\nSome *emph* and **strong** text with a [link](https://example.com).\n\n```ruby\ndef x = 1\n```\n" }
  let(:list) { (1..30).map { |n| "- item #{n}" }.join("\n") } # 30 rendered lines

  def rows(text) = text.lines.map(&:rstrip)

  def shown(component, width: 20, height: 5) = rows(screen_text(component, width: width, height: height))

  # [char, fg, bg, modifiers] of every cell the block draws, row by row.
  def cells(width, height)
    headless(width, height) do
      RatatuiRuby.draw { |frame| yield Ratacharm::ClippedFrame.new(frame), frame.area }
      (0...height).flat_map { |y| (0...width).map { |x| RatatuiRuby.get_cell_at(x, y).then { |c| [c.char, c.fg, c.bg, c.modifiers] } } }
    end
  end

  def drawn(component, width: 30, height: 7) = cells(width, height) { |frame, area| component.draw(frame, area) }

  # Charming's own rendering of *content* at *width*, its ANSI turned into ratatui text.
  def charming(content, width: 30, height: 7, **options)
    lines = Ratacharm::Ansi.text(Charming::Markdown::Renderer.new(content: content, width: width, **options).render)
    cells(width, height) { |frame, area| frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: lines), area) }
  end

  def cell_at(cells, x, y, width: 30) = cells[y * width + x]

  def key(name) = key_event(name)

  def wheel(button) = Charming::Events::MouseEvent.new(button: button, x: 0, y: 0)

  describe "rendering" do
    it "shows Charming's rendering wrapped at the pane width, its ANSI styling as cell styles" do
      screen = drawn(described_class.new(content: doc))

      expect(screen).to eq(charming(doc))
      expect(shown(described_class.new(content: doc), width: 30, height: 7)).to eq([
        " Title", "", "Some emph and strong text with", "a link <https://example.com>.", "", "", "  def x = 1"
      ])
      expect(cell_at(screen, 1, 0)).to eq(["T", :indexed_228, :indexed_63, [:bold]])
      expect(cell_at(screen, 5, 2)).to eq(["e", :indexed_252, nil, [:italic]])
      expect(cell_at(screen, 14, 2)).to eq(["s", :indexed_252, nil, [:bold]])
    end

    it "wraps at width: instead of the pane width when given" do
      expected = rows(Ratacharm::Ansi.strip(Charming::Markdown::Renderer.new(content: doc, width: 16).render))

      expect(shown(described_class.new(content: doc, width: 16), width: 30, height: expected.length)).to eq(expected)
      expect(expected[2..3]).to eq(["Some emph and", "strong text with"])
    end

    it "renders with its Charming theme, pinned or the app's" do
      expect(charming(doc, theme: nord)).not_to eq(charming(doc))

      expect(drawn(described_class.new(content: doc, theme: nord))).to eq(charming(doc, theme: nord))
      markdown = described_class.new(content: doc)
      markdown.app_theme = nord
      expect(drawn(markdown)).to eq(charming(doc, theme: nord))
    end

    it "passes syntax_highlighting, style and base_url on to Charming's renderer" do
      [{syntax_highlighting: false}, {style: :light}].each do |options|
        expect(charming(doc, **options)).not_to eq(charming(doc))
        expect(drawn(described_class.new(content: doc, **options))).to eq(charming(doc, **options))
      end

      relative = described_class.new(content: "See [guide](guide.md).", base_url: "https://x.com/docs/")
      expect(shown(relative, width: 40, height: 1)).to eq(["See guide <https://x.com/docs/guide.md>."])
    end

    it "drops OSC 8 hyperlinks, URL included, without leaking escapes; by default the URL shows" do
      link = "a [link](https://e.com) here"

      expect(shown(described_class.new(content: link, hyperlinks: true), width: 30, height: 1)).to eq(["a link here"])
      expect(shown(described_class.new(content: link), width: 30, height: 1)).to eq(["a link <https://e.com> here"])
    end

    it "reads any content as UTF-8 text where Charming's renderer raises: nil, Symbols, binary, Latin-1, stray bytes" do
      expect(shown(described_class.new(content: nil), height: 1)).to eq([""])
      expect(shown(described_class.new(content: :hello), height: 1)).to eq(["hello"])
      expect(shown(described_class.new(content: "# café".b), height: 1)).to eq([" café"]) # File.binread, Net::HTTP bodies
      expect(shown(described_class.new(content: String.new("café 日本", encoding: Encoding::US_ASCII)), height: 1)).to eq(["café 日本"]) # File.read in a C locale
      expect(shown(described_class.new(content: "café".encode(Encoding::ISO_8859_1)), height: 1)).to eq(["café"])
      expect(shown(described_class.new(content: "caf\xFF"), height: 1)).to eq(["caf\u{FFFD}"])
    end

    it "expands tabs, which ratatui cells drop, at 4-column stops: the same document as with spaces" do
      tabbed = shown(described_class.new(content: "- a\n\n\tb\n\n```\n\tc\td\n```"), height: 6)

      expect(tabbed).to eq(shown(described_class.new(content: "- a\n\n    b\n\n```\n    c   d\n```"), height: 6))
      expect(tabbed.values_at(2, 5)).to eq(["  b", "      c   d"]) # b still continues the list item
    end

    it "never raises on tiny areas" do
      markdown = described_class.new(content: doc)

      expect(screen_text(markdown, width: 0, height: 0)).to eq("")
      expect(screen_text(markdown, width: 1, height: 1)).to eq(" \n") # the heading's padding cell
    end
  end

  it "renders again only when the content, the width or the theme change" do
    allow(Charming::Markdown::Renderer).to receive(:new).and_call_original
    content = +"one"
    markdown = described_class.new(content: content)

    2.times { shown(markdown) }
    expect(Charming::Markdown::Renderer).to have_received(:new).once

    content << " two" # edited in place
    expect(shown(markdown).first).to eq("one two")
    markdown.content = "three"
    expect(shown(markdown).first).to eq("three")
    shown(markdown, width: 25)
    markdown.app_theme = nord
    shown(markdown, width: 25)
    expect(Charming::Markdown::Renderer).to have_received(:new).exactly(5).times
  end

  # The lines converted at the first draw kept their colors.
  it "renders again when the color level or the terminal's background change" do
    level = described_class.new(content: doc)
    auto = described_class.new(content: doc, style: :auto)
    Charming::UI::Background.assume = :dark
    before = [drawn(level), drawn(auto)]

    Charming::UI::ColorSupport.level = :color16
    expect(drawn(level)).to eq(charming(doc)).and(satisfy { |cells| cells != before.first })

    Charming::UI::ColorSupport.level = :truecolor
    Charming::UI::Background.assume = :light
    expect(drawn(auto)).to eq(charming(doc, style: :auto)).and(satisfy { |cells| cells != before.last })
  ensure
    Charming::UI::ColorSupport.level = :truecolor
    Charming::UI::Background.assume = nil
  end

  describe "scrolling" do
    let(:markdown) { described_class.new(content: list).tap { |component| shown(component) } }

    it "moves by a line with up/k and down/j, all handled" do
      expect(markdown.handle_key(key("down"))).to eq(result.handled)
      expect(markdown.handle_key(key("j"))).to eq(result.handled)
      expect(shown(markdown).first).to eq("• item 3")

      expect(markdown.handle_key(key("up"))).to eq(result.handled)
      expect(shown(markdown).first).to eq("• item 2")
      expect(markdown.handle_key(key("k"))).to eq(result.handled)
      expect(markdown.handle_key(key("k"))).to eq(result.handled) # at the top: stays
      expect([markdown.offset, shown(markdown).first]).to eq([0, "• item 1"])
    end

    it "pages by the pane height less one line, like Viewport, and jumps with home/end, stopping at the last screenful" do
      expect(markdown.handle_key(key("page_down"))).to eq(result.handled)
      expect(shown(markdown).first).to eq("• item 5") # 5 rows: 4 lines a page

      expect(markdown.handle_key(key("end"))).to eq(result.handled)
      expect(shown(markdown)).to eq((26..30).map { |n| "• item #{n}" })
      markdown.handle_key(key("down"))
      markdown.handle_key(key("page_down"))
      expect(markdown.offset).to eq(25)

      expect(markdown.handle_key(key("page_up"))).to eq(result.handled)
      expect(markdown.offset).to eq(21)
      expect(markdown.handle_key(key("home"))).to eq(result.handled)
      expect(shown(markdown).first).to eq("• item 1")

      shown(markdown, height: 12)
      markdown.handle_key(key("page_down"))
      expect(shown(markdown, height: 12).first).to eq("• item 12")
    end

    it "stops at the last line the screen shows in a pane taller than the screen" do
      tall = RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 20, height: 12)
      long = described_class.new(content: list)
      on_screen = -> { rows(draw_text(width: 20, height: 5) { |frame, _| long.draw(frame, tall) }) }
      on_screen.call
      long.handle_key(key("end"))

      expect(on_screen.call).to eq((26..30).map { |n| "• item #{n}" })
    end

    it "scrolls Viewport::WHEEL lines per wheel notch" do
      expect(markdown.handle_mouse(wheel(65))).to eq(result.handled)
      expect(shown(markdown).first).to eq("• item #{Ratacharm::Components::Viewport::WHEEL + 1}")
      expect(markdown.handle_mouse(wheel(64))).to eq(result.handled)
      expect(markdown.offset).to eq(0)
    end

    it "leaves other keys and the rest of the mouse alone" do
      %w[x enter left ctrl+d].each { |name| expect(markdown.handle_key(key(name))).to be_nil }
      expect(markdown.handle_mouse(wheel(0))).to be_nil
      expect(markdown.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0, motion: true))).to be_nil
      expect(markdown.offset).to eq(0)
    end

    it "shows a new document from the top" do
      markdown.handle_key(key("end"))
      markdown.content = "# Other"

      expect([markdown.content, markdown.offset]).to eq(["# Other", 0])
      expect(shown(markdown).first).to eq(" Other")
    end

    it "re-clamps when a bigger pane leaves less to scroll" do
      markdown.handle_key(key("end"))

      expect(shown(markdown, height: 10).first).to eq("• item 21")
      expect(markdown.offset).to eq(20)
      expect(shown(markdown, height: 40).first).to eq("• item 1")

      prose = described_class.new(content: "word " * 20)
      shown(prose, width: 10, height: 2)
      prose.handle_key(key("end"))
      expect(prose.offset).to eq(8) # 10 wrapped lines
      expect(shown(prose, width: 40, height: 2).first).to start_with("word word") # 3 lines now
      expect(prose.offset).to eq(1)
    end
  end
end
