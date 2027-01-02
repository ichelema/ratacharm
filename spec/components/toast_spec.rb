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

  # Where the focus goes when the focused pane leaves: a List (rows 1-3, ctrl+l
  # hides it), an extra Button (row 7, a Tab stop before the TextInput), a
  # TextInput (row 5), a confirm Button (row 6) shown by ctrl+o, ctrl+x, ctrl+y
  # or ctrl+z, and a Toast at the top right (ctrl+s). Enter logs "picked=<item>"
  # on the List, "submitted=<text>" on the TextInput, "more" on the extra Button.
  module Focus
    class ShowView < Ratacharm::View
      def panes(area)
        {list: (Rect.new(x: 0, y: 1, width: 20, height: 3) unless hide_list), extra: (Rect.new(x: 0, y: 7, width: 10, height: 1) if extra_shown),
         input: (Rect.new(x: 0, y: 5, width: 20, height: 1) unless hide_input),
         confirm: (Rect.new(x: 0, y: 6, width: 10, height: 1) if confirm_shown), toast: (toast.rect(area) if notice),
         format: (Rect.new(x: 12, y: 6, width: 8, height: 1) if format_shown)}
      end

      def draw(frame, area)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 0, width: 30, height: 1))
        panes(area).except(:toast, :format).each { |slot, rect| send(slot).draw(frame, rect) if rect }
        toast.draw(frame, area) if notice
      end
    end

    class Base < Charming::Controller
      include Ratacharm::ControllerHelpers

      key "ctrl+s", :save
      key "ctrl+k", :arm_expiry
      key "ctrl+d", :open_modal
      key "ctrl+l", :hide_list
      key "ctrl+f", :toast_for_format
      key "ctrl+e", :toast_for_extra
      key "ctrl+r", :list_for_toast
      # What a confirm brings with it when it leaves: nothing, a new Tab stop,
      # a Toast, or it takes the TextInput away too.
      {"ctrl+o" => nil, "ctrl+x" => :extra, "ctrl+y" => :toast, "ctrl+z" => :hide_input}.each do |chord, after|
        key chord, :"ask_#{after || :plain}"
        define_method(:"ask_#{after || :plain}") { ask(after) }
      end
      timer :expiry, every: Float::EPSILON, action: :expire, autostart: false
      on_select :list, :picked
      on_submit :input, :submitted
      on_select :confirm, :confirmed
      on_select :extra, :more
      on_cancel :toast, :dismiss
      on_cancel :modal, :close_modal

      slot(:list) { Ratacharm::Components::List.new(items: %w[alpha beta gamma]) }
      slot(:input) { Ratacharm::Components::TextInput.new }
      slot(:confirm) { Ratacharm::Components::Button.new(label: "[ OK ]") }
      slot(:extra) { Ratacharm::Components::Button.new(label: "[ more ]") }
      slot(:modal) { Ratacharm::Components::Modal.new(message: "Sure?") }

      def show
        draw ShowView.new(list: list, input: input, confirm: confirm, extra: extra, toast: toast, notice: @notice,
          confirm_shown: @confirm, extra_shown: @extra, hide_input: @hide_input, hide_list: @hide_list, format_shown: @format, log: @log)
      end

      def save
        @notice = true
        show
      end

      def arm_expiry = start_timer(:expiry)

      def expire
        stop_timer(:expiry)
        dismiss
      end

      def dismiss
        @notice = false
        show
      end

      # The Toast's timer runs out while a Modal holds the keys.
      def open_modal
        focus.push_scope([:modal], origin: :modal)
        arm_expiry
        show
      end

      def close_modal
        focus.pop_scope
        show
      end

      def ask(after)
        @confirm = true
        @after = after
        show
      end

      def confirmed(_ = nil)
        @confirm = false
        @extra = true if @after == :extra
        @notice = true if @after == :toast
        @hide_input = true if @after == :hide_input
        show
      end

      def toast_for_extra
        @notice = false
        @extra = true
        show
      end

      def list_for_toast
        @hide_list = true
        @notice = true
        show
      end

      def toast_for_format
        @notice = false
        @format = true
        show
      end

      def hide_list
        @hide_list = true
        show
      end

      def more(_ = nil)
        @log = "more"
        show
      end

      def picked(item)
        @log = "picked=#{item}"
        show
      end

      def submitted(text)
        @log = "submitted=#{text}"
        show
      end
    end

    class HomeController < Base
      slot(:toast) { Ratacharm::Components::Toast.new(message: "Saved!") }
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end

    # An explicit focus_ring with :format, a pane with no slot nor method of
    # the app: Charming would call Kernel#format for its component.
    module ExplicitRing
      class HomeController < Base
        focus_ring :list, :extra, :input, :confirm, :toast, :format
        slot(:toast) { Ratacharm::Components::Toast.new(message: "Saved!") }
      end

      class Application < Charming::Application
        routes { root "home#show" }
      end
    end

    # The Toast from a method of the controller, not a declared slot.
    module ByMethod
      class HomeController < Base
        def toast = @toast_component ||= Ratacharm::Components::Toast.new(message: "Saved!")
      end

      class Application < Charming::Application
        routes { root "home#show" }
      end
    end
  end
