# frozen_string_literal: true

require "spec_helper"

# A 12x5 editor pane under a status line; ctrl+s shows what the controller reads.
module TextAreaSpecApp
  Rect = RatatuiRuby::Layout::Rect

  class ShowView < Ratacharm::View
    def panes(_area) = {editor: Rect.new(x: 0, y: 1, width: 12, height: 5)}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "saved: #{saved}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      editor.draw(frame, panes(area)[:editor])
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    key "ctrl+s", :save
    slot(:editor) { Ratacharm::Components::TextArea.new(placeholder: "notes") }

    # Not inspect: in a C locale it escapes every non-ASCII character.
    def show = draw(ShowView.new(editor: editor, saved: @saved.to_s.gsub("\n", "\\n")))

    def save
      @saved = editor.value
      show
    end
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::TextArea do
  let(:result) { Charming::Components::Result }
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }
  let(:ten_lines) { (1..10).map { |i| "line#{i}" }.join("\n") }

  def rect(x, y, width, height) = RatatuiRuby::Layout::Rect.new(x: x, y: y, width: width, height: height)

  def type_into(area, text)
    text.each_char { |char| area.handle_key(key_event(char)) }
  end

  def press_key(area, *names)
    names.map { |name| area.handle_key(key_event(name)) }.last
  end

  def position(area) = [area.cursor_row, area.cursor_col]

  def mouse_at(x, y, button: 0, **flags) = Charming::Events::MouseEvent.new(button: button, x: x, y: y, **flags)

  def paste_event(text) = Charming::Events::PasteEvent.new(text: text)

  # Draws *component* focused into *area* (default: the whole terminal) and
  # returns the buffer text plus the terminal cursor.
  def draw_with_cursor(component, width:, height:, area: nil)
    component.focused = true
    headless(width, height) do
      RatatuiRuby.draw { |frame| component.draw(Ratacharm::ClippedFrame.new(frame), area || frame.area) }
      [RatatuiRuby.get_buffer_content, RatatuiRuby.get_cursor_position]
    end
  end

  def cell_at(component, x, y)
    headless(12, 2) do
      Ratacharm::Renderer.new.render(component)
      RatatuiRuby.get_cell_at(x, y)
    end
  end

  describe "keys" do
    let(:area) { described_class.new(value: "ab\ncd") }

    it "captures text; enter inserts a newline instead of submitting" do
      expect(area.captures_text?).to be true

      type_into(area, "!")
      expect(press_key(area, "enter")).to eq(result.handled)
      type_into(area, "z")
      expect(area.value).to eq("ab\ncd!\nz")
    end

    it "takes Charming's newline chords, and leaves plain enter to a host with enter_newline: false" do
      host = described_class.new(value: "a", enter_newline: false)

      expect(press_key(host, "enter")).to be_nil
      %w[shift+enter ctrl+j ctrl+n].each { |chord| expect(press_key(host, chord)).to eq(result.handled) }
      expect(host.value).to eq("a\n\n\n")
      expect(host.handle_key(key_event("ctrl+a"))).to be_nil
    end

    it "moves across line boundaries and joins lines with backspace and delete" do
      press_key(area, "up", "right")
      expect(position(area)).to eq([1, 0])
      press_key(area, "left")
      expect(position(area)).to eq([0, 2])

      press_key(area, "delete")
      expect([area.value, position(area)]).to eq(["abcd", [0, 2]])
      press_key(area, "enter", "backspace")
      expect([area.value, position(area)]).to eq(["abcd", [0, 2]])
      press_key(area, "left", "delete", "delete")
      expect(area.value).to eq("ad")

      press_key(area, "home", "left", "backspace")
      expect(position(area)).to eq([0, 0])
      press_key(area, "right")
      expect(position(area)).to eq([0, 1])
      press_key(area, "end", "right", "delete")
      expect([area.value, position(area)]).to eq(["ad", [0, 2]])
    end

    it "moves and deletes whole graphemes" do
      decomposed = described_class.new(value: "x\ncafé")
      press_key(decomposed, "backspace")
      expect(decomposed.value).to eq("x\ncaf")

      family = "\u{1F468}‍\u{1F469}‍\u{1F467}"
      emoji = described_class.new(value: "#{family}!")
      press_key(emoji, "left", "left")
      expect(position(emoji)).to eq([0, 0])
      press_key(emoji, "delete")
      expect(emoji.value).to eq("!")
    end

    it "keeps the display column the vertical run started from" do
      area = described_class.new(value: "long line here\nab\nlong line here")
      press_key(area, "up", "up")
      expect(position(area)).to eq([0, 14])

      press_key(area, "left", "down", "down")
      expect(position(area)).to eq([2, 13])

      wide = described_class.new(value: "日本語\nabcdef")
      press_key(wide, "left", "left", "up")
      expect(position(wide)).to eq([0, 2])
      press_key(wide, "down")
      expect(position(wide)).to eq([1, 4])
    end

    it "pages the view and the cursor by the drawn height, clamped at both ends" do
      area = described_class.new(value: ten_lines)
      draw_with_cursor(area, width: 8, height: 3)

      expect(press_key(area, "page_up")).to eq(result.handled)
      expect(draw_with_cursor(area, width: 8, height: 3)).to eq(["line5   \nline6   \nline7   \n", [5, 2]])

      press_key(area, "page_up", "page_up")
      expect(draw_with_cursor(area, width: 8, height: 3)).to eq(["line1   \nline2   \nline3   \n", [5, 0]])

      press_key(area, "page_down")
      expect(draw_with_cursor(area, width: 8, height: 3)).to eq(["line4   \nline5   \nline6   \n", [5, 0]])
    end

    it "leaves keys it does not use unhandled" do
      expect(%w[tab escape f5].map { |name| area.handle_key(key_event(name)) }).to all(be_nil)
    end
  end

  describe "value and state" do
    it "moves the cursor to the end when the value is replaced" do
      area = described_class.new(value: "a\nb\nc")
      area.value = "x\nyz"
      expect(position(area)).to eq([1, 2])
    end

    it "normalizes newlines, expands tabs, and drops other control characters" do
      area = described_class.new
      area.value = "ab\r\ncd\rx\r\n"
      expect([area.value, position(area)]).to eq(["ab\ncd\nx\n", [3, 0]])

      area.value = "\tx\e!"
      expect(area.value).to eq("    x!")
    end

    # The old code raised ArgumentError on the US-ASCII value, and bytes lost their é.
    it "reads a value, a paste and a placeholder read in a C locale or as bytes as UTF-8" do
      area = described_class.new(value: String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII)) # File.read in a C locale
      expect(area.value).to eq("café")
      expect(screen_text(area, width: 6, height: 1)).to eq("café  \n")

      area.value = "\xC3\xA9t\xC3\xA9".b # ENV, ARGV, File.binread
      expect(area.value).to eq("été")

      area.handle_paste(paste_event("\xC3\xA9t\xC3\xA9".b))
      expect(area.value).to eq("étéété")

      placeholder = described_class.new(placeholder: String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII))
      expect(screen_text(placeholder, width: 6, height: 1)).to eq("café  \n")
    end

    # [:print:] read the Windows-1252 quotes and dash (0x93, 0x94, 0x96) as C1
    # controls and dropped them; typing or pasting è into an ISO-8859-1 value raised
    # Encoding::CompatibilityError.
    it "keeps the quotes of a Windows-1252 value and takes è typed or pasted into an ISO-8859-1 one" do
      area = described_class.new(value: "“Caffè” –\nok".encode("Windows-1252"))
      expect(area.value).to eq("“Caffè” –\nok")

      area.value = "Tè".encode("ISO-8859-1")
      type_into(area, "è")
      area.handle_paste(paste_event("è"))
      expect([area.value, position(area)]).to eq(["Tèèè", [0, 4]])
    end

    it "coerces nil" do
      expect(described_class.new(value: nil).value).to eq("")

      area = described_class.new(value: "x")
      area.value = nil
      expect([area.value, position(area)]).to eq(["", [0, 0]])
    end

    it "takes and exposes Charming's cursor, offset, and preferred column" do
      area = described_class.new(value: "ab\ncd", cursor: 4, offset: 1)
      expect([position(area), area.cursor, area.offset]).to eq([[1, 1], 4, 1])
      expect(described_class.new(value: "ab\ncd", cursor: 99).cursor).to eq(5)
      expect(described_class.new(value: "ab", cursor: 0).cursor).to eq(0)

      area = described_class.new(value: "abcdefgh\nab", preferred_column: 5)
      press_key(area, "up")
      expect([position(area), area.preferred_column]).to eq([[0, 5], 5])
      press_key(area, "left")
      expect(area.preferred_column).to be_nil
    end
  end

  describe "paste" do
    it "inserts at the cursor, keeping newlines and indentation" do
      area = described_class.new(value: "<>", cursor: 1)

      expect(area.handle_paste(paste_event("def x\r\n\tputs 1\nend\e"))).to eq(result.handled)
      expect([area.value, position(area)]).to eq(["<def x\n    puts 1\nend>", [2, 3]])
      expect(area.handle_paste(paste_event("\a"))).to eq(result.handled)
      expect(area.value).to eq("<def x\n    puts 1\nend>")
    end
  end

  describe "mouse" do
    it "places the cursor at the clicked display column and row" do
      area = described_class.new(value: "日本語\nab")

      expect(area.handle_mouse(mouse_at(2, 0))).to eq(result.handled)
      expect(position(area)).to eq([0, 1])
      area.handle_mouse(mouse_at(5, 9)) # past the last line and its end
      expect(position(area)).to eq([1, 2])
    end

    {right: 2, middle: 1}.each do |name, button|
      it "places the cursor with a #{name} click too" do
        area = described_class.new(value: "abc")

        expect(area.handle_mouse(mouse_at(1, 0, button: button))).to eq(result.handled)
        expect(position(area)).to eq([0, 1])
      end
    end

    it "maps clicks through both scroll offsets" do
      area = described_class.new(value: "#{"x" * 30}\n#{ten_lines}")
      draw_with_cursor(area, width: 8, height: 3) # rows 8-10, from column 0
      area.handle_mouse(mouse_at(1, 0))
      expect(position(area)).to eq([8, 1])

      press_key(area, "up", "up", "up", "up", "up", "up", "up", "up", "end")
      draw_with_cursor(area, width: 8, height: 3) # row 0 from column 23
      area.handle_mouse(mouse_at(2, 0))
      expect(position(area)).to eq([0, 25])
    end

    it "scrolls the view with the wheel, dragging the cursor only to keep it inside" do
      area = described_class.new(value: ten_lines)
      draw_with_cursor(area, width: 8, height: 3) # line8..line10, cursor on line10

      expect(area.handle_mouse(mouse_at(0, 0, button: 64))).to eq(result.handled)
      expect(draw_with_cursor(area, width: 8, height: 3)).to eq(["line5   \nline6   \nline7   \n", [5, 2]])

      area.handle_mouse(mouse_at(0, 0, button: 65))
      expect(draw_with_cursor(area, width: 8, height: 3)).to eq(["line8   \nline9   \nline10  \n", [5, 0]])
      area.handle_mouse(mouse_at(0, 0, button: 65))
      expect(position(area)).to eq([7, 5])
    end

    it "ignores releases and drags" do
      area = described_class.new(value: "abc")

      expect(area.handle_mouse(mouse_at(0, 0, button: 3, release: true))).to be_nil
      expect(area.handle_mouse(mouse_at(0, 0, motion: true))).to be_nil
      expect(position(area)).to eq([0, 3])
    end
  end

  describe "drawing" do
    it "places the terminal cursor by display width" do
      expect(draw_with_cursor(described_class.new(value: "日本\n語"), width: 20, height: 3).last).to eq([2, 1])
      expect(draw_with_cursor(described_class.new(value: "a😀b"), width: 20, height: 1).last).to eq([4, 0])
    end

    it "scrolls to the cursor and back to the content when the pane grows or lines go away" do
      area = described_class.new(value: ten_lines)
      expect(draw_with_cursor(area, width: 8, height: 3).first).to eq("line8   \nline9   \nline10  \n")
      expect(draw_with_cursor(area, width: 8, height: 12).first).to start_with("line1   \nline2   \n")

      short = described_class.new(value: (1..10).to_a.join("\n"))
      draw_with_cursor(short, width: 4, height: 5)
      13.times { press_key(short, "backspace") } # "10", then "9" through "5"
      expect(draw_with_cursor(short, width: 4, height: 5)).to eq(["1   \n2   \n3   \n4   \n    \n", [1, 3]])
    end

    it "keeps the cursor on the screen in a pane taller or wider than the screen" do
      tall = described_class.new(value: ten_lines)
      expect(draw_with_cursor(tall, width: 8, height: 3, area: rect(0, 0, 8, 10))).to eq(["line8   \nline9   \nline10  \n", [6, 2]])

      wide = described_class.new(value: "y" * 30)
      expect(draw_with_cursor(wide, width: 10, height: 1, area: rect(0, 0, 40, 1))).to eq(["yyyyyyyyy \n", [9, 0]])
    end

    it "scrolls horizontally to keep the cursor visible" do
      area = described_class.new(value: "short\n#{"y" * 30}")
      expect(draw_with_cursor(area, width: 10, height: 2)).to eq(["          \nyyyyyyyyy \n", [9, 1]])

      press_key(area, "up")
      expect(draw_with_cursor(area, width: 10, height: 2)).to eq(["short     \nyyyyyyyyyy\n", [5, 0]])
    end

    # The cell was kept without the cursor too: every line lost its first character.
    it "keeps a cell for the cursor only while focused, so a line as wide as the pane shows whole without the focus" do
      area = described_class.new(value: "0123456789\nabcdefghij")

      expect(screen_text(area, width: 10, height: 2)).to eq("0123456789\nabcdefghij\n")
      expect(draw_with_cursor(area, width: 10, height: 2)).to eq(["123456789 \nbcdefghij \n", [9, 1]])
      area.focused = false
      expect(screen_text(area, width: 10, height: 2)).to eq("0123456789\nabcdefghij\n")
      area.handle_mouse(mouse_at(2, 1)) # the c, as drawn
      expect(position(area)).to eq([1, 2])
    end

    it "keeps cells on their columns when a wide character is cut at the left edge" do
      area = described_class.new(value: "日本語\n#{"x" * 6}")

      expect(draw_with_cursor(area, width: 4, height: 2)).to eq([" 語 \nxxx \n", [3, 1]])
    end

    it "draws the terminal cursor only while focused" do
      frame = instance_spy(Ratacharm::ClippedFrame, area: rect(0, 0, 10, 2))

      described_class.new(value: "abc").draw(frame, rect(0, 0, 10, 2))
      expect(frame).not_to have_received(:set_cursor_position)
    end

    it "draws on tiny areas without raising, moving the cursor, or losing its scroll" do
      area = described_class.new(value: "abc")
      area.focused = true

      expect(screen_text(area, width: 0, height: 0)).to eq("")
      expect(draw_with_cursor(area, width: 1, height: 1)).to eq([" \n", [0, 0]])

      frame = instance_spy(Ratacharm::ClippedFrame, area: rect(0, 0, 10, 2))
      # negative sizes: `area.height - 4` panes on a 2-row terminal
      [rect(0, 0, 10, 0), rect(0, 2, 10, 0), rect(0, 0, 0, 3), rect(2, 2, -1, -2), rect(0, 0, 1, -1)].each do |pane|
        expect { area.draw(frame, pane) }.not_to raise_error
      end
      expect(frame).not_to have_received(:set_cursor_position)
      expect(draw_with_cursor(area, width: 5, height: 2)).to eq(["abc  \n     \n", [3, 0]])
    end
  end

  describe "styling" do
    it "draws the placeholder muted, focused or not, and the text plain or focus-styled" do
      placeholder = described_class.new(placeholder: "notes")
      expect(screen_text(placeholder, width: 6, height: 1)).to eq("notes \n")
      expect(cell_at(placeholder, 0, 0).fg).to eq(:dark_gray)
      placeholder.focused = true
      expect(cell_at(placeholder, 0, 0).fg).to eq(:dark_gray)

      text = described_class.new(value: "a\nb")
      expect(cell_at(text, 0, 1)).to have_attributes(symbol: "b", fg: nil)
      text.focused = true
      expect(cell_at(text, 0, 1)).to have_attributes(fg: :yellow, modifiers: include(:bold))
    end

    # ratatui raised TypeError on a Symbol or a number, at every draw.
    it "draws a placeholder of any type via to_s, and ratatui text as it is" do
      {:notes => "notes", 42 => "42", false => "false", nil => "", RatatuiRuby::Text::Span.new(content: "span") => "span"}.each do |placeholder, text|
        expect(screen_text(described_class.new(placeholder: placeholder), width: 6, height: 1).rstrip).to eq(text)
      end
    end

    # ratatui skips what it cannot read in an Array: only "span" was drawn.
    it "draws an Array placeholder one line per element, each via to_s, without the nils" do
      span = RatatuiRuby::Text::Span.new(content: "span", style: {fg: :red})
      bytes = "caf\xC3\xA9".b # ENV, File.binread
      placeholder = described_class.new(placeholder: [:a, nil, false, 1, [2], bytes, Pathname.new(bytes), span])

      expect(screen_text(placeholder, width: 6, height: 8).lines.map(&:rstrip)).to eq(["a", "false", "1", "[2]", "café", "café", "span", ""])
      headless(6, 7) do
        Ratacharm::Renderer.new.render(placeholder)
        expect(RatatuiRuby.get_cell_at(0, 6).fg).to eq(:red)
      end
    end

    it "takes the placeholder and focus colors from the theme" do
      placeholder = described_class.new(placeholder: "notes", theme: nord)
      expect(cell_at(placeholder, 0, 0).fg).to eq(Ratacharm::Theme.style(nord, :muted).fg)

      text = described_class.new(value: "a", theme: nord)
      text.focused = true
      expect(cell_at(text, 0, 0).fg).to eq(Ratacharm::Theme.style(nord, :title).fg)
    end
  end

  describe "in an app" do
    let(:app) { TextAreaSpecApp::Application.new }

    it "types lines with enter and ctrl+j, pastes indented code, and hands the value to the controller" do
      frames = run_app(app, *type("ab"), keystroke("enter"), *type("cd"), keystroke("ctrl+j"),
        paste("\tx\r\ny"), keystroke("ctrl+s"), width: 30, height: 6)

      expect(frames.last).to include('saved: ab\\ncd\\n    x\\ny')
      expect(frames.last.lines[1..4].map(&:rstrip)).to eq(["ab", "cd", "    x", "y"])
    end

    it "scrolls with page keys and the wheel" do
      frames = run_app(app, paste((1..20).map { |i| "l#{i}" }.join("\n")), keystroke("page_up"),
        scroll(2, 3, :up), scroll(2, 3, :down), keystroke("page_down"), width: 30, height: 6)

      first_rows = frames.last(5).map { |frame| frame.lines[1].strip }
      expect(first_rows).to eq(%w[l16 l11 l8 l11 l16])
    end

    it "places the cursor where a click lands in pasted wide text" do
      frames = run_app(app, paste("日本語\nabc"), click(2, 1), release(2, 1), *type("x"), keystroke("ctrl+s"), width: 30, height: 6)

      expect(frames.last).to include('saved: 日x本語\\nabc')
    end
  end
