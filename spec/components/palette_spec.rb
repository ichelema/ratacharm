# frozen_string_literal: true

require "spec_helper"

# A Shell screen whose palette commands log a word; ctrl+p opens the palette,
# "x" is a content binding.
module PaletteSpec
  Rect = RatatuiRuby::Layout::Rect

  class ShowView < Ratacharm::View
    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      palette&.draw(frame, area)
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers
    include Ratacharm::Shell

    key "ctrl+p", :open_palette, scope: :global
    key "x", :mark_x
    %w[alpha beta gamma].each { |word| command("Say #{word}") { mark(word) } }

    def show
      @log ||= []
      draw ShowView.new(log: @log.join(","), palette: (ratacharm_palette if palette_open?))
    end

    def mark_x = mark("x")

    def mark(word) = (@log << word) && show
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end

  # A command labelled from a byte read (Dir.children in a C locale).
  class BytesController < HomeController
    command("Open caf\xC3\xA9.txt".b) { mark("opened") }
  end

  class BytesApplication < Charming::Application
    routes { root "bytes#show" }
  end
end

RSpec.describe Ratacharm::Components::Palette do
  let(:result) { Charming::Components::Result }
  let(:commands) { [{label: "Go home", value: :home}, {label: "Open palette", value: :palette}, {label: "Quit", value: :quit}] }
  let(:palette) { described_class.new(commands: commands) }

  def labels(component = palette) = component.filtered.map { |command| command[:label] }

  def type_into(component, text) = text.each_char { |char| component.handle_key(key_event(char)) }

  def mouse_event(x, y, button: 0, **flags) = Charming::Events::MouseEvent.new(button: button, x: x, y: y, **flags)

  def paste_event(text) = Charming::Events::PasteEvent.new(text: text)

  def rows(text) = text.lines.map(&:rstrip)

  # Screen column and row of *needle* (ASCII and box drawing: one cell per character).
  def position(screen, needle)
    y = screen.lines.index { |line| line.include?(needle) }
    [screen.lines[y].index(needle), y]
  end

  describe "keys" do
    it "ranks the commands with Charming's FuzzyMatcher as you type" do
      ranked = described_class.new(commands: [{label: "Toggle sidebar"}, {label: "Go home"}, {label: "Open palette"}])

      type_into(ranked, "o")
      expect(labels(ranked)).to eq(["Open palette", "Toggle sidebar", "Go home"]) # word start first, ties keep order

      ranked.handle_key(key_event("backspace"))
      type_into(ranked, "gh")
      expect(labels(ranked)).to eq(["Go home"]) # a subsequence, not a substring
    end

    it "moves the highlight with up/down/home/end, clamped, and runs it with enter" do
      3.times { palette.handle_key(key_event("down")) }
      expect(palette.handle_key(key_event("enter"))).to eq(result.selected(commands[2]))

      palette.handle_key(key_event("up"))
      expect(palette.handle_key(key_event("enter"))).to eq(result.selected(commands[1]))
      palette.handle_key(key_event("home"))
      expect(palette.handle_key(key_event("enter"))).to eq(result.selected(commands[0]))
      palette.handle_key(key_event("end"))
      expect(palette.handle_key(key_event("enter"))).to eq(result.selected(commands[2]))
    end

    it "edits the query like a TextInput; only edits put the highlight back on the best match" do
      type_into(palette, "qt")
      palette.handle_key(key_event("left"))
      type_into(palette, "u")
      expect(palette.query).to eq("qut")

      palette.handle_key(key_event("backspace"))
      palette.handle_key(key_event("home"))
      expect(palette.query).to eq("qt") # home moves the highlight, not the cursor

      palette = described_class.new(commands: commands)
      palette.handle_key(key_event("down"))
      palette.handle_key(key_event("left"))
      expect(palette.handle_key(key_event("enter"))).to eq(result.selected(commands[1]))
      type_into(palette, "o")
      expect(palette.handle_key(key_event("enter"))).to eq(result.selected(commands[1])) # "Open palette" ranks first
    end

    it "types j and k (arrows navigate, like Charming) and ignores ctrl/alt chords" do
      type_into(palette, "jk")
      expect(palette.handle_key(key_event("ctrl+n"))).to eq(result.handled)
      expect(palette.handle_key(key_event("alt+j"))).to eq(result.handled)

      expect(palette.query).to eq("jk")
    end

    it "cancels on escape and swallows every other key, enter without a match included" do
      expect(palette.captures_text?).to be true
      expect(palette.handle_key(key_event("escape"))).to eq(result.cancelled)
      expect(palette.handle_key(key_event("tab"))).to eq(result.handled)
      expect(palette.handle_key(key_event("f5"))).to eq(result.handled)

      type_into(palette, "zzz")
      expect(palette.handle_key(key_event("enter"))).to eq(result.handled)
      expect(palette.handle_key(key_event("down"))).to eq(result.handled)
    end
  end

  describe "paste" do
    it "pastes into the query without newlines and returns to the best match" do
      palette.handle_key(key_event("down"))

      expect(palette.handle_paste(paste_event("qu\nit"))).to eq(result.handled)
      expect(palette.query).to eq("quit")
      expect(palette.handle_key(key_event("enter"))).to eq(result.selected(commands[2]))
    end
  end

  describe "mouse (screen coordinates, as an overlay)" do
    let(:many) { (1..20).map { |n| {label: "Command #{n}", value: n} } }

    it "runs the clicked command, through the list's scroll" do
      scrolled = described_class.new(commands: many, height: 5)
      10.times { scrolled.handle_key(key_event("down")) }
      screen = screen_text(scrolled, width: 60, height: 12)
      expect(screen).to include("▸ Command 11").and include("  Command 7").and not_include("Command 6 ")

      expect(scrolled.handle_mouse(mouse_event(*position(screen, "Command 8")))).to eq(result.selected(many[7]))
    end

    it "moves the query cursor on a click there and swallows every other click" do
      type_into(palette, "quit")
      screen = screen_text(palette, width: 60, height: 12)
      x, y = position(screen, "> quit")

      expect(palette.handle_mouse(mouse_event(x + 3, y))).to eq(result.handled) # between "q" and "u"
      type_into(palette, "x")
      expect(palette.query).to eq("qxuit")

      expect(palette.handle_mouse(mouse_event(0, 0))).to eq(result.handled) # outside the box
      expect(palette.handle_mouse(mouse_event(*position(screen, "Type to filter")))).to eq(result.handled)
      expect(palette.handle_mouse(mouse_event(x + 6, y, button: 2))).to eq(result.handled) # right button: no cursor move
      type_into(palette, "y")
      expect(palette.query).to eq("qxyuit")

      # A full list: any stray click mapped to a row index would run a command.
      full = described_class.new(commands: many)
      screen = screen_text(full, width: 60, height: 12)
      [[0, 0], position(screen, "Type to filter"), position(screen, "╰"), [58, position(screen, "Command 2").last]].each do |at|
        expect(full.handle_mouse(mouse_event(*at))).to eq(result.handled)
      end
    end

    it "runs commands on left clicks only" do
      screen = screen_text(palette, width: 60, height: 9)

      expect(palette.handle_mouse(mouse_event(*position(screen, "Quit"), button: 2))).to eq(result.handled)
      expect(palette.handle_mouse(mouse_event(*position(screen, "Quit"), button: 1))).to eq(result.handled)
      expect(palette.handle_mouse(mouse_event(*position(screen, "Quit")))).to eq(result.selected(commands[2]))
    end

    it "moves the highlight with the wheel and ignores motion and release" do
      2.times { palette.handle_mouse(mouse_event(0, 0, button: 65)) }
      palette.handle_mouse(mouse_event(0, 0, button: 64))
      expect(palette.handle_key(key_event("enter"))).to eq(result.selected(commands[1]))

      screen = screen_text(palette, width: 60, height: 12)
      expect(palette.handle_mouse(mouse_event(*position(screen, "Quit"), motion: true))).to be_nil
      expect(palette.handle_mouse(mouse_event(*position(screen, "Quit"), button: 3, release: true))).to be_nil
    end
  end

  describe "data" do
    it "shows and matches labels of any type via to_s" do
      odd = described_class.new(commands: [{label: :quit, value: 1}, {label: 42, value: 2}, {label: nil, value: 3}])
      expect(screen_text(odd, width: 60, height: 9)).to include("▸ quit").and include("  42")

      type_into(odd, "q")
      expect(labels(odd)).to eq([:quit])
    end

    # ratatui refused the rows (TypeError) and the filter raised Encoding::CompatibilityError.
    it "shows and matches a label read in a C locale or as bytes as UTF-8, and hands back the app's own command" do
      read = String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII).freeze # File.readlines in a C locale
      bytes = "caf\xC3\xA9".b.freeze # Dir.children in a C locale, File.binread

      [read, bytes, Pathname.new(bytes)].each do |label|
        command = {label: label, value: :open}
        named = described_class.new(commands: [{label: "tea", value: :tea}, command])
        expect(screen_text(named, width: 60, height: 9)).to include("│▸ tea ").and include("│  café ")

        named.handle_paste(paste_event("é"))
        expect(named.filtered).to contain_exactly(equal(command))
        expect(command[:label]).to equal(label)
        expect(screen_text(named, width: 60, height: 9)).to include("│▸ café ").and not_include("tea")
        expect(named.handle_key(key_event("enter"))).to have_attributes(kind: :selected, value: equal(command))
      end

      shouted = described_class.new(commands: [{label: "tea"}, {label: "CAF\xC3\x89".b}])
      shouted.handle_paste(paste_event("é"))
      expect(screen_text(shouted, width: 60, height: 9)).to include("│▸ CAFÉ ").and not_include("tea")

      stray = described_class.new(commands: [{label: "tea"}, {label: "a\xFFb".b}])
      expect(screen_text(stray, width: 60, height: 9)).to include("│  a\u{FFFD}b ")
      stray.handle_paste(paste_event("\u{FFFD}"))
      expect(screen_text(stray, width: 60, height: 9)).to include("│▸ a\u{FFFD}b ").and not_include("tea")
    end

    it "draws a tab in a label as spaces and keeps searching the label as it was given" do
      command = {label: "Go\thome", value: :home}
      tabbed = described_class.new(commands: [command, {label: "Quit", value: :quit}])

      expect(rows(screen_text(tabbed, width: 60, height: 9))[3]).to eq("    │▸ Go      home#{" " * 36}│")

      type_into(tabbed, "gohome")
      expect(tabbed.filtered).to eq([command])
      expect(tabbed.handle_key(key_event("enter"))).to have_attributes(kind: :selected, value: equal(command))

      spaced = described_class.new(commands: [command])
      type_into(spaced, "go h")
      expect(spaced.filtered).to be_empty
      expect(screen_text(spaced, width: 60, height: 9)).to include("No commands found")
    end

    it "counts the tab stops of a label past a line break, which starts no new row in the list" do
      broken = described_class.new(commands: [{label: "a\nb\tc"}])

      expect(screen_text(broken, width: 60, height: 9)).to include("│▸ ab      c ")
    end

    it "swaps contents with reset(commands:, placeholder:, height:) and starts over" do
      type_into(palette, "q")
      palette.reset(commands: [{label: "Nord"}, {label: "Dracula"}], placeholder: "Search themes", height: 1)

      expect(palette.query).to eq("")
      expect(rows(screen_text(palette, width: 60, height: 9))[3]).to eq("    │> Search themes                                   │")
      expect(screen_text(palette, width: 60, height: 9)).to include("▸ Nord").and not_include("Dracula")
    end

    it "says so when nothing matches, and stays usable without commands" do
      empty = described_class.new(commands: [])

      expect(empty.handle_key(key_event("enter"))).to eq(result.handled)
      expect(empty.handle_key(key_event("end"))).to eq(result.handled)
      expect(screen_text(empty, width: 60, height: 9)).to include("│No commands found")
    end
  end

  describe "drawing" do
    it "draws Charming's palette chrome: title, placeholder, highlight marker and help" do
      expect(rows(screen_text(palette, width: 60, height: 9))).to eq([
        "",
        "    ╭Command palette───────────────────────────────────╮",
        "    │> Search commands                                 │",
        "    │▸ Go home                                         │",
        "    │  Open palette                                    │",
        "    │  Quit                                            │",
        "    │Type to filter. Enter selects. Escape closes.     │",
        "    ╰──────────────────────────────────────────────────╯",
        ""
      ])
    end

    it "keeps the highlight in view on a screen shorter than the list" do
      long = described_class.new(commands: (1..33).map { |n| {label: "Command #{n}", value: n} })
      25.times { long.handle_key(key_event("down")) }

      screen = rows(screen_text(long, width: 60, height: 12))
      expect(screen.length).to eq(12)
      expect(screen[1..]).to include("    │▸ Command 26                                      │")
      expect(screen.last).to eq("    ╰──────────────────────────────────────────────────╯")
    end

    it "never raises on tiny areas and stays inside the area it gets" do
      [[0, 0], [1, 1], [3, 2], [20, 3], [20, 4], [60, 4]].each do |width, height|
        expect { draw_text(width: 60, height: 6) { |frame, _| palette.draw(frame, PaletteSpec::Rect.new(x: 0, y: 0, width: width, height: height)) } }.not_to raise_error
      end

      text = draw_text(width: 10, height: 3) { |frame, _| palette.draw(frame, PaletteSpec::Rect.new(x: 0, y: 1, width: 10, height: 0)) }
      expect(text.strip).to be_empty
    end

    it "paints the chrome with the theme and puts the cursor in the query while focused" do
      nord = Charming::UI::Theme.load_builtin("nord")
      palette.app_theme = nord
      palette.focused = true

      headless(60, 9) do
        Ratacharm::Renderer.new.render(palette)
        expect(RatatuiRuby.get_cell_at(4, 1).fg).to eq(Ratacharm::Theme.style(nord, :border).fg)
        expect(RatatuiRuby.get_cell_at(5, 1).fg).to eq(Ratacharm::Theme.style(nord, :title).fg)
        expect(RatatuiRuby.get_cell_at(5, 6).fg).to eq(Ratacharm::Theme.style(nord, :muted).fg)
        expect(RatatuiRuby.get_cell_at(5, 3).bg).to eq(Ratacharm::Theme.style(nord, :selected).bg)
        expect(RatatuiRuby.get_cursor_position).to eq([7, 2])
      end
    end

    it "mutes the help without a theme and leaves the highlight unstyled" do
      headless(60, 9) do
        Ratacharm::Renderer.new.render(palette)
        expect(RatatuiRuby.get_cell_at(5, 6).fg).to eq(:dark_gray)
        expect(RatatuiRuby.get_cell_at(7, 3).fg).to be_nil
      end
    end
  end

  describe "end to end" do
    let(:app) { PaletteSpec::Application.new }

    it "types a fuzzy query and runs the best match with enter" do
      frames = run_app(app, keystroke("ctrl+p"), *type("gma"), keystroke("enter"), width: 60, height: 12)

      expect(frames[1]).to include("Command palette")
      expect(frames.last).to include("log: gamma").and not_include("Command palette")
    end

    it "runs a clicked command; other clicks are swallowed and the wheel moves the highlight" do
      frames = run_app(app, keystroke("ctrl+p"), click(8, 6), release(8, 6), width: 60, height: 12)
      expect(frames.last).to include("log: gamma").and not_include("Command palette")

      frames = run_app(app, keystroke("ctrl+p"), click(1, 11), release(1, 11), scroll(30, 5, :down), keystroke("enter"), width: 60, height: 12)
      expect(frames.last).to include("log: beta")
    end

    it "pastes into the query" do
      frames = run_app(app, keystroke("ctrl+p"), paste("bet"), keystroke("enter"), width: 60, height: 12)

      expect(frames.last).to include("log: beta")
    end

    it "takes printable keys that are bindings while open: they type" do
      frames = run_app(app, keystroke("ctrl+p"), keystroke("x"), keystroke("escape"), keystroke("x"), width: 60, height: 12)

      expect(frames[2]).to include("│> x")
      expect(frames.last).to include("log: x ").and not_include("Command palette")
    end

    # The draw raised on every frame: the ErrorScreen came back at each key until q quit the app.
    it "opens, filters and closes over a command labelled from a byte read" do
      bytes = PaletteSpec::BytesApplication.new

      frames = run_app(bytes, keystroke("ctrl+p"), keystroke("escape"), width: 60, height: 12)
      expect(frames[1]).to include("Command palette").and include("│  Open café.txt ")
      expect(frames.last).to include("log: ").and not_include("Command palette")

      frames = run_app(bytes, keystroke("ctrl+p"), paste("é"), keystroke("enter"), width: 60, height: 12)
      expect(frames[2]).to include("│▸ Open café.txt ").and not_include("Say alpha")
      expect(frames.last).to include("log: opened").and not_include("Command palette")
    end
  end
end

RSpec.describe Ratacharm::Components::Palette, "basics" do
  let(:result) { Charming::Components::Result }
  let(:palette) { described_class.new(commands: [{label: "Go home", value: :home}, {label: "Quit", value: :quit}]) }

  def key(name) = Charming::Events::KeyEvent.new(key: name)

  def char(c) = Charming::Events::KeyEvent.new(key: c.to_sym, char: c)

  it "filters as you type, selects with enter, un-filters with backspace" do
    expect(palette.captures_text?).to be true

    palette.handle_key(char("q"))
    expect(palette.filtered.map { |c| c[:label] }).to eq(["Quit"])
    expect(palette.handle_key(key(:enter))).to eq(result.selected(label: "Quit", value: :quit))

    palette.handle_key(key(:backspace))
    expect(palette.filtered.length).to eq(2)
  end

  it "cancels on escape and swallows other keys" do
    expect(palette.handle_key(key(:escape))).to eq(result.cancelled)
    expect(palette.handle_key(key(:x))).to eq(result.handled)
  end
end
