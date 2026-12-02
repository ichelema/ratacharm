# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/paragraph"

RSpec.describe Ratacharm::Components::Paragraph do
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }

  def rows(text) = text.lines.map(&:chomp)

  def cell(component, x, y, width: 10, height: 2)
    headless(width, height) do
      Ratacharm::Renderer.new.render(component)
      RatatuiRuby.get_cell_at(x, y)
    end
  end

  it "wraps long lines at word boundaries by default and clips with wrap: false" do
    expect(rows(screen_text(described_class.new(text: "one two three"), width: 8, height: 2))).to eq(["one two ", "three   "])
    expect(rows(screen_text(described_class.new(text: "one two three", wrap: false), width: 8, height: 2))).to eq(["one two ", "        "])
  end

  it "aligns its lines" do
    expect(screen_text(described_class.new(text: "ab", alignment: :right), width: 6, height: 1).chomp).to eq("    ab")
    expect(screen_text(described_class.new(text: "ab", alignment: :center), width: 6, height: 1).chomp).to eq("  ab  ")
  end

  it "turns ANSI styling into cell styles instead of printing escape codes" do
    paragraph = described_class.new(text: "\e[1;31mred\e[0m plain\nnext")

    expect(rows(screen_text(paragraph, width: 10, height: 2))).to eq(["red plain ", "next      "])
    expect([cell(paragraph, 0, 0).fg, cell(paragraph, 0, 0).modifiers]).to eq([:red, [:bold]])
    expect(cell(paragraph, 4, 0).fg).to be_nil
  end

  # Ansi.text raised ArgumentError: the draw ended on the error screen.
  it "draws a truecolor SGR with empty or missing components" do
    paragraph = described_class.new(text: "\e[38;2;255;;mred\e[0m \e[48;2;0;128mgreen")

    expect(rows(screen_text(paragraph, width: 10, height: 1))).to eq(["red green "])
    expect([cell(paragraph, 0, 0).fg, cell(paragraph, 4, 0).bg]).to eq(["#ff0000", "#008000"])
  end

  # ESC ( B, ESC 7 and ESC 8 stayed in the text: "error(B done" and "7progress 50%8".
  it "drops the escapes of a tput log that are not CSI" do
    paragraph = described_class.new(text: "\e[31merror\e(B\e[m done\n\e7progress 50%\e8")

    expect(rows(screen_text(paragraph, width: 12, height: 2))).to eq(["error done  ", "progress 50%"])
    expect([cell(paragraph, 0, 0, width: 12).fg, cell(paragraph, 6, 0, width: 12).fg]).to eq([:red, nil])
  end

  it "re-reads a callable text on every draw and replaces it with text=" do
    count = 1
    paragraph = described_class.new(text: -> { "n=#{count}" })
    expect(screen_text(paragraph, width: 6, height: 1)).to start_with("n=1")

    count = 2
    expect(paragraph.text).to eq("n=2")
    expect(screen_text(paragraph, width: 6, height: 1)).to start_with("n=2")

    paragraph.text = "fixed"
    expect(screen_text(paragraph, width: 6, height: 1)).to start_with("fixed")
  end

  it "shows any other value, such as a live count, as its to_s" do
    expect(screen_text(described_class.new(text: -> { 42 }), width: 4, height: 1)).to eq("42  \n")
    expect(screen_text(described_class.new(text: :idle), width: 4, height: 1)).to eq("idle\n")
    expect(screen_text(described_class.new(text: nil), width: 4, height: 1)).to eq("    \n")
  end

  it "draws binary text (File.binread, HTTP bodies) as UTF-8 and stray bytes as U+FFFD" do
    expect(screen_text(described_class.new(text: "Café".b), width: 6, height: 1)).to eq("Café  \n")
    expect(screen_text(described_class.new(text: "Caf\xE9 au lait"), width: 12, height: 1)).to eq("Caf\u{FFFD} au lait\n")
  end

  it "draws ratatui Line and Span objects and arrays of them" do
    bold = RatatuiRuby::Style::Style.new(modifiers: [:bold])
    line = RatatuiRuby::Text::Line.new(spans: [RatatuiRuby::Text::Span.new(content: "ab", style: bold), RatatuiRuby::Text::Span.new(content: "cd")])
    span = RatatuiRuby::Text::Span.new(content: "ef", style: RatatuiRuby::Style::Style.new(fg: :green))

    expect(screen_text(described_class.new(text: line), width: 6, height: 1)).to start_with("abcd")
    expect(screen_text(described_class.new(text: span), width: 6, height: 1)).to start_with("ef")

    stacked = described_class.new(text: [line, span])
    expect(rows(screen_text(stacked, width: 6, height: 2))).to eq(["abcd  ", "ef    "])
    expect(cell(stacked, 0, 0).modifiers).to eq([:bold])
    expect(cell(stacked, 0, 1).fg).to eq(:green)
  end

  it "styles with its theme token, keeping the conventional colors without a theme" do
    muted = described_class.new(text: "x", token: :muted)
    expect(cell(muted, 0, 0).fg).to eq(:dark_gray)
    expect(%i[info warn].map { |token| cell(described_class.new(text: "x", token: token), 0, 0).fg }).to eq(%i[cyan yellow])
    expect(cell(described_class.new(text: "x"), 0, 0).fg).to be_nil

    muted.app_theme = nord
    expect(cell(muted, 0, 0).fg).to eq(Ratacharm::Theme.style(nord, :muted).fg)
    expect(cell(described_class.new(text: "x", theme: nord), 0, 0).fg).to eq(Ratacharm::Theme.style(nord, :text).fg)
  end

  it "handles no keys and no mouse" do
    paragraph = described_class.new(text: "x")

    expect(paragraph.handle_key(Charming::Events::KeyEvent.new(key: :enter))).to be_nil
    expect(paragraph.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0))).to be_nil
  end

  it "never raises on tiny areas" do
    paragraph = described_class.new(text: "a long line\nand another")

    [[0, 0], [1, 1]].each do |width, height|
      expect {
        draw_text(width: 2, height: 2) { |frame, _| paragraph.draw(frame, RatatuiRuby::Layout::Rect.new(width: width, height: height)) }
      }.not_to raise_error
    end
    expect(screen_text(paragraph, width: 1, height: 1)).to eq("a\n")
  end
end
