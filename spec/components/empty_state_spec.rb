# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/empty_state"

RSpec.describe Ratacharm::Components::EmptyState do
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }

  def rows(component, width:, height:) = screen_text(component, width: width, height: height).lines.map(&:rstrip)

  def cell(component, x, y, width: 12, height: 3)
    headless(width, height) do
      Ratacharm::Renderer.new.render(component)
      RatatuiRuby.get_cell_at(x, y)
    end
  end

  it "centers the default message horizontally and vertically" do
    expect(screen_text(described_class.new, width: 20, height: 5).lines.map(&:chomp)).to eq(
      [" " * 20, " " * 20, "  Nothing to show.  ", " " * 20, " " * 20]
    )
  end

  it "shows the loading message while loading, ahead of any error" do
    expect(rows(described_class.new(loading: true, error: "boom"), width: 12, height: 1)).to eq([" Loading..."])
    expect(rows(described_class.new(loading: true, loading_message: "Fetching"), width: 10, height: 1)).to eq([" Fetching"])
  end

  describe "error state" do
    it "shows the error message, preferring error_message over error" do
      expect(rows(described_class.new(error: "boom"), width: 6, height: 1)).to eq([" boom"])
      expect(rows(described_class.new(error: "boom", error_message: "Failed"), width: 6, height: 1)).to eq(["Failed"])
      expect(rows(described_class.new(error: RuntimeError.new("timeout")), width: 7, height: 1)).to eq(["timeout"])
    end

    it "adds the help line below the error, the pair centered vertically" do
      expect(rows(described_class.new(error: "boom", help: "r retries"), width: 11, height: 4)).to eq(["", "   boom", " r retries", ""])
    end

    it "ignores blank errors and help" do
      expect(rows(described_class.new(error: "  ", message: "empty"), width: 7, height: 1)).to eq([" empty"])
      expect(rows(described_class.new(error: "boom", error_message: ""), width: 6, height: 1)).to eq([" boom"])
      expect(rows(described_class.new(error: "boom", help: " "), width: 6, height: 3)).to eq(["", " boom", ""])
    end
  end

  it "expands tabs on every line of the message, loading message, error and help" do
    expect(rows(described_class.new(message: "a\tb"), width: 21, height: 1)).to eq(["      a       b"])
    expect(rows(described_class.new(loading: true, loading_message: "x\ty"), width: 21, height: 1)).to eq(["      x       y"])
    expect(rows(described_class.new(error: "a\tb\nc\td"), width: 21, height: 2)).to eq(["      a       b", "      c       d"])
    expect(rows(described_class.new(error: "boom", help: "h\tth"), width: 22, height: 2)).to eq(["         boom", "      h       th"])
  end

  # The old code raised ArgumentError (invalid byte sequence in US-ASCII) splitting the text.
  it "draws text read in a C locale or as bytes as UTF-8" do
    read = String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII) # File.read in a C locale
    expect(rows(described_class.new(message: read), width: 6, height: 1)).to eq([" café"])

    failed = described_class.new(error_message: "\xC3\xA9t\xC3\xA9".b, help: read) # ENV, File.binread
    expect(rows(failed, width: 6, height: 2)).to eq(["  été", " café"])
  end

  it "shows help only in the error state" do
    expect(rows(described_class.new(message: "empty", help: "press n"), width: 7, height: 3)).to eq(["", " empty", ""])
  end

  it "centers every line of a multi-line message" do
    expect(rows(described_class.new(message: "No entries\npress n"), width: 10, height: 2)).to eq(["No entries", "  press n"])
  end

  it "mutes messages and help, warns errors, with or without a theme" do
    error = described_class.new(error: "boom", help: "help")
    expect([cell(error, 4, 0, height: 2).fg, cell(error, 4, 1, height: 2).fg]).to eq([:yellow, :dark_gray])
    expect(cell(described_class.new(message: "empty"), 4, 1).fg).to eq(:dark_gray)

    error.app_theme = nord
    expect([cell(error, 4, 0, height: 2).fg, cell(error, 4, 1, height: 2).fg]).to eq([Ratacharm::Theme.style(nord, :warn).fg, Ratacharm::Theme.style(nord, :muted).fg])
  end

  it "handles no keys and no mouse" do
    empty = described_class.new

    expect(empty.handle_key(key_event("enter"))).to be_nil
    expect(empty.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0))).to be_nil
  end

  it "never raises on tiny areas, keeping the first lines that fit" do
    empty = described_class.new(error: "boom", help: "r retries")

    [[0, 0], [1, 1]].each do |width, height|
      expect {
        draw_text(width: 2, height: 2) { |frame, _| empty.draw(frame, RatatuiRuby::Layout::Rect.new(width: width, height: height)) }
      }.not_to raise_error
    end
    expect(rows(empty, width: 4, height: 1)).to eq(["boom"])
  end
end
