# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/toast"

module ToastSpec
  # A log line under a top-right toast: "s" shows it, a click on it or escape
  # dismisses it.
  class ShowView < Ratacharm::View
    def panes(area) = notice ? {toast: toast.rect(area)} : {}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), area)
      toast.draw(frame, area) if notice
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    key "s", :save
    on_cancel :toast, :dismiss
    slot(:toast) { Ratacharm::Components::Toast.new(message: -> { @notice }, kind: :success) }

    def show = draw(ShowView.new(toast: toast, notice: @notice, log: @log))

    def save
      @notice = "Saved!"
      show
    end

    def dismiss
      @notice = nil
      @log = "dismissed"
      show
    end
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::Toast do
  let(:result) { Charming::Components::Result }
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }
  let(:area) { RatatuiRuby::Layout::Rect.new(width: 20, height: 10) }
  let(:toast) { described_class.new(message: "Saved!") }

  def rows(text) = text.lines.map(&:chomp)

  # Draws the toast over a red "x" backdrop, the way views draw it: last, on the full area.
  def over_backdrop(toast, width: 20, height: 4)
    backdrop = RatatuiRuby::Widgets::Paragraph.new(text: (["x" * width] * height).join("\n"), style: {bg: :red})
    draw_text(width: width, height: height) do |frame, area|
      frame.render_widget(backdrop, area)
      toast.draw(frame, area)
    end
  end

  # One cell of the toast drawn over a red backdrop (see over_backdrop).
  def cell(toast, x, y, width: 20, height: 4)
    headless(width, height) do
      RatatuiRuby.draw do |frame|
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "", style: {bg: :red}), frame.area)
        toast.draw(Ratacharm::ClippedFrame.new(frame), frame.area)
      end
      RatatuiRuby.get_cell_at(x, y)
    end
  end

  describe "#rect" do
    it "hugs the message plus border and padding at the anchored corner" do
      boxes = %i[top_right top_left bottom_right bottom_left].map do |anchor|
        described_class.new(message: "Saved!", anchor: anchor).rect(area).to_ary
      end

      expect(boxes).to eq([[10, 0, 10, 3], [0, 0, 10, 3], [10, 7, 10, 3], [0, 7, 10, 3]])
    end

    it "anchors to the corners of an offset area" do
      offset = RatatuiRuby::Layout::Rect.new(x: 2, y: 1, width: 20, height: 10)

      expect(toast.rect(offset).to_ary).to eq([12, 1, 10, 3])
      expect(described_class.new(message: "Saved!", anchor: :bottom_left).rect(offset).to_ary).to eq([2, 8, 10, 3])
    end

    it "sizes to the widest line of a multi-line message, or to the fixed text width" do
      expect(described_class.new(message: "Saved!\n3 files written").rect(area).to_ary).to eq([1, 0, 19, 4])
      expect(described_class.new(message: "hi", width: 12).rect(area).to_ary).to eq([4, 0, 16, 3])
    end

    it "is clipped to the area" do
      expect(described_class.new(message: "a long message").rect(RatatuiRuby::Layout::Rect.new(width: 8, height: 2)).to_ary).to eq([0, 0, 8, 2])
      expect(toast.rect(RatatuiRuby::Layout::Rect.new).to_ary).to eq([0, 0, 0, 0])
    end
  end

  describe "drawing" do
    it "frames the padded message over a cleared backdrop" do
      expect(rows(over_backdrop(toast))).to eq([
        "xxxxxxxxxx╭────────╮",
        "xxxxxxxxxx│ Saved! │",
        "xxxxxxxxxx╰────────╯",
        "xxxxxxxxxxxxxxxxxxxx"
      ])
      expect([cell(toast, 9, 1).bg, cell(toast, 13, 1).bg]).to eq([:red, nil])
    end

    it "clips lines longer than a fixed text width" do
      expect(rows(over_backdrop(described_class.new(message: "a long message", width: 4), width: 8, height: 3))).to eq([
        "╭──────╮",
        "│ a lo │",
        "╰──────╯"
      ])
    end

    # The old code raised ArgumentError (invalid byte sequence in US-ASCII) measuring the box.
    it "draws a message read in a C locale or as bytes as UTF-8" do
      read = described_class.new(message: String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII)) # File.read in a C locale
      expect(rows(over_backdrop(read, width: 8, height: 3))).to eq(["╭──────╮", "│ café │", "╰──────╯"])

      bytes = described_class.new(message: -> { "\xC3\xA9t\xC3\xA9".b }) # ENV, File.binread
      expect(rows(over_backdrop(bytes, width: 7, height: 3))).to eq(["╭─────╮", "│ été │", "╰─────╯"])
    end

    it "colors the border by kind, info for unknown kinds" do
      colors = %i[info success warn error bogus].map { |kind| cell(described_class.new(message: "hi", kind: kind), 14, 0).fg }

      expect(colors).to eq(%i[cyan green yellow red cyan])
      expect(described_class.new(message: "hi", kind: :bogus).kind).to eq(:info)
    end

    it "uses the theme's token for the kind when there is one, and its text style inside" do
      info = described_class.new(message: "hi", theme: nord)
      success = described_class.new(message: "hi", kind: :success, theme: nord)

      expect(cell(info, 14, 0).fg).to eq(Ratacharm::Theme.style(nord, :info).fg)
      expect(cell(success, 14, 0).fg).to eq(:green)
      expect(cell(info, 16, 1).bg).to eq(Ratacharm::Theme.style(nord, :text).bg)
    end

    it "takes the focus style on the border while focused" do
      toast.focused = true
      border = cell(toast, 10, 0)
      expect([border.fg, border.modifiers]).to eq([:yellow, [:bold]])

      toast.app_theme = nord
      expect(cell(toast, 10, 0).fg).to eq(Ratacharm::Theme.style(nord, :title).fg)
    end
  end

  it "re-reads a callable message and reuses the slot through message= and kind=" do
    notice = "one"
    live = described_class.new(message: -> { notice })
    notice = "two"
    expect([live.message, live.rect(area).width]).to eq(["two", 7])

    live.message = "Failed"
    live.kind = :error
    expect(rows(over_backdrop(live)).first(2)).to eq(["xxxxxxxxxx╭────────╮", "xxxxxxxxxx│ Failed │"])
    expect(cell(live, 10, 0).fg).to eq(:red)
  end

  it "rejects an unknown anchor" do
    expect { described_class.new(message: "hi", anchor: :center) }.to raise_error(ArgumentError, /anchor/)
  end

  it "dismisses on a click or escape and ignores everything else" do
    expect(toast.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 3, y: 1))).to eq(result.cancelled)
    expect(toast.handle_key(key_event("escape"))).to eq(result.cancelled)

    expect(toast.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 3, y: 1, release: true))).to be_nil
    expect(toast.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 3, y: 1, motion: true))).to be_nil
    expect(toast.handle_mouse(Charming::Events::MouseEvent.new(button: 65, x: 3, y: 1))).to be_nil
    expect(toast.handle_key(key_event("enter"))).to be_nil
  end

  it "never raises on tiny areas" do
    [[0, 0], [1, 1]].each do |width, height|
      expect {
        draw_text(width: 2, height: 2) { |frame, _| toast.draw(frame, RatatuiRuby::Layout::Rect.new(width: width, height: height)) }
      }.not_to raise_error
    end
    expect(screen_text(toast, width: 1, height: 1)).to eq("╭\n")
  end

  describe "end to end" do
    let(:app) { ToastSpec::Application.new }

    it "is dismissed by a click on the box" do
      frames = run_app(app, keystroke("s"), click(25, 1), release(25, 1), width: 30, height: 4)

      expect(rows(frames[1]).first(3).map { |row| row[20..] }).to eq(["╭────────╮", "│ Saved! │", "╰────────╯"])
      expect(frames.last).to include("log: dismissed").and(satisfy { |frame| !frame.include?("Saved!") })
    end

    it "is dismissed by escape while it has focus" do
      frames = run_app(app, keystroke("s"), keystroke("escape"), width: 30, height: 4)

      expect(frames.last).to include("log: dismissed")
    end

    it "lets clicks outside the box through" do
      frames = run_app(app, keystroke("s"), click(5, 3), release(5, 3), width: 30, height: 4)

      expect(frames.last).to include("Saved!").and(satisfy { |frame| !frame.include?("dismissed") })
    end
  end
end
