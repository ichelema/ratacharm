# frozen_string_literal: true

require "spec_helper"

# examples/widgets in miniature: a counter Button and a confirm Modal opened
# with "d" (reset → on_submit, keep → on_cancel); "q" quits from anywhere, as
# in a generated app.
module ModalSpec
  Rect = RatatuiRuby::Layout::Rect

  class ShowView < Ratacharm::View
    def panes(_area) = {button: Rect.new(x: 2, y: 1, width: 10, height: 1)}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "count=#{count} log: #{log}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      button.draw(frame, panes(area)[:button])
      confirm&.draw(frame, area)
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    focus_ring :button
    key "q", :quit, scope: :global
    key "d", :ask
    on_select :button, :bump
    on_submit :confirm, :reset
    on_cancel :confirm, :keep
    slot(:button) { Ratacharm::Components::Button.new(label: "[ bump ]") }
    slot(:confirm) { Ratacharm::Components::Modal.new(message: -> { "Reset #{@count}?" }) }

    def show
      @count ||= 0
      @log ||= []
      draw ShowView.new(button: button, count: @count, log: @log.join(","), confirm: (confirm if @open))
    end

    def bump(_ = nil) = (@count += 1) && show

    def ask
      @open = true
      focus.push_scope([:confirm], origin: :modal)
      show
    end

    def reset(_value)
      @count = 0
      close("reset")
    end

    def keep = close("keep")

    private

    def close(word)
      @log << word
      @open = false
      focus.pop_scope
      show
    end
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end

  # A Modal open from boot on a message taller than ratatui's u16 scroll.
  module Huge
    MESSAGE = (1..70_000).map { |n| "file #{n}" }.join("\n").freeze

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      slot(:confirm) { Ratacharm::Components::Modal.new(message: MESSAGE) }

      def show
        focus.push_scope([:confirm], origin: :modal) unless @open
        @open = true
        draw confirm
      end
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end
end

