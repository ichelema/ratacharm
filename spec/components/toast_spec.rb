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

  Rect = RatatuiRuby::Layout::Rect

  # An open toast over a Button: "t<n> b<n>", bottom left, counts the clicks
  # each one gets. The controllers below say where the two go.
  class OverView < Ratacharm::View
    def panes(area) = {button: button_at, toast: toast.rect(toast_in.call(area))}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: tally), area.with(y: area.bottom - 1, height: 1))
      button.draw(frame, button_at)
      toast.draw(frame, toast_in.call(area))
    end
  end

  class OverController < Charming::Controller
    include Ratacharm::ControllerHelpers

    on_cancel :toast, :dismiss
    on_select :button, :press
    slot(:button) { Ratacharm::Components::Button.new(label: "press") }

    def show = draw(OverView.new(toast: toast, button: button, button_at: button_at, toast_in: method(:toast_in), tally: tally))

    def dismiss = (@dismissed = @dismissed.to_i + 1) && show

    def press(_ = nil) = (@pressed = @pressed.to_i + 1) && show

    private

    def tally = "t#{@dismissed.to_i} b#{@pressed.to_i}"
  end

  # The layout keeps its content 25 columns wide: past a narrower screen.
  module Wide
    class Layout < Ratacharm::Layout
      def content_area(area) = area.with(width: 25)
    end

    class HomeController < OverController
      layout Layout
      slot(:toast) { Ratacharm::Components::Toast.new(message: "saved") }

      private

      def button_at = Rect.new(x: 10, y: 1, width: 6, height: 1)

      def toast_in(area) = area
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end

  # The view gives the toast an area three rows past the bottom edge.
  module Below
    class HomeController < OverController
      slot(:toast) { Ratacharm::Components::Toast.new(message: "saved", anchor: :bottom_right) }

      private

      def button_at = Rect.new(x: 10, y: 4, width: 6, height: 1)

      def toast_in(area) = area.with(height: area.height + 3)
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end

  # The view gives the toast an area that starts five columns left of the screen.
  module Left
    class HomeController < OverController
      slot(:toast) { Ratacharm::Components::Toast.new(message: "saved", anchor: :top_left) }

      private

      def button_at = Rect.new(x: 4, y: 1, width: 6, height: 1)

      def toast_in(area) = area.with(x: -5)
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end

  # The toast is the layout's own slot, in the columns from 20 on, and decides
  # a second pane: the Button has a pane and is drawn only while the toast's
  # box has columns on the screen.
  module Sized
    class Layout < Ratacharm::Layout
      def panes(area) = {toast: (box(area) if shown?(area)), **(shown?(area) ? {button: button_at} : {}), **super}

      def draw(frame, area)
        super
        return unless shown?(area)

        button.draw(frame, button_at)
        toast.draw(frame, side(area))
      end

      private

      def side(area) = area.with(x: 20, width: 10)

      def box(area) = toast.rect(side(area))

      def shown?(area) = box(area).width.positive?

      def button_at = Rect.new(x: 0, y: 4, width: 5, height: 1)
    end

    class TallyView < Ratacharm::View
      def draw(frame, area)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: tally), area.with(y: area.bottom - 1, height: 1))
      end
    end

    class HomeController < OverController
      layout Layout
      slot(:toast) { Ratacharm::Components::Toast.new(message: "saved") }

      def show = draw(TallyView.new(tally: tally))
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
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

    it "anchors to the corners of the area's part at non-negative coordinates, as the draw does" do
      past = RatatuiRuby::Layout::Rect.new(x: -5, y: -1, width: 20, height: 10)

      expect(described_class.new(message: "Saved!", anchor: :top_left).rect(past).to_ary).to eq([0, 0, 10, 3])
      expect(described_class.new(message: "Saved!", anchor: :bottom_right).rect(past).to_ary).to eq([5, 6, 10, 3])
    end

    it "anchors to the corners of the area's part on the screen the controller hands over" do
      past = RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 25, height: 9)
      boxes = %i[top_right bottom_left bottom_right].map do |anchor|
        described_class.new(message: "Saved!", anchor: anchor).tap { |toast| toast.screen_area = area.with(height: 6) }.rect(past).to_ary
      end

      expect(boxes).to eq([[10, 0, 10, 3], [0, 3, 10, 3], [10, 3, 10, 3]])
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

    # The draw gets the frame's visible part: the screen the controller handed
    # over, older than the frame while a resize is on its way, bounds the pane only.
    it "paints at the corner of the frame's visible part, also past the screen the controller handed over" do
      toast.screen_area = area.with(width: 12)

      expect(rows(over_backdrop(toast)).first(3)).to eq(["xxxxxxxxxx╭────────╮", "xxxxxxxxxx│ Saved! │", "xxxxxxxxxx╰────────╯"])
      expect(toast.rect(area).to_ary).to eq([2, 0, 10, 3])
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

    # The old code anchored the pane's box in the whole area and the drawn one
    # in the part on the screen: clicks on the drawn box pressed the Button under it.
    describe "on an area that reaches past the screen" do
      let(:box) { ["╭───────╮", "│ saved │", "╰───────╯"] }

      def clicks(xs, ys) = xs.to_a.product(ys.to_a).map { |x, y| click(x, y) }

      # The box drawn at *xs* x *ys* and the tally, from the last frame.
      def drawn(frames, xs, ys)
        lines = rows(frames.last)
        [lines[ys].map { |line| line[xs] }, lines.last[/t\d+ b\d+/]]
      end

      it "is dismissed by a click on every drawn cell under a layout wider than the screen, by none beside it" do
        app = ToastSpec::Wide::Application
        on_box = run_app(app.new, resize(20, 6), clicks(11..19, 0..2), width: 25, height: 6)
        beside = run_app(app.new, resize(20, 6), clicks(10..10, 0..3), clicks(11..19, 3..3), width: 25, height: 6)

        expect(drawn(on_box, 11..19, 0..2)).to eq([box, "t27 b0"])
        expect(drawn(beside, 11..19, 0..2)).to eq([box, "t0 b1"])
      end

      it "is dismissed by a click on every drawn cell of an area past the bottom edge, by none beside it" do
        app = ToastSpec::Below::Application
        on_box = run_app(app.new, clicks(11..19, 3..5), width: 20, height: 6)
        beside = run_app(app.new, clicks(10..10, 2..5), clicks(11..19, 2..2), width: 20, height: 6)

        expect(drawn(on_box, 11..19, 3..5)).to eq([box, "t27 b0"])
        expect(drawn(beside, 11..19, 3..5)).to eq([box, "t0 b1"])
      end

      it "is dismissed by a click on every drawn cell of an area with a negative origin, by none beside it" do
        app = ToastSpec::Left::Application
        on_box = run_app(app.new, clicks(0..8, 0..2), width: 20, height: 6)
        beside = run_app(app.new, clicks(9..9, 0..3), clicks(0..8, 3..3), width: 20, height: 6)

        expect(drawn(on_box, 0..8, 0..2)).to eq([box, "t27 b0"])
        expect(drawn(beside, 0..8, 0..2)).to eq([box, "t0 b1"])
      end

      # The layout's probe read the panes with the screen of the previous draw:
      # after the resize the layout drew a Button it had got no assign for (NameError).
      it "sizes a layout's own toast pane on the current screen right after a resize" do
        frames = run_app(ToastSpec::Sized::Application.new, resize(25, 6), click(21, 1), click(0, 4), width: 20, height: 6)

        expect(rows(frames.first)).to all(satisfy { |row| !row.include?("press") })
        expect(drawn(frames, 20..24, 0..2)).to eq([["╭───╮", "│ s │", "╰───╯"], "t1 b1"])
        expect(rows(frames.last)[4]).to start_with("press")
      end
    end
  end
end
