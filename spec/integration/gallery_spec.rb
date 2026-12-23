# frozen_string_literal: true

require "spec_helper"
require "date"
require_relative "../support/foreign_tmpdir"

# Boots examples/gallery headless (Ratacharm.run intercepted, as in
# examples_spec), finds each of the 44 components on its page at 80x24 and
# 120x40 without the error screen, and drives every group of components.
RSpec.describe "examples/gallery" do
  include ForeignTmpdir

  # The Image shows its fallback text whatever terminal runs the suite.
  around do |example|
    saved = %w[TERM TERM_PROGRAM KITTY_WINDOW_ID GHOSTTY_RESOURCES_DIR].to_h { |key| [key, ENV[key]] }
    ENV.update(saved.transform_values { nil }.merge("TERM" => "xterm-256color"))
    example.run
  ensure
    ENV.update(saved)
  end

  before { gallery }

  # app.rb defines constants: loaded once per process.
  def gallery
    unless defined?(GalleryDemo::Application)
      allow(Ratacharm).to receive(:run)
      load File.expand_path("../../examples/gallery/app.rb", __dir__)
    end
    GalleryDemo::Application
  end

  # Every run checks that Charming's ErrorScreen (the exception class, then
  # "press any key to continue") never shows. A run that ends on it raises the
  # gallery's error; one that dismisses it reports the logged error.
  def run_gallery(*events, width: 80, height: 24)
    app = gallery.new
    app.logger = Logger.new(log = StringIO.new)
    run_app(app, *events, width: width, height: height).tap do |frames|
      expect(frames.join).not_to match(/Error|press any key to continue/), log.string
    end
  end

  def pages = %w[Input Lists Data Feedback Overlays Media]

  # From boot, where the sidebar has the focus, to the page titled *title*.
  def visit(title) = [*Array.new(pages.index(title)) { keystroke("down") }, keystroke("enter")]

  def keys(*names) = names.map { |name| keystroke(name) }

  def tabs(count) = keys(*Array.new(count, "tab"))

  # The panes a page draws after *actions*, its controller built outside the runtime.
  def panes_of(controller, *actions, width: 80, height: 24)
    page = build_controller(controller, app: gallery.new, screen: Charming::Screen.new(width: width, height: height))
    body = [:show, *actions].map { |action| page.dispatch(action) }.last.body
    [body, body.panes(RatatuiRuby::Layout::Rect.new(width: width, height: height))]
  end

  def center(rect) = click(rect.x + rect.width / 2, rect.y + rect.height / 2)

  # What each component draws, by page; the layout's components show on every page.
  def markers
    {
      "Input" => {TextInput: "your name, enter greets", Button: "[ Pressed 0 times ]", Autocomplete: "> Ruby",
                  Select: "red ▾", TextArea: "notes: enter adds a line", Form: "Email *"},
      "Lists" => {List: "> Apple", Scrollbar: /> Apple +▲/, MultiSelectList: "[ ] cheese", Filepicker: "> app.rb",
                  Tree: "▾ app", Tabs: "Lorem | Squares | About", Viewport: "line 1: j/k or wheel scrolls"},
      "Data" => {Table: "Planet", Paginator: "● ○", Calendar: "Su Mo Tu We Th Fr Sa", Sparkline: /[▁▂▃▄▅▆▇█]{12}/,
                 BarChart: "Mon Tue Wed Thu Fri", Chart: "0, 3", Canvas: "click to draw"},
      "Feedback" => {Spinner: "spinning", ActivityIndicator: "Working", Timer: /\d\d:\d\d tea/, Stopwatch: /\d\d:\d\d elapsed/,
                     Gauge: /█[▏▎▍▌▋▊▉]? *40%/, LineGauge: /40% █+░+/, Progressbar: /40% =+/, EmptyState: "No messages yet."},
      "Overlays" => {Modal: "A Modal takes every key", Palette: "Command palette", HelpOverlay: "Keyboard Shortcuts",
                     Toast: "Saved! Gone in 3 s.", Paragraph: "Overlays go over the page"},
      "Media" => {RatatuiMascot: "▄▄███", RatatuiLogo: "█▀▀▄ ▄▀▀▄", Image: "No Kitty graphics here", Audio: "■ chime.wav",
                  Block: "╭Embed: Charming TabBar", Embed: "alpha    beta    gamma", Markdown: "Charming renders it"}
    }
  end

  def chrome(title) = {Sidebar: "● #{title}", Breadcrumbs: "Gallery › #{title}", Badge: "ratacharm #{Ratacharm::VERSION}", StatusBar: "ready"}

  it "has a marker for every Ratacharm component" do
    components = Ratacharm::Components.constants.select do |name|
      klass = Ratacharm::Components.const_get(name)
      klass.is_a?(Class) && klass < Ratacharm::Component
    end

    expect(markers.values.flat_map(&:keys) + chrome("").keys).to match_array(components)
  end

  [[80, 24], [120, 40]].each do |width, height|
    it "shows every component on its page at #{width}x#{height}" do
      markers.each do |title, components|
        opened = (title == "Overlays") ? keys("m", "n", "?", "q", "t", "ctrl+p") : [] # each overlay in turn
        frames = run_gallery(*visit(title), *opened, width: width, height: height)
        shown = frames.drop_while { |frame| !frame.include?("Gallery › #{title}") }.join("\n")

        chrome(title).merge(components).each do |component, marker|
          pattern = marker.is_a?(Regexp) ? marker : /#{Regexp.escape(marker)}/
          expect(shown).to match(pattern), "#{title}: no #{component} (#{marker.inspect}) at #{width}x#{height}:\n#{frames.last}"
        end
      end
    end

    it "lays out panes and labels that never overlap at #{width}x#{height}" do
      [
        *pages.map { |page| [GalleryDemo.const_get(:"#{page}Controller")] },
        [GalleryDemo::OverlaysController, :show_toast]
      ].each do |controller, *actions|
        body, panes = panes_of(controller, *actions, width: width, height: height)
        page = body.content
        labels = page.panes(body.content_area(RatatuiRuby::Layout::Rect.new(width: width, height: height)))
          .filter_map { |name, rect| rect.with(y: rect.y - 1, height: 1) if page.class::LABELS.fetch(name, true) }
        (panes.values + labels).reject(&:empty?).combination(2).each do |a, b|
          expect(a.intersects?(b)).to be(false), "#{controller} #{actions.join}: #{a} overlaps #{b}"
        end
      end
    end
  end

  it "keeps the open Select dropdown off the panes below it" do
    page = build_controller(GalleryDemo::InputController, app: gallery.new)
    page.dispatch(:show)
    rects = press_sequence(page, %w[tab tab tab tab enter]).body.panes(RatatuiRuby::Layout::Rect.new(width: 80, height: 24))

    expect(rects[:color].height).to eq(4)
    rects.except(:color).each_value { |rect| expect(rect.intersects?(rects[:color])).to be(false) }
  end

  describe "input" do
    it "greets from the TextInput and counts Button presses" do
      expect(run_gallery(*tabs(1), *type("Ada"), keystroke("enter")).last).to include("Hello, Ada!")
      expect(run_gallery(*tabs(2), *keys("enter", "space")).last).to include("[ Pressed 2 times ]").and include("pressed 2 times")
    end

    it "picks from the Autocomplete and the Select" do
      expect(run_gallery(*tabs(3), *type("ru"), *keys("down", "enter")).last).to include("language: Rust")
      expect(run_gallery(*tabs(3), *type("zz"), keystroke("escape")).last).to include("language: cleared")

      frames = run_gallery(*tabs(4), *keys("enter", "down", "enter"))
      expect(frames.join).to include("red ▴")
      expect(frames.last).to include("color: green").and include("green ▾")

      _, panes = panes_of(GalleryDemo::InputController)
      frames = run_gallery(center(panes[:color]), center(panes[:name])) # the focus leaves the open dropdown
      expect(frames[-2]).to include("red ▴")
      expect(frames.last).to include("red ▾")
    end

    it "edits in the TextArea" do
      expect(run_gallery(*tabs(5), *type("first"), keystroke("enter"), *type("second")).last).to match(/first *\n.*second/)
    end

    it "validates and submits the Form, and esc leaves it" do
      expect(run_gallery(*tabs(6), keystroke("ctrl+s")).last).to include("✗ required")
      expect(run_gallery(*tabs(6), *type("a@b.co"), *keys("tab", "space", "ctrl+s")).last).to include("signed up: a@b.co + newsletter")

      frames = run_gallery(*tabs(6), *keys("escape", "down", "enter")) # the sidebar has the focus again
      expect(frames.join).to include("form: left with esc")
      expect(frames.last).to include("Gallery › Lists")
    end
  end

  describe "lists" do
    def lists(*events) = run_gallery(*visit("Lists"), *events).last

    it "picks from the List, which follows its Scrollbar" do
      expect(lists(*tabs(1), *keys("down", "enter"))).to include("fruit: Banana")
      expect(lists(*tabs(2), keystroke("end"))).to include("> Mango")
    end

    it "checks items in the MultiSelectList" do
      expect(lists(*tabs(3), *keys("space", "down", "space", "enter")))
        .to include("toppings: cheese, olives").and include("[x] olives")
    end

    it "picks a file in the Filepicker and a leaf in the Tree" do
      expect(lists(*tabs(4), keystroke("enter"))).to include("file: app.rb")
      expect(lists(*tabs(5), *keys("down", "right"))).to include("▾ controllers")
      expect(lists(*tabs(5), *keys("end", "enter"))).to include("tree: README.md")
    end

    it "switches the Viewport with the Tabs and scrolls it" do
      expect(lists(*tabs(6), keystroke("right"))).to include("1 squared is 1")
      expect(lists(*tabs(6), *keys("right", "enter"))).to include("tab: Squares")
      expect(lists(*tabs(7), keystroke("down"))).to include("line 2: j/k").and not_include("line 1: j/k")
    end
  end

  describe "data" do
    def data(*events) = run_gallery(*visit("Data"), *events).last

    it "picks a Table row, sorts by a header click, and pages with the Paginator" do
      _, panes = panes_of(GalleryDemo::DataController)

      expect(data(*tabs(1), *keys("down", "enter"))).to include("planet: Venus, 0.72 AU")
      expect(data(click(panes[:table].x + 3, panes[:table].y))).to include("Planet ▲")
      expect(data(*tabs(2), keystroke("right"))).to include("Jupiter").and include("○ ●")
    end

    it "picks a date, a bar and a chart point" do
      expect(data(*tabs(3), *keys("right", "enter"))).to include("date: #{Date.today + 1}")
      expect(data(*tabs(4), *keys("right", "enter"))).to include("bar: Tue 7")
      expect(data(*tabs(5), *keys("end", "enter"))).to include("point: 7, 7")
    end

    it "draws on the Canvas where it is clicked" do
      _, panes = panes_of(GalleryDemo::DataController)

      expect(data(center(panes[:canvas]))).to match(/canvas: \d+, \d+/)
    end
  end

  it "feedback: keys drive the progress bars, the Stopwatch, the Timer and the EmptyState" do
    frames = run_gallery(*visit("Feedback"), *keys("=", "space", "e", "e", "r"))

    expect(frames.join).to include("progress: 50%").and include("stopwatch: paused").and include("Loading...")
    expect(frames.last).to match(/█[▏▎▍▌▋▊▉]? *50%/).and include("Feed unreachable").and include("timer: 90 s left")
  end

  describe "overlays" do
    def overlays(*events) = run_gallery(*visit("Overlays"), *events)

    it "confirms and cancels the Modal, from its key and its button" do
      frames = overlays(keystroke("m"), keystroke("y"))
      expect(frames[-2]).to include("A Modal takes every key")
      expect(frames.last).to include("modal: confirmed").and not_include("A Modal takes every key")

      expect(overlays(*tabs(1), *keys("enter", "n")).last).to include("modal: cancelled")
    end

    it "opens the Palette from its button and runs a command" do
      frames = overlays(*tabs(2), keystroke("enter"), *type("feed"), keystroke("enter"))

      expect(frames.join).to include("Command palette")
      expect(frames.last).to include("Gallery › Feedback")
    end

    it "closes the HelpOverlay on any key" do
      frames = overlays(*tabs(3), *keys("enter", "x"))

      expect(frames[-2]).to include("Keyboard Shortcuts").and include("Show toast")
      expect(frames.last).not_to include("Keyboard Shortcuts")
    end

    it "dismisses the Toast with a click, or esc once focused" do
      _, panes = panes_of(GalleryDemo::OverlaysController, :show_toast)

      frames = overlays(keystroke("t"), center(panes[:toast]))
      expect(frames[-2]).to include("Saved! Gone in 3 s.")
      expect(frames.last).not_to include("Saved!")

      expect(overlays(*tabs(4), *keys("enter", "tab", "escape")).last).not_to include("Saved!")
    end

    # The focus went to the first pane, the sidebar: up and enter opened Feedback.
    it "gives the focus back to the Show button when esc dismisses the Toast" do
      frames = overlays(*tabs(4), *keys("enter", "tab", "escape", "up", "enter"))

      expect(frames.last).to include("Saved! Gone in 3 s.").and(satisfy { |frame| !frame.include?("Gallery › Feedback") })
    end
  end

  describe "media" do
    def media(*events) = run_gallery(*visit("Media"), *events).last

    it "scrolls the Markdown and picks a tab of the Embed in its Block" do
      expect(media(*tabs(1), *keys("down", "down"))).to match(/Markdown *\n.*Charming renders it/)
      expect(media(*tabs(2), *keys("right", "enter"))).to include("TabBar: tab 2")
    end

    it "plays and stops through the Audio player, never on boot" do
      player = instance_double(Charming::Audio::Player, available?: true, playing?: false, play: 1, stop: nil)
      allow(Charming::Audio::Player).to receive(:new).and_return(player)
      allow(GalleryDemo).to receive(:chime).and_return("chime.wav") # no temp file

      expect(media).to include("■ chime.wav")
      expect(player).not_to have_received(:play)

      allow(player).to receive(:playing?).and_return(true)
      expect(media(keystroke("p"))).to include("▶ chime.wav").and include("audio: playing")
      expect(media(*keys("p", "s"))).to include("audio: stopped")
      expect(player).to have_received(:play).with("chime.wav").twice
    end

    it "stops a beep still playing, and only that, when the page goes, on quit and on navigation" do
      player = instance_double(Charming::Audio::Player, available?: true, playing?: true, stop: nil)
      allow(Charming::Audio::Player).to receive(:new).and_return(player)

      media
      expect(player).to have_received(:stop).once
      expect(media(*keys("up", "enter"))).to include("Gallery › Overlays")
      expect(player).to have_received(:stop).twice

      allow(player).to receive(:playing?).and_return(false) # over: its pid may be another process by now
      media
      media(*keys("up", "enter"))
      expect(player).to have_received(:stop).twice
    end

    it "writes the beep to a file of its own, next to another user's" do
      GalleryDemo.instance_variable_set(:@chime, nil) # written once per process
      foreign_tmpdir do
        path = GalleryDemo.chime(seconds: 0.1) # shorter than IO's 8 KB buffer: a file left open would still be empty
        GC.start # a Tempfile nobody holds deletes its file
        wav = File.binread(path)

        expect(wav).to start_with("RIFF")
        expect(wav.byteslice(4, 4).unpack1("V")).to eq(wav.bytesize - 8) # whole: the header counts the rest
      end
    ensure
      GalleryDemo.instance_variable_set(:@chime, nil) # its file went with the TMPDIR
    end
  end

  describe "the layout" do
    it "navigates with a click on the Sidebar and on the Breadcrumbs" do
      _, panes = panes_of(GalleryDemo::InputController)
      sidebar = panes[:sidebar]
      data_row = click(sidebar.x + 4, sidebar.y + Ratacharm::Components::Sidebar::NAV_OFFSET + pages.index("Data"))

      expect(run_gallery(data_row).last).to include("Gallery › Data")
      expect(run_gallery(data_row, click(panes[:crumbs].x + 1, panes[:crumbs].y)).last).to include("Gallery › Input")
    end

    it "paints with the default theme and switches it from the ctrl+t picker" do
      app = gallery.new
      page = build_controller(GalleryDemo::InputController, app: app)
      expect(page.dispatch(:show).body.theme).to equal(app.class.themes[:tokyonight])

      frames = run_gallery(keystroke("ctrl+t"), *type("nord"), keystroke("enter"))
      expect(frames[1]).to include("Search themes").and include("Tokyonight")
      expect(frames.last).not_to include("Search themes")
    end

    it "opens the Palette and the HelpOverlay on every page" do
      expect(run_gallery(keystroke("ctrl+p"), *type("media"), keystroke("enter")).last).to include("Gallery › Media")
      expect(run_gallery(*visit("Feedback"), keystroke("?")).last).to include("Keyboard Shortcuts").and include("Toggle stopwatch")
    end
  end
end