end

module ToastSpec
  # A queue of notices on one slot (ICH-767): dismissing the first one leaves
  # the Toast on the screen with the next.
  module Queue
    class ShowView < Ratacharm::View
      def panes(area)
        panes = {list: Rect.new(x: 0, y: 2, width: 20, height: 3)}
        panes[:input] = Rect.new(x: 0, y: 6, width: flat ? 0 : 20, height: low ? 0 : 1) unless hidden
        panes[:toast] = toast.rect(area) if notice # the Tab stop after the TextInput
        panes[:lang] = Rect.new(x: 0, y: 7, width: 20, height: 1)
        panes[:color] = Rect.new(x: 0, y: 8, width: 20, height: color.height)
        panes[:extra] = Rect.new(x: 24, y: 6, width: 10, height: 1) if extra_shown
        panes
      end

      def draw(frame, area)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 0, width: 24, height: 1))
        list.draw(frame, panes(area)[:list])
        toast.draw(frame, area) if notice
      end
    end

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      key "ctrl+s", :notify
      key "ctrl+k", :arm_expiry
      key "ctrl+d", :open_modal
      key "ctrl+l", :hide_input
      key "ctrl+f", :flatten_input
      key "ctrl+o", :lower_input
      key "ctrl+e", :keep_notices
      key "ctrl+r", :fail_next
      key "ctrl+x", :add_extra
      key "ctrl+g", :disable_input
      timer :expiry, every: Float::EPSILON, action: :expire, autostart: false
      on_select :list, :picked
      on_submit :input, :submitted
      on_submit :lang, :submitted
      on_cancel :lang, :show
      on_select :color, :picked
      on_cancel :toast, :dismiss
      on_cancel :modal, :close_modal

      slot(:list) { Ratacharm::Components::List.new(items: %w[alpha beta]) }
      slot(:input) { Ratacharm::Components::TextInput.new }
      slot(:lang) { Ratacharm::Components::Autocomplete.new(suggestions: %w[ruby rust]) }
      slot(:color) { Ratacharm::Components::Select.new(options: %w[red green]) }
      slot(:extra) { Ratacharm::Components::Button.new(label: "[ more ]") }
      slot(:modal) { Ratacharm::Components::Modal.new(message: "Sure?") }
      slot(:toast) { Ratacharm::Components::Toast.new(message: -> { @notices&.first }) }

      def show
        draw ShowView.new(list: list, input: input, color: color, toast: toast, notice: @notices&.any?,
          hidden: @hidden, flat: @flat, low: @low, extra_shown: @extra, log: @log)
      end

      def notify = (@notices = %w[first second]) && show

      def arm_expiry = start_timer(:expiry)

      def expire
        stop_timer(:expiry)
        @notices.shift
        show
      end

      def dismiss
        raise "dismiss failed" if @fail

        @notices.shift unless @keep
        @extra = true if @extra_next
        input.define_singleton_method(:focusable?) { false } if @disable
        show
      end

      def open_modal
        focus.push_scope([:modal], origin: :modal)
        show
      end

      def close_modal
        focus.pop_scope
        show
      end

      def hide_input = (@hidden = true) && show

      def flatten_input = (@flat = true) && show

      def lower_input = (@low = true) && show

      def keep_notices = (@keep = true) && show

      def fail_next = (@fail = true) && show

      def add_extra = (@extra_next = true) && show

      def disable_input = (@disable = true) && show

      def picked(item) = (@log = "picked=#{item}") && show

      def submitted(value) = (@log = "submitted=#{value}") && show
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end
end

