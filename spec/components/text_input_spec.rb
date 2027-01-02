# frozen_string_literal: true

require "spec_helper"

# A prompt with REPL history in a 10-column pane, and a log of submitted values.
module TextInputSpecApp
  Rect = RatatuiRuby::Layout::Rect

  class ShowView < Ratacharm::View
    def panes(_area) = {prompt: Rect.new(x: 2, y: 1, width: 10, height: 1)}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      prompt.draw(frame, panes(area)[:prompt])
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    on_submit :prompt, :submitted
    slot(:prompt) { Ratacharm::Components::TextInput.new(placeholder: "command", history: %w[first second]) }

    def show
      @log ||= []
      draw ShowView.new(prompt: prompt, log: @log.join(","))
    end

    def submitted(value)
      @log << value
      prompt.value = ""
      show
    end
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::TextInput do
  let(:result) { Charming::Components::Result }
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }

  def type_into(input, text)
    text.each_char { |char| input.handle_key(key_event(char)) }
  end

  def press_key(input, *names)
    names.map { |name| input.handle_key(key_event(name)) }.last
  end

  def rect(x, y, width, height) = RatatuiRuby::Layout::Rect.new(x: x, y: y, width: width, height: height)

  def click_at(x, button: 0)
    Charming::Events::MouseEvent.new(button: button, x: x, y: 0)
  end

  def paste_event(text)
    Charming::Events::PasteEvent.new(text: text)
  end

  # Draws *component* focused into *area* (default: the whole terminal) and
  # returns the buffer text plus the terminal cursor.
  def draw_with_cursor(component, width:, height: 1, area: nil)
    component.focused = true
    headless(width, height) do
      RatatuiRuby.draw { |frame| component.draw(Ratacharm::ClippedFrame.new(frame), area || frame.area) }
      [RatatuiRuby.get_buffer_content, RatatuiRuby.get_cursor_position]
    end
  end

  def cell_at(component, x, width: 12)
    headless(width, 1) do
      Ratacharm::Renderer.new.render(component)
      RatatuiRuby.get_cell_at(x, 0)
    end
  end

  describe "keys" do
    let(:input) { described_class.new(value: "ab") }

    it "inserts typed characters at the cursor and submits the value on enter" do
      expect(input.captures_text?).to be true

      type_into(input, "c")
      press_key(input, "home")
      type_into(input, "日")
      expect([input.value, input.cursor]).to eq(["日abc", 1])

      expect(press_key(input, "enter")).to eq(result.submitted("日abc"))
    end

    it "does not type ctrl or alt chords" do
      expect(input.handle_key(key_event("ctrl+a"))).to be_nil
      expect(input.handle_key(key_event("alt+b"))).to be_nil
      expect(input.value).to eq("ab")
    end

    it "moves with left/right/home/end and edits with backspace/delete, clamped at both ends" do
      expect(press_key(input, "left", "left", "left")).to eq(result.handled)
      expect(input.cursor).to eq(0)
      expect(press_key(input, "backspace")).to eq(result.handled)
      press_key(input, "delete")
      expect(input.value).to eq("b")

      press_key(input, "end", "right", "backspace", "backspace", "delete")
      expect([input.value, input.cursor]).to eq(["", 0])
    end

    it "moves and deletes whole graphemes" do
      decomposed = described_class.new(value: "café")
      press_key(decomposed, "backspace")
      expect(decomposed.value).to eq("caf")

      family = "\u{1F468}‍\u{1F469}‍\u{1F467}"
      input = described_class.new(value: "#{family}x")
      press_key(input, "left", "left")
      expect(input.cursor).to eq(0)
      press_key(input, "right")
      expect(input.cursor).to eq(family.length)
      press_key(input, "home", "delete")
      expect(input.value).to eq("x")
    end

    it "leaves keys it does not use unhandled" do
      expect(%w[tab escape up down f5].map { |name| input.handle_key(key_event(name)) }).to all(be_nil)
    end
  end

  describe "history" do
    let(:input) { described_class.new(history: %w[first second]) }

    it "recalls earlier values with up and returns to the draft with down" do
      type_into(input, "dr")

      expect(press_key(input, "up")).to eq(result.handled)
      expect([input.value, input.cursor]).to eq(["second", 6])
      press_key(input, "up", "up")
      expect(input.value).to eq("first")

      press_key(input, "down")
      expect(input.value).to eq("second")
      press_key(input, "down")
      expect(input.value).to eq("dr")
      expect(press_key(input, "down")).to be_nil
    end

    it "leaves up/down unhandled without history, and value= ends the recall" do
      expect(press_key(described_class.new(history: []), "up")).to be_nil

      press_key(input, "up")
      input.value = ""
      expect(press_key(input, "down")).to be_nil
      expect(input.value).to eq("")
    end
  end

  describe "value" do
    it "puts the cursor at the end when the value is replaced" do
      input = described_class.new
      input.value = "prefilled"
      expect(input.cursor).to eq(9)

      type_into(input, "!")
      expect(input.value).to eq("prefilled!")
    end

    it "takes Charming's cursor: option, clamped" do
      expect(described_class.new(value: "abc", cursor: 0).cursor).to eq(0)
      expect(described_class.new(value: "abc", cursor: 9).cursor).to eq(3)
    end

    it "coerces nil and drops what a single line cannot show" do
      expect(described_class.new(value: nil).value).to eq("")

      input = described_class.new
      input.value = nil
      expect(input.value).to eq("")

      input.value = "a\tb\r\nc\e"
      expect([input.value, input.cursor]).to eq(["a bc", 4])
    end

    # Dropping control characters raised on such text, as Charming's TextInput shows it.
    it "reads a value read in a C locale or as bytes as UTF-8" do
      input = described_class.new(value: String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII)) # File.read in a C locale
      expect([input.value, input.cursor]).to eq(["café", 4])
      expect(screen_text(input, width: 6, height: 1)).to eq("café  \n")

      input.value = "\xC3\xA9t\xC3\xA9".b # ENV, ARGV, File.binread
      expect(input.value).to eq("été")
    end

    # [[:cntrl:]] read the Windows-1252 quotes and dash (0x93, 0x94, 0x96) as C1
    # controls and dropped them; typing or pasting è into an ISO-8859-1 value raised
    # Encoding::CompatibilityError.
    it "keeps the quotes of a Windows-1252 value and takes è typed or pasted into an ISO-8859-1 one" do
      input = described_class.new(value: "“Caffè” –".encode("Windows-1252"))
      expect([input.value, input.cursor]).to eq(["“Caffè” –", 9])

      input.value = "Tè".encode("ISO-8859-1")
      type_into(input, "è")
      input.handle_paste(paste_event("è"))
      expect([input.value, input.cursor]).to eq(["Tèèè", 4])
    end

    it "returns a copy, so callers cannot desync the cursor" do
      input = described_class.new(value: "abc  ")
      input.value.clear
      expect(input.value).to eq("abc  ")

      press_key(input, "enter").value.strip! # a controller normalizing what it was handed
      type_into(input, "x")
      expect(input.value).to eq("abc  x")
    end
  end

  describe "paste" do
    it "inserts at the cursor, turning tabs into spaces and dropping newlines and control characters" do
      input = described_class.new(value: "<>", cursor: 1)

      expect(input.handle_paste(paste_event("first\tsecond\r\nthird\e"))).to eq(result.handled)
      expect([input.value, input.cursor]).to eq(["<first secondthird>", 18])
      expect(input.handle_paste(paste_event("\a\n"))).to eq(result.handled)
      expect(input.value).to eq("<first secondthird>")
    end
  end

  describe "mouse" do
    it "places the cursor at the clicked display column" do
      input = described_class.new(value: "日本語")

      expect(input.handle_mouse(click_at(4))).to eq(result.handled)
      expect(input.cursor).to eq(2)
      input.handle_mouse(click_at(1)) # right half of 日
      expect(input.cursor).to eq(1)
      input.handle_mouse(click_at(99))
      expect(input.cursor).to eq(3)
    end

    {right: 2, middle: 1}.each do |name, button|
      it "places the cursor with a #{name} click too" do
        input = described_class.new(value: "abc")

        expect(input.handle_mouse(click_at(1, button: button))).to eq(result.handled)
        expect(input.cursor).to eq(1)
      end
    end

    it "maps clicks through the horizontal scroll" do
      input = described_class.new(value: "abcdefghij")
      draw_with_cursor(input, width: 5) # shows "ghij" + the cursor cell

      input.handle_mouse(click_at(1))
      expect(input.cursor).to eq(7)
    end

    it "places the cursor after a grapheme of several code points" do
      input = described_class.new(value: "née")

      input.handle_mouse(click_at(2))
      expect(input.cursor).to eq(3)
    end

    it "maps a click on a masked value by asterisk, not by the width of the value" do
      wide = described_class.new(value: "日本x", masked: true)
      wide.handle_mouse(click_at(2)) # the third *
      expect(wide.cursor).to eq(2)

      family = "\u{1F468}‍\u{1F469}‍\u{1F467}"
      input = described_class.new(value: "#{family}x", masked: true)
      input.handle_mouse(click_at(1))
      expect(input.cursor).to eq(family.length)
      input.handle_mouse(click_at(2))
      expect(input.cursor).to eq(family.length + 1)
    end

    it "maps a click on a masked value through the horizontal scroll" do
      input = described_class.new(value: "é" * 8, masked: true)
      draw_with_cursor(input, width: 4) # shows the last three * + the cursor cell

      input.handle_mouse(click_at(1))
      expect(input.cursor).to eq(12)
    end

    it "ignores releases, drags, and the wheel" do
      input = described_class.new(value: "abc")
      events = [
        Charming::Events::MouseEvent.new(button: 3, x: 0, y: 0, release: true),
        Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0, motion: true),
        Charming::Events::MouseEvent.new(button: 64, x: 0, y: 0)
      ]

      expect(events.map { |event| input.handle_mouse(event) }).to all(be_nil)
      expect(input.cursor).to eq(3)
    end
  end

  describe "drawing" do
    it "places the terminal cursor by display width" do
      expect(draw_with_cursor(described_class.new(value: "日本語"), width: 20).last).to eq([6, 0])
      expect(draw_with_cursor(described_class.new(value: "a😀b"), width: 20).last).to eq([4, 0])
      expect(draw_with_cursor(described_class.new(value: "abc", cursor: 1), width: 20, height: 3,
        area: rect(4, 2, 10, 1)).last).to eq([5, 2])
    end

    it "scrolls horizontally to keep the cursor visible" do
      input = described_class.new
      type_into(input, ("a".."z").to_a.join)
      expect(draw_with_cursor(input, width: 10)).to eq(["rstuvwxyz \n", [9, 0]])

      press_key(input, "left", "left", "left")
      expect(draw_with_cursor(input, width: 10)).to eq(["rstuvwxyz \n", [6, 0]])

      press_key(input, "home")
      expect(draw_with_cursor(input, width: 10)).to eq(["abcdefghij\n", [0, 0]])

      press_key(input, "end")
      draw_with_cursor(input, width: 10)
      20.times { press_key(input, "backspace") }
      expect(draw_with_cursor(input, width: 10)).to eq(["abcdef    \n", [6, 0]])
    end

    # The cell was kept without the cursor too: the value showed as "bcdefghij ".
    it "keeps a cell for the cursor only while focused, so a value as wide as the pane shows whole without the focus" do
      input = described_class.new(value: "abcdefghij")

      expect(screen_text(input, width: 10, height: 1)).to eq("abcdefghij\n")
      expect(draw_with_cursor(input, width: 10)).to eq(["bcdefghij \n", [9, 0]])
      input.focused = false
      expect(screen_text(input, width: 10, height: 1)).to eq("abcdefghij\n")
      input.handle_mouse(click_at(2)) # the c, as drawn
      expect(input.cursor).to eq(2)

      expect(screen_text(described_class.new(value: "abcdefghijkl"), width: 10, height: 1)).to eq("cdefghijkl\n")
    end

    it "keeps every cell on its column when a wide character is cut at the left edge" do
      input = described_class.new(value: "日本語")

      expect(draw_with_cursor(input, width: 4)).to eq([" 語 \n", [3, 0]])
      input.handle_mouse(click_at(0)) # the blank right half of 本
      expect(input.cursor).to eq(2)
    end

    it "masks the value with one asterisk per grapheme" do
      input = described_class.new(value: "日本", masked: true)

      expect(draw_with_cursor(input, width: 6)).to eq(["**    \n", [2, 0]])
    end

    it "scrolls a masked value by its asterisks, not by the width of the value" do
      input = described_class.new(value: "日" * 10, masked: true)
      draw_with_cursor(input, width: 5)
      press_key(input, *["backspace"] * 5)

      expect(draw_with_cursor(input, width: 5)).to eq(["**** \n", [4, 0]])
    end

    it "masks a decomposed accent and an emoji family as one asterisk each" do
      decomposed = described_class.new(value: "née", masked: true)
      expect(draw_with_cursor(decomposed, width: 6)).to eq(["***   \n", [3, 0]])

      family = described_class.new(value: "\u{1F468}‍\u{1F469}‍\u{1F467}", masked: true)
      expect(draw_with_cursor(family, width: 6)).to eq(["*     \n", [1, 0]])
    end

    it "masks a zero-width grapheme with its own asterisk" do
      input = described_class.new(value: "a​b", masked: true)
      expect(draw_with_cursor(input, width: 6)).to eq(["***   \n", [3, 0]])

      input.handle_mouse(click_at(2))
      expect(input.cursor).to eq(2)
      input.handle_mouse(click_at(99))
      expect(input.cursor).to eq(3)
    end

    it "maps a click on a masked value to whole graphemes" do
      typed = described_class.new(value: "née", masked: true)
      typed.handle_mouse(click_at(2)) # the third *
      expect(typed.cursor).to eq(3)
      expect(draw_with_cursor(typed, width: 6)).to eq(["***   \n", [2, 0]])
      type_into(typed, "x")
      expect(typed.value).to eq("néxe")
      typed.handle_mouse(click_at(99))
      expect(typed.cursor).to eq(5)

      erased = described_class.new(value: "née", masked: true)
      erased.handle_mouse(click_at(2))
      press_key(erased, "backspace")
      expect(erased.value).to eq("ne")
    end

    it "draws the terminal cursor only while focused" do
      input = described_class.new(value: "abc")
      frame = instance_spy(Ratacharm::ClippedFrame, area: rect(0, 0, 10, 1))

      input.draw(frame, rect(0, 0, 10, 1))
      expect(frame).not_to have_received(:set_cursor_position)
    end

    it "draws on tiny areas without raising or leaving its pane with the cursor" do
      input = described_class.new(value: "abc")
      input.focused = true

      expect(screen_text(input, width: 0, height: 0)).to eq("")
      expect(draw_with_cursor(input, width: 1)).to eq([" \n", [0, 0]])

      frame = instance_spy(Ratacharm::ClippedFrame, area: rect(0, 0, 10, 1))
      [rect(0, 0, 0, 1), rect(0, 1, 10, 0)].each do |area|
        expect { input.draw(frame, area) }.not_to raise_error
      end
      expect(frame).not_to have_received(:set_cursor_position)
    end
  end

  describe "styling" do
    it "draws the placeholder muted, focused or not, and the value plain or focus-styled" do
      placeholder = described_class.new(placeholder: "your name")
      expect(screen_text(placeholder, width: 12, height: 1)).to eq("your name   \n")
      expect(cell_at(placeholder, 0).fg).to eq(:dark_gray)
      placeholder.focused = true
      expect(cell_at(placeholder, 0).fg).to eq(:dark_gray)

      value = described_class.new(value: "your name")
      expect(cell_at(value, 0)).to have_attributes(fg: nil, modifiers: [])
      value.focused = true
      expect(cell_at(value, 0)).to have_attributes(fg: :yellow, modifiers: include(:bold))
    end

    # ratatui raised TypeError on a Symbol or a number, at every draw.
    it "draws a placeholder of any type via to_s, and ratatui text as it is" do
      {:name => "name", 42 => "42", false => "false", nil => "", RatatuiRuby::Text::Span.new(content: "span") => "span"}.each do |placeholder, text|
        expect(screen_text(described_class.new(placeholder: placeholder), width: 6, height: 1).rstrip).to eq(text)
      end
    end

    it "takes the placeholder and focus colors from the theme" do
      placeholder = described_class.new(placeholder: "your name", theme: nord)
      expect(cell_at(placeholder, 0).fg).to eq(Ratacharm::Theme.style(nord, :muted).fg)

      value = described_class.new(value: "your name", theme: nord)
      value.focused = true
      expect(cell_at(value, 0).fg).to eq(Ratacharm::Theme.style(nord, :title).fg)
    end
  end

  describe "in an app" do
    let(:app) { TextInputSpecApp::Application.new }

    it "scrolls a long value within its pane and submits all of it" do
      frames = run_app(app, *type("abcdefghijklmn"), width: 20, height: 3)
      expect(frames.last.lines[1]).to start_with("  fghijklmn ")

      frames = run_app(app, *type("abcdefghijklmn"), keystroke("home"), keystroke("enter"), width: 20, height: 3)
      expect(frames[-2].lines[1]).to start_with("  abcdefghij")
      expect(frames.last).to include("log: abcdefghijklmn")
    end

    it "types AltGr characters on Windows, which crossterm reports with ctrl+alt" do
      allow(Gem).to receive(:win_platform?).and_return(true)
      frames = run_app(app, *type("me"), keystroke("ctrl+alt+@"), *type("x.it"), keystroke("enter"), width: 20, height: 3)

      expect(frames.last).to include("log: me@x.it")
    end

    it "places the cursor where a click lands in pasted wide text" do
      frames = run_app(app, paste("日本語"), click(4, 1), release(4, 1), *type("x"), keystroke("enter"), width: 20, height: 3)

      expect(frames.last).to include("log: 日x本語")
    end

    it "recalls history and restores the draft" do
      frames = run_app(app, *type("dr"), keystroke("up"), keystroke("up"), keystroke("enter"),
        keystroke("up"), keystroke("down"), keystroke("enter"), width: 20, height: 3)

      expect(frames.last).to include("log: first,")
      expect(frames.last.lines[1]).to start_with("  command")
    end
  end
