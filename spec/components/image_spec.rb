# frozen_string_literal: true

require "spec_helper"

RSpec.describe Ratacharm::Components::Image do
  let(:kitty_terminal) { Charming::Image::Terminal.new(env: {"TERM" => "xterm-kitty"}) }
  let(:source) { Charming::Image::Source.new(data: "fake-png-bytes", terminal: kitty_terminal) }
  let(:image) { described_class.new(source: source, rows: 2, cols: 3) }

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
    plain = described_class.new(
      source: Charming::Image::Source.new(data: "x", terminal: Charming::Image::Terminal.new(env: {})),
      rows: 1, cols: 1
    )

    escapes = Charming::Escape.collecting { plain.register_transmit }
    expect(escapes).to be_empty
  end

  it "falls back to the text with NO_COLOR set: crossterm drops the colour carrying the image id" do
    image = described_class.new(source: source, rows: 1, cols: 3, fallback: "a cat")

    ENV["NO_COLOR"] = "1"
    expect(Charming::Escape.collecting { image.register_transmit }).to be_empty
    expect(screen_text(image, width: 6, height: 1)).to eq("a cat \n")

    ENV["NO_COLOR"] = ""
    expect(screen_text(image, width: 6, height: 1)).not_to include("a cat")
  end
end