module ToastSpec
  # Two Toasts on slots of their own: the first one leaves, and the second
  # one's on_cancel brings it back.
  module Pair
    class ShowView < Ratacharm::View
      def panes(area)
        panes = {second: second.rect(area)}
        panes[:first] = first.rect(area) unless gone
        panes
      end

      def draw(frame, area)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "closed: #{log}"), Rect.new(x: 0, y: 8, width: 30, height: 1))
      end
    end

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      key "ctrl+l", :drop_first
      on_cancel :first, :close_first
      on_cancel :second, :close_second
      slot(:first) { Ratacharm::Components::Toast.new(message: "a", anchor: :top_left) }
      slot(:second) { Ratacharm::Components::Toast.new(message: "b") }

      def show = draw(ShowView.new(first: first, second: second, gone: @gone, log: @log))

      def drop_first = (@gone = true) && show

      def close_first = (@log = "a") && show

      def close_second
        @gone = false
        @log = "b"
        show
      end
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

    # ratatui read the codes as text: the box measured and drew "[38;2;255;0;0mSaved![0m".
    it "measures an ANSI-styled message on its visible text, keeping the message's codes" do
      colored = described_class.new(message: Charming::UI::Style.new(foreground: "#ff0000").render("Saved!"))

      expect(colored.message).to eq("\e[38;2;255;0;0mSaved!\e[0m")
      expect(colored.rect(area).to_ary).to eq(toast.rect(area).to_ary)
    end

    it "drops empty lines at the end, as a terminal's last newline" do
      heights = ["Saved!\n", "\e[31mSaved!\n\e[0m", "Saved!\r\n\r\n"].map { |message| described_class.new(message: message).rect(area).height }

      expect(heights).to eq([3, 3, 3])
    end

    # tput sgr0 adds a shift-in to its reset in tmux and screen: the box had an empty row for it.
    it "drops a line at the end that draws nothing, and keeps one of spaces" do
      heights = ["\e[31mSaved!\n\e[m\x0f", "Saved!\n\u200B", "Saved!\n\x0f\n\n", "Saved!\n ", "Saved!\n\t", "Saved!\n\x0f\n."].map do |message|
        described_class.new(message: message).rect(area).height
      end

      expect(heights).to eq([3, 3, 3, 4, 4, 5])
    end

    it "keeps an empty line in the middle" do
      expect(described_class.new(message: "a\n\nb").rect(area).to_ary).to eq([15, 0, 5, 5])
    end

    # A message of escapes only leaves no line, as an empty message did.
    it "hugs the empty box for an empty message or one of escapes only" do
      expect(described_class.new(message: "").rect(area).to_ary).to eq([16, 0, 4, 2])
      expect(["\e[31m", "\e[31m\e[0m", "\e[m\x0f"].map { |message| described_class.new(message: message).rect(area).to_ary }).to all(eq([16, 0, 4, 2]))
    end

    it "is clipped to the area" do
      expect(described_class.new(message: "a long message").rect(RatatuiRuby::Layout::Rect.new(width: 8, height: 2)).to_ary).to eq([0, 0, 8, 2])
      expect(toast.rect(RatatuiRuby::Layout::Rect.new).to_ary).to eq([0, 0, 0, 0])
    end

    # ratatui drops "\t", and Text.width counts it and every control character as one column.
    it "measures the box on the text with its tabs expanded and its control characters left out" do
      expect(described_class.new(message: "a\tb").rect(area).width).to eq(13)
      expect(described_class.new(message: "ab\t").rect(area).width).to eq(12) # the final tab keeps its spaces
      expect(described_class.new(message: "ab\r\ncd").rect(area).width).to eq(6)
      expect(described_class.new(message: "a\tb\r\nc").rect(area).width).to eq(described_class.new(message: "a\tb\nc").rect(area).width)
      expect(described_class.new(message: "a\tb").message).to eq("a\tb")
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

    it "draws a tab as spaces to the next 8-column stop on every line" do
      expect(rows(over_backdrop(described_class.new(message: "a\tb")))).to eq([
        "xxxxxxx╭───────────╮",
        "xxxxxxx│ a       b │",
        "xxxxxxx╰───────────╯",
        "xxxxxxxxxxxxxxxxxxxx"
      ])

      two = described_class.new(message: "abc\nx\ty")
      expect(rows(over_backdrop(two, height: 5))).to eq([
        "xxxxxxx╭───────────╮",
        "xxxxxxx│ abc       │",
        "xxxxxxx│ x       y │",
        "xxxxxxx╰───────────╯",
        "xxxxxxxxxxxxxxxxxxxx"
      ])
    end

    # ratatui drew the codes as text inside the box.
    it "draws an ANSI-styled message clean in its colors, the border keeping the kind's" do
      colored = described_class.new(message: Charming::UI::Style.new(foreground: "#ff0000").render("Saved!"), kind: :success)

      expect(rows(over_backdrop(colored))).to eq(rows(over_backdrop(described_class.new(message: "Saved!", kind: :success))))
      expect((12..17).map { |x| cell(colored, x, 1).fg }).to eq(["#ff0000"] * 6)
      expect([cell(colored, 10, 0).fg, cell(colored, 11, 1).fg]).to eq([:green, nil])
    end

    it "carries a color open across a newline to the next line" do
      two = described_class.new(message: "\e[31mSaved\nsoon")

      expect(rows(over_backdrop(two, height: 5))).to eq([
        "xxxxxxxxxxx╭───────╮",
        "xxxxxxxxxxx│ Saved │",
        "xxxxxxxxxxx│ soon  │",
        "xxxxxxxxxxx╰───────╯",
        "xxxxxxxxxxxxxxxxxxxx"
      ])
      expect([cell(two, 13, 1, height: 5).fg, cell(two, 13, 2, height: 5).fg]).to eq([:red, :red])
    end

    it "draws the empty box for an empty message or one of escapes only" do
      empty = screen_text(described_class.new(message: ""), width: 8, height: 3)

      expect(empty).to eq("    ╭──╮\n    ╰──╯\n        \n")
      expect(["\e[31m", "\e[31m\e[0m", "\e[m\x0f"].map { |message| screen_text(described_class.new(message: message), width: 8, height: 3) }).to all(eq(empty))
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
    [0, 1, 2].each do |button|
      expect(toast.handle_mouse(Charming::Events::MouseEvent.new(button: button, x: 3, y: 1))).to eq(result.cancelled)
    end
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

    # The focused pane leaves: the focus went to the first pane, the List, so
    # "j" moved it and enter picked "beta" instead of typing in the TextInput.
    describe "when the focused pane leaves" do
      # Tab to the TextInput, "ab", the *events*, then "j" and enter.
      def typed_after(*events, app: ToastSpec::Focus::Application)
        run_app(app.new, keystroke("tab"), *type("ab"), *events, *type("j"), keystroke("enter"),
          width: 40, height: 10).last
      end

      {"a click on the Toast" => -> { [keystroke("ctrl+s"), click(35, 1), release(35, 1)] },
       "escape on the Toast reached with Tab" => -> { [keystroke("ctrl+s"), keystroke("tab"), keystroke("escape")] },
       "the Toast's timer, while it has the focus" => -> { [keystroke("ctrl+s"), keystroke("tab"), keystroke("ctrl+k")] },
       # The Modal swallows the "x" typed after the timer, until escape closes it.
       "the Toast's timer, while a Modal holds the keys" =>
         -> { [keystroke("ctrl+s"), keystroke("tab"), keystroke("ctrl+d"), keystroke("x"), keystroke("escape")] },
       "two clicks on the Toast in a row" => -> { [keystroke("ctrl+s"), click(35, 1), release(35, 1), keystroke("ctrl+s"), click(35, 1), release(35, 1)] },
       "a confirm Button pressed with enter" => -> { [keystroke("ctrl+o"), keystroke("tab"), keystroke("enter")] },
       "a confirm Button clicked" => -> { [keystroke("ctrl+o"), click(2, 6), release(2, 6)] },
       # No release in between: the second click is the very next dispatch.
       "a click on the Toast, then one on a confirm Button shown before it" =>
         -> { [keystroke("ctrl+o"), keystroke("ctrl+s"), click(35, 1), click(2, 6), release(2, 6)] },
       "a confirm Button that shows a Toast" => -> { [keystroke("ctrl+y"), keystroke("tab"), keystroke("enter")] }}.each do |what, events|
        it "gives the focus back to the pane that had it before, after #{what}" do
          expect(typed_after(*instance_exec(&events))).to include("log: submitted=abj").and(satisfy { |frame| !frame.include?("picked") })
        end
      end

      {"a new Tab stop comes with the same draw" => "ctrl+x", "the pane that had the focus before leaves too" => "ctrl+z"}.each do |what, chord|
        it "keeps Charming's rule, the first pane, when #{what}" do
          expect(typed_after(keystroke(chord), keystroke("tab"), keystroke("enter"))).to include("log: picked=beta")
        end
      end

      # The Toast from a method is not in Charming's memo of declared slots:
      # it counted as a new Tab stop, so the List got the focus.
      it "gives the focus back after a confirm Button that shows a Toast from a method" do
        frames = typed_after(keystroke("ctrl+y"), keystroke("tab"), keystroke("enter"), app: ToastSpec::Focus::ByMethod::Application)

        expect(frames).to include("log: submitted=abj").and include("Saved!")
      end

      # The check for new Tab stops resolved :format as a component: Kernel#format
      # raised ArgumentError. A focus_ring entry with no component is a new Tab stop.
      it "keeps Charming's rule when a focus_ring entry with no component comes with the same draw" do
        frames = typed_after(keystroke("ctrl+s"), keystroke("tab"), keystroke("ctrl+f"), app: ToastSpec::Focus::ExplicitRing::Application)

        expect(frames).to include("log: picked=beta")
      end

      # The Toast left with a new Tab stop, so the List got the focus; then the
      # List leaves as the Toast comes back. The Toast was off the screen in
      # between, so it is no pane that stayed: the first pane, the extra Button.
      it "gives the focus to no pane that came back with the same draw" do
        frames = typed_after(keystroke("ctrl+s"), keystroke("tab"), keystroke("ctrl+e"), keystroke("ctrl+r"))

        expect(frames).to include("log: more").and include("Saved!")
      end

      # The confirm Button left with a new Tab stop, so the List got the focus.
      # The pane before the List is the confirm Button, gone: the first pane.
      # The memory kept the TextInput, from before the confirm Button.
      it "remembers the pane Charming's rule left, not the one before it" do
        frames = typed_after(keystroke("ctrl+x"), keystroke("tab"), keystroke("enter"), keystroke("ctrl+l"))

        expect(frames).to include("log: more").and(satisfy { |frame| !frame.include?("submitted") })
      end
    end
  end

  describe "when the dismissed Toast stays with the next notice" do
    # The List has the focus; Tab moves to the TextInput, "ab", the notices,
    # then the *events*.
    def queued(*events)
      run_app(ToastSpec::Queue::Application.new, keystroke("tab"), *type("ab"), keystroke("ctrl+s"), *events,
        width: 40, height: 12).last
    end

    # The Toast is the Tab stop after the TextInput.
    def to_toast = [keystroke("tab")]

    def typed = [*type("j"), keystroke("enter")]

    {"a click on it" => -> { [click(35, 1), release(35, 1)] },
     "escape on it" => -> { [*to_toast, keystroke("escape")] },
     "escape while the app keeps the notice" => -> { [keystroke("ctrl+e"), *to_toast, keystroke("escape")] }}.each do |what, events|
      it "gives the focus back to the pane that had it before, after #{what}" do
        expect(queued(*instance_exec(&events), *typed)).to include("log: submitted=abj")
      end
    end

    it "shows the next notice" do
      expect(queued(click(35, 1), release(35, 1))).to include("second")
    end

    {"a timer changes the notice" => -> { [*to_toast, keystroke("ctrl+k")] },
     "escape closes a Modal" => -> { [*to_toast, keystroke("ctrl+d"), keystroke("escape")] },
     "a new Tab stop comes with the same draw" => -> { [keystroke("ctrl+x"), *to_toast, keystroke("escape")] },
     "the pane of before has no cell left" => -> { [*to_toast, keystroke("ctrl+f"), keystroke("escape")] },
     "the pane of before has no row left" => -> { [*to_toast, keystroke("ctrl+o"), keystroke("escape")] },
     "the pane of before is gone" => -> { [*to_toast, keystroke("ctrl+l"), keystroke("escape")] },
     "the pane of before is no Tab stop any more" => -> { [*to_toast, keystroke("ctrl+g"), keystroke("escape")] },
     "Tab comes back to the next notice" => -> { [*to_toast, keystroke("escape"), keystroke("tab")] },
     # The failed dispatch commits nothing; "x" closes the error screen.
     "on_cancel raises" => -> { [keystroke("ctrl+r"), *to_toast, keystroke("escape"), keystroke("x")] }}.each do |what, events|
      it "leaves the focus on the Toast when #{what}" do
        frame = queued(*instance_exec(&events), *typed)

        expect(frame).to include("log: ").and(satisfy { |text| !text.match?(/submitted|picked/) })
      end
    end

    it "does not go back to the dismissed Toast when the pane it returned to leaves" do
      expect(queued(click(35, 1), release(35, 1), keystroke("ctrl+l"), *typed)).to include("log: picked=beta")
    end

    it "does not go back to a Toast that comes back with the same draw" do
      frames = run_app(ToastSpec::Pair::Application.new, keystroke("tab"), keystroke("ctrl+l"), keystroke("escape"), keystroke("escape"),
        width: 40, height: 10)

      expect(frames.last).to include("closed: b")
      expect(frames.join).not_to include("closed: a")
    end

    it "keeps the focus on an Autocomplete that answers escape" do
      expect(queued(keystroke("tab"), keystroke("tab"), keystroke("escape"), *type("ru"), keystroke("enter"))).to include("log: submitted=ruby")
    end

    it "keeps the focus on a Select that escape closes" do
      expect(queued(*[keystroke("tab")] * 3, keystroke("enter"), keystroke("escape"), keystroke("enter"), keystroke("enter")))
        .to include("log: picked=red")
    end

    it "leaves a controller without ControllerHelpers alone" do
      plain = Class.new(Charming::Controller) do
        on_cancel :help, :closed
        slot(:help) { Ratacharm::Components::HelpOverlay.new(bindings: {}) }
        focus_ring :help

        def closed = render("closed")
      end

      expect(press(build_controller(plain), "escape")).to render_text("closed")
    end
  end
end
