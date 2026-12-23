# frozen_string_literal: true

require "spec_helper"
require_relative "../support/foreign_tmpdir"

# Boots every demo under examples/ headless and drives it a little, so the
# examples cannot rot. Each file ends with `Ratacharm.run(App.new)`: the run is
# intercepted to capture the application, then replayed through run_app.
RSpec.describe "examples" do
  include ForeignTmpdir

  def examples_dir = File.expand_path("../../examples", __dir__)

  def self.applications
    @applications ||= {}
  end

  # Loads examples/<name>/app.rb once per process; returns its Application class.
  def example_app(name)
    self.class.applications[name] ||= begin
      captured = nil
      allow(Ratacharm).to receive(:run) { |app| captured = app }
      load File.join(examples_dir, name, "app.rb")
      captured.class
    end
  end

  def run_example(name, *events, **options)
    run_app(example_app(name).new, *events, width: 80, height: 24, **options)
  end

  # run_app quits before the first 30 fps tick, so this plays the event loop:
  # after *key*, it dispatches the :slide timer's action while the app keeps
  # that timer running. Returns every drawn frame.
  def animate(controller, key)
    running = []
    allow(controller.application.timer_control).to receive(:start) { |name| running << name }
    allow(controller.application.timer_control).to receive(:stop) { |name| running.delete(name) }
    action = controller.class.timer_bindings.fetch(:slide).action
    responses = [controller.dispatch(:show), press(controller, key)]
    responses << controller.dispatch(action) while running.include?(:slide) && responses.length < 200
    expect(running).to be_empty, "the :slide timer never stopped"
    responses.map { |response| screen_text(response) }
  end

  # The Image takes the graphics path in Kitty or Ghostty (or with the
  # example's FORCE_KITTY): pretend a plain xterm, as gallery_spec does.
  def plain_terminal
    saved = %w[TERM TERM_PROGRAM KITTY_WINDOW_ID GHOSTTY_RESOURCES_DIR FORCE_KITTY].to_h { |key| [key, ENV[key]] }
    ENV.update(saved.transform_values { nil }.merge("TERM" => "xterm-256color"))
    yield
  ensure
    ENV.update(saved)
  end

  it "covers every example directory" do
    expect(Dir.children(examples_dir).sort).to eq(%w[animation audio form gallery hello image list select shell
      sidebar_animation textarea tree widgets]) # gallery has its own spec
  end

  it "hello: counts space presses and quits on q" do
    frames = run_example("hello", keystroke("space"), keystroke("space"), keystroke("q"), quit: false)

    expect(frames.last).to include("Space pressed 2 times")
  end

  it "list: picks the highlighted flavor" do
    frames = run_example("list", keystroke("down"), keystroke("enter"))

    expect(frames.first).to include("Pick a flavor").and include("Chosen: nothing yet")
    expect(frames.last).to include("Chosen: chocolate")
  end

  it "widgets: the button counts presses and the confirm modal resets" do
    frames = run_example("widgets", keystroke("enter"), keystroke("enter"), keystroke("d"))
    expect(frames[2]).to include("Clicked 2 times")
    expect(frames.last).to include("Reset the counter? (now 2)")

    frames = run_example("widgets", keystroke("enter"), keystroke("d"), keystroke("y"))
    expect(frames.last).to include("Clicked 0 times")
  end

  it "widgets: enter on the tabs is handled and the pick shows at 80 columns" do
    frames = run_example("widgets", *%w[tab tab right enter tab enter].map { |key| keystroke(key) })

    expect(frames.join).not_to include("Unhandled")
    expect(frames.last).to include("picked: Mercury @ 0.39 AU").and include("400") # the Numbers tab
  end

  # A nil pane is hidden (no Tab stop, no clicks); a 0-wide one is an invisible Tab stop.
  it "widgets: the panes are visible, inside the screen, and do not overlap from 80x12 down to 26x6" do
    example_app("widgets")
    [[80, 12], [60, 12], [40, 12], [30, 12], [26, 12], [26, 6]].each do |width, height|
      rects = WidgetsDemo::DemoView.new.panes(RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: width, height: height)).compact

      expect(rects.keys).to include(:demo_button, :tabs, :table, :viewport)
      rects.each do |name, rect|
        visible = rect.width.positive? && rect.height.positive? && rect.x + rect.width <= width && rect.y + rect.height <= height
        expect(visible).to be(true), "#{name} at #{width}x#{height}: #{rect}"
      end
      rects.values.combination(2).each { |a, b| expect(a.intersects?(b)).to be(false), "#{a} overlaps #{b} at #{width}x#{height}" }
    end
  end

  it "widgets: below 26x6 a notice replaces the controls" do
    [[20, 4], [25, 6], [26, 5], [25, 24], [80, 5]].each do |width, height|
      frame = run_example("widgets", width: width, height: height).last
      expect(frame).to include("Terminal too small", "min 26x6 · q quits").and(not_include("clicks")), "#{width}x#{height}:\n#{frame}"
    end

    expect(run_example("widgets", width: 26, height: 6).last).to include("Clicked 0 times").and include("> Merc").and include("line 1")
  end

  it "widgets: under the notice the hidden controls take no key and no click, q quits and the modal still shows" do
    frames = run_example("widgets", keystroke("enter"), click(3, 2), resize(80, 24), width: 20, height: 4)
    expect(frames.last).to include("Clicked 0 times")

    # One tab from the button, a hidden name input would type the q, and the run would time out.
    frames = run_example("widgets", keystroke("tab"), keystroke("q"), quit: false, width: 20, height: 4)
    expect(frames.last).to include("Terminal too small")

    expect(run_example("widgets", keystroke("d"), width: 20, height: 4).last).to include("Reset the counter?")
  end

  it "widgets: the hints name d, the key of the reset modal" do
    expect(run_example("widgets").first).to include("d resets")
  end

  it "every example shows its quit key at 80x24" do
    quit_keys = {"hello" => "q to quit", "form" => "esc quits", "textarea" => "esc quits"}
    hidden = (Dir.children(examples_dir) - ["gallery"]).reject do |name|
      plain_terminal { run_example(name) }.first.include?(quit_keys.fetch(name, "q quits"))
    end

    expect(hidden).to be_empty
  end

  it "audio: the quit key shows at 80x24 without an audio player too" do
    player = instance_double(Charming::Audio::Player, available?: false, playing?: false)
    allow(Charming::Audio::Player).to receive(:new).and_return(player)

    expect(run_example("audio").first).to include("No audio player").and include("q quits")
  end

  it "form: required name blocks the submit until filled" do
    frames = run_example("form", keystroke("ctrl+s"), *type("Ada"), keystroke("ctrl+s"))

    expect(frames[1]).to include("not saved yet")
    expect(frames.last).to include("saved:").and include("Ada").and include("esc quits") # the long values do not push it out
  end

  it "select: enter opens the dropdown and picks with enter" do
    frames = run_example("select", keystroke("enter"), keystroke("down"), keystroke("enter"))

    expect(frames[0]).not_to include("magenta")
    expect(frames[1]).to include("magenta") # the open option list
    expect(frames.last).to include("picked: green").and not_include("magenta")
  end

  it "tree: expands a branch with right" do
    frames = run_example("tree", keystroke("right"))

    expect(frames.last).to include("▾")
  end

  it "tree: the pick shows at 80 columns" do
    frames = run_example("tree", keystroke("down"), keystroke("down"), keystroke("enter"))

    expect(frames.last).to include("picked: README.md")
  end

  it "textarea: typing edits, the status counts lines, and escape quits" do
    frames = run_example("textarea", *type("hi"), keystroke("enter"), keystroke("escape"), quit: false)

    expect(frames.last).to include("hi").and include("2 lines, 3 chars")
  end

  it "shell: the palette and the layout's sidebar navigate to another screen" do
    frames = run_example("shell", keystroke("ctrl+p"), *type("about"), keystroke("enter"))

    expect(frames.first).to include("Home screen")
    expect(frames.last).to include("About screen")

    frames = run_example("shell", click(4, 3))
    expect(frames.last).to include("About screen").and include("> ● About")
  end

  it "shell: About shows its quit key, after its own command too" do
    about = click(4, 3)
    expect(run_example("shell", about).last).to include("About screen").and include("q quits")

    frames = run_example("shell", about, keystroke("ctrl+p"), *type("shout"), keystroke("enter"))
    expect(frames.last).to include("ran from the palette").and include("q quits")
  end

  it "sidebar_animation: s closes the sidebar over spring frames" do
    app = example_app("sidebar_animation").new
    frames = animate(build_controller(SidebarAnimationDemo::HomeController, app: app), "s")
    columns = frames.map { |frame| frame.lines[1].index("Home screen") }

    expect(frames.first).to include("Menu")
    expect(columns.first(2)).to eq([24, 24]) # the key starts the timer, the timer moves the content
    expect(columns.uniq.length).to be > 5
    expect(columns.last).to eq(2)
    expect(frames.last).not_to include("Menu")
  end

  it "sidebar_animation: a closed sidebar does not navigate" do
    frames = run_example("sidebar_animation", keystroke("s"), keystroke("down"), keystroke("enter"))

    expect(frames.last).to include("Home screen")
  end

  # run_app plays no timer tick between two events: there the sidebar is still
  # closing, with its pane; animate closes it for good.
  it "sidebar_animation: a closed or closing sidebar keeps its highlight, an open one moves it" do
    app = example_app("sidebar_animation").new
    home = build_controller(SidebarAnimationDemo::HomeController, app: app)
    animate(home, "s")
    press(home, "down")
    expect(animate(home, "s").last).to include(">   Home") # no ●: this controller has no route

    moves = [*%w[down j end page_down].map { |key| keystroke(key) }, scroll(4, 3, :down), click(4, 3)]
    moves.each do |move|
      frame = run_example("sidebar_animation", keystroke("s"), move, keystroke("s")).last
      expect(frame).to include("> ● Home", "Home screen"), "#{move}:\n#{frame}"
    end

    expect(run_example("sidebar_animation", keystroke("down")).last).to include(">   About")
    expect(run_example("sidebar_animation", click(4, 3)).last).to include("About screen")
  end

  it "animation: b bounces the ball across over spring frames" do
    app = example_app("animation").new
    frames = animate(build_controller(AnimationDemo::DemoController, app: app), "b")
    columns = frames.map { |frame| frame.lines[12].index("●") }

    expect(columns.first(2)).to eq([2, 2]) # the key starts the timer, the timer moves the ball
    expect(columns.uniq.length).to be > 5
    expect(columns.last).to eq(76) # settled 4 columns from the right edge
  end

  it "animation: draws nothing on an empty area, the ball from 1x1 up" do
    example_app("animation")
    drawn = lambda do |width, height|
      area = RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: width, height: height)
      draw_text(width: 10, height: 5) { |frame, _| AnimationDemo::ShowView.new(x: 2.0).draw(frame, area) }.strip
    end

    expect([drawn.call(0, 5), drawn.call(5, 0), drawn.call(0, 0)]).to all(be_empty)
    expect(drawn.call(1, 1)).to eq("●")
  end

  it "animation: an app started at 0x0 shows its screen after the resize, with no key" do
    frames = run_example("animation", resize(40, 10), width: 0, height: 0)

    expect(frames.last).to include("bounce the ball").and include("●")
  end

  it "image: falls back to text without Kitty graphics" do
    frames = plain_terminal { run_example("image") }

    expect(frames.first).to include("protocol: none").and include("This terminal has no")
  end

  it "image: records the Kitty transmission instead of writing it to the terminal" do
    saved = ENV.to_h.slice("FORCE_KITTY", "NO_COLOR")
    ENV["FORCE_KITTY"] = "1"
    ENV.delete("NO_COLOR")
    frames = nil

    expect { frames = run_example("image") }.not_to output.to_stdout
    expect(frames.first).to include("protocol: kitty")
    expect(frames.escapes.map(&:payload)).to contain_exactly(start_with("\e_G"))
  ensure
    %w[FORCE_KITTY NO_COLOR].each { |key| ENV[key] = saved[key] }
  end

  it "audio: boots and renders the player indicator" do
    frames = run_example("audio")

    expect(frames.first).to include("■ chime.wav")
  end

  it "audio: loads without writing a file, then plays one of its own next to another user's" do
    played = []
    player = instance_double(Charming::Audio::Player, available?: true, playing?: false)
    allow(player).to receive(:play) do |path|
      GC.start # a Tempfile nobody holds deletes its file
      played << [path, File.binread(path)]
    end
    allow(Charming::Audio::Player).to receive(:new).and_return(player)
    allow(Ratacharm).to receive(:run)

    foreign_tmpdir do |dir|
      load File.join(examples_dir, "audio", "app.rb") # example_app may have loaded it before
      expect(Dir.children(dir)).to match_array(ForeignTmpdir::CHIMES)

      # Shorter than IO's 8 KB buffer: a file left open would still be empty.
      allow(AudioDemo).to receive(:build_wav).and_wrap_original { |build_wav| build_wav.call(seconds: 0.1) }
      run_app(AudioDemo::Application.new, keystroke("p"), keystroke("p"))
      expect(played.map(&:last)).to eq([AudioDemo.build_wav] * 2)
      expect(played.map(&:first).uniq.length).to eq(1)
    end
  end

  it "audio: every way out stops a beep still playing, and only that" do
    player = instance_double(Charming::Audio::Player, available?: true, playing?: true, stop: nil)
    allow(Charming::Audio::Player).to receive(:new).and_return(player)
    %w[q ctrl+c].each { |way_out| run_example("audio", keystroke(way_out), quit: false) }
    expect(player).to have_received(:stop).twice

    allow(player).to receive(:playing?).and_return(false)
    run_example("audio")
    expect(player).to have_received(:stop).twice
  end
end
