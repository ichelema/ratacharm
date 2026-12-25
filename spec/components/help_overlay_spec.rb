# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/help_overlay"

# A list screen with an "x" binding and a "?" help overlay drawn over it.
module HelpOverlaySpec
  Rect = RatatuiRuby::Layout::Rect

  class ShowView < Ratacharm::View
    def panes(area) = {list: Rect.new(x: 0, y: 1, width: area.width, height: 2)}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      list.draw(frame, panes(area)[:list])
      help&.draw(frame, area)
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    key "?", :open_help
    key "x", :mark_x
    on_cancel :help, :close_help
    slot(:list) { Ratacharm::Components::List.new(items: %w[alpha beta]) }
    slot(:help) { Ratacharm::Components::HelpOverlay.for_controller(self.class) }

    def show
      @log ||= []
      draw ShowView.new(list: list, log: @log.join(","), help: (help if focus.focused?(:help)))
    end

    def open_help
      focus.push_scope([:help], origin: :modal)
      show
    end

    def close_help
      focus.pop_scope
      show
    end

    def mark_x = (@log << "x") && show
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::HelpOverlay do
  let(:result) { Charming::Components::Result }
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }
  let(:bindings) { {"q" => "Quit", "ctrl+p" => "Command palette", "?" => "Help"} }
  let(:overlay) { described_class.new(bindings: bindings) }

  def rows(text) = text.lines.map(&:rstrip)

  def mouse_event(button, **flags) = Charming::Events::MouseEvent.new(button: button, x: 0, y: 0, **flags)

  # [char, fg, bg, modifiers] of each cell at [x, y], drawn at 50x7.
  def cells(component, *points)
    headless(50, 7) do
      Ratacharm::Renderer.new.render(component)
      points.map { |x, y| RatatuiRuby.get_cell_at(x, y).then { |cell| [cell.char, cell.fg, cell.bg, cell.modifiers] } }
    end
  end

  describe ".for_controller" do
    let(:controller_class) do
      Class.new(Charming::Controller) do
        key "ctrl+p", :open_command_palette
        key "q", :quit
      end
    end

    it "lists the controller's key bindings, action names humanized, like Charming's own overlay" do
      ours = rows(screen_text(described_class.for_controller(controller_class), width: 44, height: 4))
      charming = Charming::Components::HelpOverlay.for_controller(controller_class, theme: Charming::UI::Theme.default)

      expect(ours[1..2]).to eq(["│ ctrl+p  Open command palette             │", "│ q       Quit                             │"])
      expect(Ratacharm::Ansi.strip(charming.render)).to include("ctrl+p  Open command palette").and include("q       Quit")
    end

    it "passes the title and the other options on" do
      help = described_class.for_controller(controller_class, title: "Help", width: 30)

      expect(rows(screen_text(help, width: 40, height: 4))[0]).to eq("     ╭Help────────────────────────╮")
      expect(described_class.for_controller(controller_class, theme: nord).theme).to equal(nord)
    end
  end

  describe "drawing" do
    it "centers a box of `width` columns with keys and descriptions in two aligned columns" do
      expect(rows(screen_text(overlay, width: 50, height: 7))).to eq([
        "",
        "   ╭Keyboard Shortcuts────────────────────────╮",
        "   │ q       Quit                             │",
        "   │ ctrl+p  Command palette                  │",
        "   │ ?       Help                             │",
        "   ╰──────────────────────────────────────────╯",
        ""
      ])
    end

    # ratatui drops "\t": the key column must be measured on the expanded key.
    it "expands tabs in the title, the keys and the descriptions, measuring the key column as drawn" do
      tabbed = described_class.new(bindings: {"a\tb" => "Go", "q" => "Quit\tnow"}, title: "a\tb")
      screen = rows(screen_text(tabbed, width: 50, height: 6))

      expect(screen[1]).to eq("   ╭a       b#{"─" * 33}╮")
      expect(screen[2]).to eq("   │ a       b  Go#{" " * 27} │")
      expect(screen[3]).to eq("   │ q#{" " * 10}Quit    now#{" " * 18} │")
    end

    it "counts the tab stops of the title past a line break, which starts no new row there" do
      help = described_class.new(bindings: {"q" => "Quit"}, title: "a\nb\tc")

      expect(rows(screen_text(help, width: 50, height: 5))[1]).to eq("   ╭ab      c#{"─" * 33}╮")
    end

    # ratatui raised EncodingError (invalid byte sequence in UTF-8) on such a title or key.
    it "draws a title, keys and descriptions read in a C locale or as bytes as UTF-8" do
      read = String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII) # File.read in a C locale
      bytes = "\xC3\xA9t\xC3\xA9".b # ENV, File.binread
      help = described_class.new(bindings: {bytes => read}, title: read)

      expect(rows(screen_text(help, width: 20, height: 3))).to eq(["╭café──────────────╮", "│ été  café        │", "╰──────────────────╯"])
    end

    it "clears what is underneath it" do
      screen = draw_text(width: 50, height: 7) do |frame, area|
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: (["#" * 50] * 7).join("\n")), area)
        overlay.draw(frame, area)
      end

      expect(rows(screen)[3]).to eq("###│ ctrl+p  Command palette                  │###")
    end

    it "measures the key column in display columns" do
      wide = described_class.new(bindings: {"→" => "Next", "ctrl+→" => "Last"})

      expect(rows(screen_text(wide, width: 30, height: 4))[1..2]).to eq(["│ →       Next               │", "│ ctrl+→  Last               │"])
    end

    it "never grows past the area: narrower, then shorter, rows and descriptions clipped" do
      expect(rows(screen_text(overlay, width: 20, height: 4))).to eq([
        "╭Keyboard Shortcuts╮",
        "│ q       Quit     │",
        "│ ctrl+p  Command  │",
        "╰──────────────────╯"
      ])
    end

    it "says so when there are no bindings" do
      expect(rows(screen_text(described_class.new(bindings: {}), width: 30, height: 3))[1]).to eq("│ No key bindings            │")
    end

    it "never raises on tiny areas" do
      expect(screen_text(overlay, width: 0, height: 0)).to eq("")
      expect(screen_text(overlay, width: 1, height: 1)).to eq("╭\n")
      expect(screen_text(overlay, width: 3, height: 3)).to eq("╭K╮\n│ │\n╰─╯\n")
    end
  end

  describe "styling" do
    # Border corner, title, a key, its description, and a padding cell of the box.
    let(:points) { [[3, 1], [4, 1], [5, 2], [13, 2], [4, 2]] }

    it "paints keys cyan and leaves the rest to the terminal without a theme" do
      expect(cells(overlay, *points)).to eq([["╭", nil, nil, []], ["K", nil, nil, []], ["q", :cyan, nil, []], ["Q", nil, nil, []], [" ", nil, nil, []]])
      expect(cells(described_class.new(bindings: {}), [5, 3])[0][0..1]).to eq(["N", :dark_gray]) # "No key bindings"
    end

    it "uses the theme's :border, :title, :info, :text and :modal tokens" do
      overlay.app_theme = nord
      corner, title, key, description, padding = cells(overlay, *points)

      expect(corner[1]).to eq(Ratacharm::Theme.style(nord, :border).fg)
      expect(title[1]).to eq(Ratacharm::Theme.style(nord, :title).fg)
      expect(key[1]).to eq(Ratacharm::Theme.style(nord, :info).fg)
      expect(description[1]).to eq(Ratacharm::Theme.style(nord, :text).fg)
      expect(padding[2]).to eq(Ratacharm::Theme.style(nord, :modal).bg)
    end

    it "shows focus on the border: FOCUS_STYLE without a theme, :title with one" do
      overlay.focused = true
      expect(cells(overlay, [3, 1])).to eq([["╭", :yellow, nil, [:bold]]])

      overlay.app_theme = nord
      expect(cells(overlay, [3, 1])[0][1]).to eq(Ratacharm::Theme.style(nord, :title).fg)
    end
  end

  describe "input" do
    it "captures typed text and closes on any key" do
      expect(overlay.captures_text?).to be true
      %w[x q ? space enter escape down tab ctrl+p alt+x].each do |key|
        expect(overlay.handle_key(key_event(key))).to eq(result.cancelled)
      end
    end

    it "closes on any click and ignores the wheel, motion and release" do
      [0, 1, 2].each { |button| expect(overlay.handle_mouse(mouse_event(button))).to eq(result.cancelled) }
      expect(overlay.handle_mouse(mouse_event(64))).to be_nil
      expect(overlay.handle_mouse(mouse_event(0, motion: true))).to be_nil
      expect(overlay.handle_mouse(mouse_event(3, release: true))).to be_nil
    end
  end

  describe "end to end" do
    let(:app) { HelpOverlaySpec::Application.new }

    # Hidden, it must not be a Tab stop: typed keys would cancel it and pop the ring's scope.
    it "stays off the implicit focus ring" do
      expect(overlay).not_to be_focusable
      expect(build_controller(HelpOverlaySpec::HomeController, app: app).focus.ring).to eq([:list])
    end

    it "opens on ?, shows the bindings, and the next key closes it without firing its binding" do
      frames = run_app(app, keystroke("?"), keystroke("x"), keystroke("x"), width: 50, height: 8)

      expect(frames[0]).not_to include("Keyboard Shortcuts")
      expect(frames[1]).to include("Keyboard Shortcuts").and include("?  Open help").and include("x  Mark x")
      expect(rows(frames[2])[0]).to eq("log:")
      expect(frames[2]).not_to include("Keyboard Shortcuts")
      expect(rows(frames.last)[0]).to eq("log: x")
    end

    it "closes on a click without the pane underneath getting it" do
      frames = run_app(app, keystroke("?"), click(2, 2), release(2, 2), width: 50, height: 8)

      expect(frames[1]).to include("Keyboard Shortcuts")
      expect(frames.last).not_to include("Keyboard Shortcuts")
      expect(rows(frames.last)[1..2]).to eq(["> alpha", "  beta"])
    end
  end
end