RSpec.describe Ratacharm::Components::Modal do
  let(:result) { Charming::Components::Result }
  let(:modal) { described_class.new(message: "Sure?") }
  let(:files) { described_class.new(message: (1..12).map { |n| "file #{n}" }.join("\n")) }

  def mouse_event(button, **flags) = Charming::Events::MouseEvent.new(button: button, x: 1, y: 1, **flags)

  def rows(text) = text.lines.map(&:rstrip)

  # The message rows the box shows (blank rows and the help line left out).
  def shown(component, width: 50, height: 10)
    rows(screen_text(component, width: width, height: height)).filter_map { |row| row[/│\s*(file \d+)\s*│/, 1] }
  end

  describe "keys" do
    it "submits on y, Y and enter, cancels on n, N and escape, and swallows the rest" do
      %w[y Y enter].each { |key| expect(modal.handle_key(key_event(key))).to eq(result.submitted(true)) }
      %w[n N escape].each { |key| expect(modal.handle_key(key_event(key))).to eq(result.cancelled) }
      %w[q space tab ctrl+y alt+n].each { |key| expect(modal.handle_key(key_event(key))).to eq(result.handled) }
    end

    it "scrolls a message taller than the box, and starts at the top again after closing" do
      expect(shown(files)).to eq(["file 1", "file 2", "file 3", "file 4"])

      3.times { files.handle_key(key_event("down")) }
      files.handle_key(key_event("up"))
      expect(shown(files)).to eq(["file 3", "file 4", "file 5", "file 6"])
      files.handle_key(key_event("page_down"))
      expect(shown(files).first).to eq("file 7")
      files.handle_key(key_event("end"))
      expect(shown(files)).to eq(["file 9", "file 10", "file 11", "file 12"])
      expect(files.handle_key(key_event("down"))).to eq(result.handled)
      expect(shown(files).last).to eq("file 12")
      files.handle_key(key_event("page_up"))
      expect(shown(files).first).to eq("file 5")
      files.handle_key(key_event("home"))
      expect(shown(files).first).to eq("file 1")

      files.handle_key(key_event("end"))
      files.handle_key(key_event("n"))
      expect(shown(files).first).to eq("file 1")
    end

    it "keeps the last rows in view when a live message shrinks while scrolled to the end" do
      count = 12
      live = described_class.new(message: -> { (1..count).map { |n| "file #{n}" }.join("\n") })
      shown(live)
      live.handle_key(key_event("end"))
      expect(shown(live).first).to eq("file 9")

      count = 5
      expect(shown(live)).to eq(["file 2", "file 3", "file 4", "file 5"])
    end

    # ratatui takes a Paragraph's scroll as a u16: past 65_535 every draw raised RangeError.
    it "stops a message past 65_535 rows at ratatui's scroll limit, and scrolls back from there" do
      huge = described_class.new(message: ModalSpec::Huge::MESSAGE)
      shown(huge)
      huge.handle_key(key_event("end"))

      screen = rows(screen_text(huge, width: 50, height: 10))
      expect(screen[-3]).to include("y confirms")
      expect(screen.last).to start_with("   ╰")
      expect(shown(huge)).to eq(["file 65536", "file 65537", "file 65538", "file 65539"])
      {"up" => "file 65535", "down" => "file 65536", "page_up" => "file 65532", "page_down" => "file 65536"}.each do |key, first|
        expect(huge.handle_key(key_event(key))).to eq(result.handled)
        expect(shown(huge).first).to eq(first)
      end
    end
  end

  describe "mouse (screen coordinates, as an overlay)" do
    it "swallows every click, scrolls with the wheel, and ignores motion and release" do
      expect(modal.handle_mouse(mouse_event(0))).to eq(result.handled)
      expect(modal.handle_mouse(mouse_event(2))).to eq(result.handled)
      expect(modal.handle_mouse(mouse_event(0, motion: true))).to be_nil
      expect(modal.handle_mouse(mouse_event(3, release: true))).to be_nil

      # From mid-message, so a wheel turned the wrong way cannot hide behind the clamp at the top.
      shown(files)
      4.times { files.handle_key(key_event("down")) }
      expect(shown(files).first).to eq("file 5")
      expect(files.handle_mouse(mouse_event(65))).to eq(result.handled) # scroll_down
      expect(shown(files).first).to eq("file 6")
      2.times { expect(files.handle_mouse(mouse_event(64))).to eq(result.handled) } # scroll_up
      expect(shown(files).first).to eq("file 4")
    end
  end

  describe "drawing" do
    it "keeps the classic look for a one-line message" do
      expect(rows(screen_text(modal, width: 50, height: 9))).to eq([
        "",
        "   ╭Confirm───────────────────────────────────╮",
        "   │                                          │",
        "   │                   Sure?                  │",
        "   │                                          │",
        "   │        y confirms · n/esc cancels        │",
        "   │                                          │",
        "   ╰──────────────────────────────────────────╯",
        ""
      ])
    end

    # ratatui drops "\t".
    it "expands tabs in a message on each line, in the title and in the help" do
      tabbed = described_class.new(message: "abc\nx\ty", title: "A\tB", help: "H\tI")
      screen = rows(screen_text(tabbed, width: 50, height: 12))

      expect(screen[2]).to eq("   ╭A       B#{"─" * 33}╮")
      expect(screen[4]).to eq("   │#{" " * 20}abc#{" " * 19}│")
      expect(screen[5]).to eq("   │#{" " * 17}x       y#{" " * 16}│")
      expect(screen[7]).to eq("   │#{" " * 17}H       I#{" " * 16}│")
    end

    it "counts the tab stops of the title past a line break, which starts no new row there" do
      modal = described_class.new(message: "m", title: "a\nb\tc")

      expect(rows(screen_text(modal, width: 50, height: 7))[0]).to eq("   ╭ab      c#{"─" * 33}╮")
    end

    # The raw line fits in the box's 20 columns: only its expanded text wraps it.
    it "wraps a message after expanding its tabs, growing the box to fit both words" do
      wrapped = described_class.new(message: "aaaaaaaa\tbbbbbbbb", width: 22, help: "ok")
      screen = rows(screen_text(wrapped, width: 50, height: 12))

      expect(screen.count { |row| row.include?("│") }).to eq(6) # two message rows + padding, gap and help
      expect(screen[4]).to eq("#{" " * 14}│      aaaaaaaa      │")
      expect(screen[5]).to eq("#{" " * 14}│      bbbbbbbb      │")
    end

    # ratatui refused such a message (TypeError), title or help; the old code never drew them.
    it "draws a message, title and help read in a C locale or as bytes as UTF-8" do
      read = String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII) # File.read in a C locale
      modal = described_class.new(message: read, title: "\xC3\xA9t\xC3\xA9".b, help: String.new("\xC3\xA7a va", encoding: Encoding::US_ASCII)) # ENV, File.binread

      expect(rows(screen_text(modal, width: 50, height: 9))).to eq([
        "",
        "   ╭été───────────────────────────────────────╮",
        "   │                                          │",
        "   │                   café                   │",
        "   │                                          │",
        "   │                   ça va                  │",
        "   │                                          │",
        "   ╰──────────────────────────────────────────╯",
        ""
      ])
      expect(modal.message).to be(read)
    end

    # ratatui raised TypeError on a Symbol or a number, at every draw.
    it "draws a help of any type via to_s, and ratatui text as it is" do
      {:hint => "hint", 42 => "42", false => "false", RatatuiRuby::Text::Span.new(content: "span") => "span"}.each do |help, text|
        screen = rows(screen_text(described_class.new(message: "Sure?", help: help), width: 50, height: 9))

        expect(screen[5].delete("│ ")).to eq(text)
      end
    end

    it "wraps a long message and grows the box to fit it" do
      long = described_class.new(message: "Delete /home/user/projects/very/long/path/to/the/important/file.txt permanently?")
      screen = rows(screen_text(long, width: 50, height: 12))

      expect(screen.join("\n")).to include("Delete").and include("important/file.txt permanently?").and include("y confirms")
      expect(screen.count { |row| row.include?("│") }).to eq(7) # three message rows + padding, gap and help
    end

    it "fits a multi-line message but never grows past the area, keeping the help visible" do
      three = described_class.new(message: "one\ntwo\nthree")
      expect(screen_text(three, width: 50, height: 12)).to include("three").and include("y confirms")

      screen = rows(screen_text(files, width: 50, height: 10))
      expect(screen.first).to start_with("   ╭Confirm")
      expect(screen.last).to start_with("   ╰")
      expect(screen[-3]).to include("y confirms")
    end

    it "fixes the box height with height:, scrolling the rest" do
      fixed = described_class.new(message: "one\ntwo\nthree", height: 7)
      screen = rows(screen_text(fixed, width: 50, height: 12))

      expect(screen.count { |row| row.include?("│") }).to eq(5)
      expect(screen.join("\n")).to include("one").and include("y confirms").and not_include("two")
      fixed.handle_key(key_event("end"))
      expect(screen_text(fixed, width: 50, height: 12)).to include("three").and not_include("one")
    end

    it "gives a 6-row box no padding, keeping the gap above the help" do
      six = described_class.new(message: "one\ntwo", height: 6)

      expect(rows(screen_text(six, width: 50, height: 8))).to eq([
        "",
        "   ╭Confirm───────────────────────────────────╮",
        "   │                    one                   │",
        "   │                    two                   │",
        "   │                                          │",
        "   │        y confirms · n/esc cancels        │",
        "   ╰──────────────────────────────────────────╯",
        ""
      ])
    end

    it "shows any message via to_s, live callables included" do
      count = 1
      live = described_class.new(message: -> { "now #{count}" })
      count = 2

      expect(live.message).to eq("now 2")
      expect(screen_text(live, width: 50, height: 9)).to include("now 2")
      expect(screen_text(described_class.new(message: 42), width: 50, height: 9)).to include("42")
      expect(screen_text(described_class.new(message: nil), width: 50, height: 9)).to include("y confirms")
    end

    it "never raises on tiny areas, dropping the padding first and the help last" do
      [[0, 0], [1, 1], [3, 2], [10, 3], [44, 4]].each do |width, height|
        expect { draw_text(width: 50, height: 6) { |frame, _| modal.draw(frame, ModalSpec::Rect.new(x: 0, y: 0, width: width, height: height)) } }.not_to raise_error
      end

      expect(rows(screen_text(modal, width: 44, height: 3))[1]).to include("Sure?")
      expect(rows(screen_text(modal, width: 44, height: 4))[1..2].join).to include("Sure?").and include("y confirms")
      text = draw_text(width: 10, height: 3) { |frame, _| modal.draw(frame, ModalSpec::Rect.new(x: 0, y: 1, width: 10, height: 0)) }
      expect(text.strip).to be_empty
    end

    it "paints the box, border, title and help with the theme; mutes the help without one" do
      headless(50, 9) do
        Ratacharm::Renderer.new.render(modal)
        expect(RatatuiRuby.get_cell_at(11, 5).fg).to eq(:dark_gray)
      end

      nord = Charming::UI::Theme.load_builtin("nord")
      modal.app_theme = nord
      headless(50, 9) do
        Ratacharm::Renderer.new.render(modal)
        expect(RatatuiRuby.get_cell_at(3, 1).fg).to eq(Ratacharm::Theme.style(nord, :border).fg)
        expect(RatatuiRuby.get_cell_at(4, 1).fg).to eq(Ratacharm::Theme.style(nord, :title).fg)
        expect(RatatuiRuby.get_cell_at(11, 5).fg).to eq(Ratacharm::Theme.style(nord, :muted).fg)
        expect(RatatuiRuby.get_cell_at(22, 3).bg).to eq(Ratacharm::Theme.style(nord, :modal).bg)
      end
    end
  end

  describe "end to end" do
    let(:app) { ModalSpec::Application.new }

    it "swallows clicks while open: the button under the dialog does not fire" do
      frames = run_app(app, keystroke("d"), click(3, 1), release(3, 1), keystroke("n"), click(3, 1), release(3, 1), width: 50, height: 12)

      expect(frames[1]).to include("Reset 0?")
      expect(frames.last).to include("count=1 log: keep")
    end

    it "confirms with an uppercase Y" do
      frames = run_app(app, keystroke("enter"), keystroke("d"), keystroke("shift+Y"), width: 50, height: 12)

      expect(frames[2]).to include("Reset 1?")
      expect(frames.last).to include("count=0 log: reset").and not_include("y confirms")
    end

    it "takes printable keys ahead of global bindings: q does not quit under the dialog" do
      frames = run_app(app, keystroke("d"), keystroke("q"), keystroke("n"), width: 50, height: 12)

      expect(frames.length).to eq(4)
      expect(frames[2]).to include("Reset 0?")
      expect(frames.last).to include("log: keep").and not_include("Reset 0?")
    end

    it "scrolls to the end of a message past 65_535 rows without Charming's ErrorScreen" do
      frames = run_app(ModalSpec::Huge::Application.new, keystroke("end"), keystroke("up"), width: 50, height: 10)

      expect(frames.join).not_to match(/Error|press any key to continue/)
      expect(frames[1]).to include("file 65536").and include("y confirms")
      expect(frames.last).to include("file 65535")
    end
  end
end

RSpec.describe Ratacharm::Components::Modal, "basics" do
  let(:result) { Charming::Components::Result }
  let(:modal) { described_class.new(message: "Sure?") }

  def key(name) = Charming::Events::KeyEvent.new(key: name)

  it "submits on y/enter, cancels on n/escape, swallows everything else" do
    expect(modal.handle_key(key(:y))).to eq(result.submitted(true))
    expect(modal.handle_key(key(:enter))).to eq(result.submitted(true))
    expect(modal.handle_key(key(:n))).to eq(result.cancelled)
    expect(modal.handle_key(key(:escape))).to eq(result.cancelled)
    expect(modal.handle_key(key(:q))).to eq(result.handled)
  end

  it "supports live callable messages" do
    count = 3
    live = described_class.new(message: -> { "now #{count}" })

    expect(live.message).to eq("now 3")
  end
end