end

RSpec.describe Ratacharm::Components::TextInput, "basics" do
  let(:result) { Charming::Components::Result }
  let(:input) { described_class.new(value: "ab") }

  def key(name) = Charming::Events::KeyEvent.new(key: name)

  def char(c) = Charming::Events::KeyEvent.new(key: c.to_sym, char: c)

  it "captures text, inserts at the cursor, and submits on enter" do
    expect(input.captures_text?).to be true

    input.handle_key(char("c"))
    input.handle_key(key(:home))
    input.handle_key(char("x"))
    expect(input.value).to eq("xabc")

    expect(input.handle_key(key(:enter))).to eq(result.submitted("xabc"))
  end

  it "edits with backspace/delete and clamps cursor moves" do
    input.handle_key(key(:backspace))
    expect(input.value).to eq("a")

    input.handle_key(key(:home))
    input.handle_key(key(:delete))
    expect(input.value).to eq("")
    expect(input.handle_key(key(:left))).to eq(result.handled)
    expect(input.cursor).to eq(0)
  end

  it "places the cursor from clicks and sanitizes pastes" do
    input.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 1, y: 0))
    expect(input.cursor).to eq(1)

    input.handle_paste(Charming::Events::PasteEvent.new(text: "c\nd\e"))
    expect(input.value).to eq("acdb")
  end
end