end

RSpec.describe Ratacharm::Components::TextArea, "basics" do
  let(:input) { described_class.new(value: "ab\ncd") }

  def key(name) = Charming::Events::KeyEvent.new(key: name)

  def char(c) = Charming::Events::KeyEvent.new(key: c.to_sym, char: c)

  it "captures text; enter inserts a newline instead of submitting" do
    expect(input.captures_text?).to be true

    input.handle_key(char("!"))
    input.handle_key(key(:enter))
    input.handle_key(char("z"))
    expect(input.value).to eq("ab\ncd!\nz")
  end

  it "moves across line boundaries and joins lines with backspace" do
    input.handle_key(key(:up)) # row 0, col clamped
    input.handle_key(key(:right)) # end of "ab": wraps to row 1, col 0
    expect([input.cursor_row, input.cursor_col]).to eq([1, 0])

    input.handle_key(key(:backspace))
    expect(input.value).to eq("abcd")
    expect([input.cursor_row, input.cursor_col]).to eq([0, 2])
  end

  it "places the cursor from clicks and pastes multiline text" do
    input.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 1, y: 0))
    input.handle_paste(Charming::Events::PasteEvent.new(text: "X\r\nY\e"))
    expect(input.value).to eq("aX\nYb\ncd")
    expect([input.cursor_row, input.cursor_col]).to eq([1, 1])
  end
end
