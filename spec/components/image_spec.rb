# frozen_string_literal: true

require "spec_helper"

RSpec.describe Ratacharm::Components::Image do
  let(:kitty_terminal) { Charming::Image::Terminal.new(env: {"TERM" => "xterm-kitty"}) }
  let(:source) { Charming::Image::Source.new(data: "fake-png-bytes", terminal: kitty_terminal) }
  let(:image) { described_class.new(source: source, rows: 2, cols: 3) }

  # An Image on a terminal without graphics.
  def plain(fallback = "")
    described_class.new(
      source: Charming::Image::Source.new(data: "x", terminal: Charming::Image::Terminal.new(env: {})),
      rows: 1, cols: 1, fallback: fallback
    )
  end

  # Image reads NO_COLOR itself (spec_helper pins only Charming's colour
  # depth): run each example without it, whatever the shell exports.
  around do |example|
    previous = ENV.delete("NO_COLOR")
    example.run
  ensure
    ENV["NO_COLOR"] = previous
  end

  it "builds placeholder rows carrying the image id in the foreground" do
    rows = image.placeholder_rows
    expect(rows.length).to eq(2)

    cells, fg = rows.first
    expect(cells.scan(Charming::Image::Protocol::Kitty::PLACEHOLDER).length).to eq(3)
    expect(fg).to eq(format("#%06x", source.image_id))
  end

  it "cuts the placeholder block to the cells a pane shows" do
    rows = described_class.new(source: source, rows: 200, cols: 200).placeholder_rows(2, 3)

    expect(rows.map { |cells, _| cells.scan(Charming::Image::Protocol::Kitty::PLACEHOLDER).length }).to eq([3, 3])
    expect { screen_text(described_class.new(source: source, rows: 200, cols: 200), width: 4, height: 2) }.not_to raise_error
  end

  # Rows past a shorter pane were drawn over the widgets below it.
  it "draws only the rows that both the pane and the image have" do
    counts = lambda do |rows:, pane_height:|
      tall = described_class.new(source: source, rows: rows, cols: 3)
      pane = RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 6, height: pane_height)
      draw_text(width: 6, height: 5) { |frame, _| tall.draw(frame, pane) }
        .lines.map { |line| line.scan(Charming::Image::Protocol::Kitty::PLACEHOLDER).length }
    end

    expect(counts.call(rows: 4, pane_height: 2)).to eq([3, 3, 0, 0, 0])
    expect(counts.call(rows: 2, pane_height: 4)).to eq([3, 3, 0, 0, 0])
  end

  it "refuses sizes the Kitty diacritics cannot encode, when built" do
    expect { described_class.new(source: source, rows: 298, cols: 2) }.to raise_error(ArgumentError, /at most 297 cells/)
  end

  it "registers the out-of-band transmit exactly once during a dispatch" do
    escapes = Charming::Escape.collecting do
      image.register_transmit
      image.register_transmit
    end

    expect(escapes.length).to eq(1)
    expect(escapes.first.payload).to include("\e_G")
    expect(source.transmitted?).to be true
  end

  it "does nothing on terminals without graphics support" do
    escapes = Charming::Escape.collecting { plain.register_transmit }
    expect(escapes).to be_empty
  end

  it "falls back to the text with NO_COLOR set: crossterm drops the colour carrying the image id" do
    image = described_class.new(source: source, rows: 1, cols: 3, fallback: "a café".b) # bytes: this path converts them too

    ENV["NO_COLOR"] = "1"
    expect(Charming::Escape.collecting { image.register_transmit }).to be_empty
    expect(screen_text(image, width: 6, height: 1)).to eq("a café\n")

    ENV["NO_COLOR"] = ""
    expect(screen_text(image, width: 6, height: 1)).not_to include("café")
  end

  context "with the fallback text, on a terminal without graphics" do
    # ratatui raised TypeError on every frame: the app stayed on the error screen.
    it "draws a fallback read as bytes as UTF-8, and stray bytes as U+FFFD" do
      binary = "[canción.wav]".b.freeze # Dir.children in a C locale
      ascii = String.new("[canci\xC3\xB3n.wav]", encoding: Encoding::US_ASCII) # File.read in a C locale

      expect(screen_text(plain(binary), width: 13, height: 1)).to eq("[canción.wav]\n")
      expect(screen_text(plain(ascii), width: 13, height: 1)).to eq("[canción.wav]\n")
      expect(screen_text(plain("x\xFFy".b), width: 3, height: 1)).to eq("x\u{FFFD}y\n")
    end

    # The escapes showed as text: "[31mno image[0m".
    it "turns the ANSI styling of the fallback into cell styles" do
      text, colors = headless(14, 1) do
        Ratacharm::Renderer.new.render(plain("\e[31mno image\e[0m plain"))
        [RatatuiRuby.get_buffer_content, [0, 7, 9].map { |x| RatatuiRuby.get_cell_at(x, 0).fg }]
      end

      expect(text).to eq("no image plain\n")
      expect(colors).to eq([:red, :red, nil])
    end

    # ratatui drops "\t": the fallback showed "ab" for "a\tb".
    it "expands the tabs of the fallback to the next 8-column stop, line by line" do
      expect(screen_text(plain("界\tx\nc\td"), width: 9, height: 2)).to eq("界      x\nc       d\n")
    end

    it "wraps a long fallback at word boundaries" do
      expect(screen_text(plain("one two three"), width: 9, height: 2)).to eq("one two  \nthree    \n")
    end
  end
end
