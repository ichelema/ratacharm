# frozen_string_literal: true

require "spec_helper"

module TestHelperSpec
  class CountView < Ratacharm::View
    def draw(frame, area) = frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "marks=#{marks}"), area)
  end

  class SizeView < Ratacharm::View
    def draw(frame, area) = frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "#{area.width}x#{area.height}"), area)
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    key "x", :mark
    key "ctrl+backslash", :mark
    key "ctrl+square_close", :mark
    key "e", :effects
    key "b", :boom
    key "y", :bytes
    key "u", :errno

    def show = draw(CountView.new(marks: @marks.to_i))

    def mark
      @marks = @marks.to_i + 1
      show
    end

    def effects
      copy("https://example.com/test-fixture")
      notify("Copied!")
      set_title("links - test")
      bell
      show
    end

    def boom = raise(ArgumentError, "kaboom")

    def bytes = raise("caf\xC3\xA9 \xFF".b)

    def errno = raise(Errno::EACCES, "caf\xE9.txt".dup.force_encoding(Encoding::US_ASCII))
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end

  # A focused input under a "space" binding: on a terminal the space is text.
  class TodoController < Charming::Controller
    include Ratacharm::ControllerHelpers

    key "space", :toggle_done
    slot(:item) { Ratacharm::Components::TextInput.new }

    attr_reader :toggles

    def show = draw(item)

    def toggle_done
      @toggles = @toggles.to_i + 1
      show
    end
  end

  module Notes
    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      slot(:editor) { Ratacharm::Components::TextArea.new }

      def show = draw(editor)
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end

  # An app that never quits: it takes ctrl+c over.
  module Bound
    class HomeController < Charming::Controller
      key "ctrl+c", :show
      key "b", :boom

      def show = Charming::Response.render("bound")

      def boom = raise(ArgumentError, "kaboom")
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end
end

RSpec.describe Ratacharm::TestHelper do
  def data(event) = [event.type, event.data]

  it "builds keystrokes with Charming's key names and modifiers" do
    expect(data(keystroke("j"))).to eq(["key", {code: "j", modifiers: []}])
    expect(data(keystroke("ctrl+p"))).to eq(["key", {code: "p", modifiers: ["ctrl"]}])
    expect(data(keystroke("Control+Alt+x"))).to eq(["key", {code: "x", modifiers: %w[ctrl alt]}])
    expect(data(keystroke("escape"))).to eq(["key", {code: "esc", modifiers: []}])
    expect(data(keystroke("space"))).to eq(["key", {code: " ", modifiers: []}])
    expect(data(keystroke("shift+tab"))).to eq(["key", {code: "back_tab", modifiers: ["shift"]}])
    expect(data(keystroke("+"))).to eq(["key", {code: "+", modifiers: []}])
    expect(data(keystroke("ctrl++"))).to eq(["key", {code: "+", modifiers: ["ctrl"]}])
  end

  it "injects Charming's names for ctrl+\\ and ctrl+], so their bindings fire" do
    frames = run_app(TestHelperSpec::Application.new, keystroke("ctrl+backslash"), keystroke("ctrl+square_close"), width: 10, height: 1)

    expect(frames.last).to eq("marks=2   \n")
  end

  it "builds the KeyEvent the Backend reads for the same keystroke" do
    names = ["space", " ", "enter", "return", "alt+enter", "tab", "shift+tab", "escape", "ctrl+a",
      "ctrl+shift+a", "ctrl+p", "ctrl++", "+", "alt+x", "G", "a", "f5", "ctrl+backslash"]
    backend = Ratacharm::TestHelper::HeadlessBackend.new
    read = Ratacharm::TestHelper.headless(80, 24) do
      RatatuiRuby.clear_events # the queue is global: another spec's leftover would shift every read
      names.map do |name|
        RatatuiRuby.inject_test_event(*data(keystroke(name)))
        backend.read_event
      end
    end

    expect(names.zip(names.map { |name| key_event(name) })).to eq(names.zip(read))
    expect(key_event("ctrl++")).to have_attributes(key: :+, char: nil, ctrl: true)
  end

  it "types into a focused input on space, as on a terminal, without firing a space binding" do
    controller = build_controller(TestHelperSpec::TodoController, app: TestHelperSpec::Application.new)
    controller.dispatch(:show)

    expect(press_sequence(controller, %w[b u y space m i l k])).to render_text("buy milk")
    expect(controller.toggles).to be_nil
  end

  it "passes a ready KeyEvent to press and press_sequence unchanged" do
    ready = Charming::Events::KeyEvent.new(key: :space, char: nil)
    controller = build_controller(TestHelperSpec::TodoController, app: TestHelperSpec::Application.new)
    received = []
    controller.define_singleton_method(:dispatch_key) { |event| received << event and super(event) }

    press(controller, ready)
    press_sequence(controller, [ready, "x"])

    expect(received.first(2)).to all(equal(ready))
  end

  it "types text one keystroke per character, with enter for a line break and tab for a tab" do
    expect(type("a b+").map(&:data)).to eq(["a", " ", "b", "+"].map { |code| {code: code, modifiers: []} })
    expect(keystroke("\n")).to eq(keystroke("enter"))
    expect(type("a\nb\tc\rd").map(&:data)).to eq([{code: "a", modifiers: []}, keystroke("enter").data,
      {code: "b", modifiers: []}, keystroke("tab").data, {code: "c", modifiers: []}, keystroke("enter").data,
      {code: "d", modifiers: []}])
  end

  it "breaks the line in a text area on a typed newline" do
    frames = run_app(TestHelperSpec::Notes::Application.new, *type("one\ntwo"), width: 10, height: 3)

    expect(frames.last.lines.first(2).map(&:rstrip)).to eq(%w[one two])
  end

  it "builds mouse, paste, and resize events" do
    expect(data(click(1, 2))).to eq(["mouse", {kind: "down", button: "left", x: 1, y: 2, modifiers: []}])
    expect(data(release(1, 2, button: :right))).to eq(["mouse", {kind: "up", button: "right", x: 1, y: 2, modifiers: []}])
    expect(data(drag(3, 4))).to eq(["mouse", {kind: "drag", button: "left", x: 3, y: 4, modifiers: []}])
    expect(data(scroll(0, 0, :up))).to eq(["mouse", {kind: "scroll_up", button: "none", x: 0, y: 0, modifiers: []}])
    expect(data(paste("hi"))).to eq(["paste", {content: "hi"}])
    expect(data(resize(10, 5))).to eq(["resize", {width: 10, height: 5}])
  end

  it "draws arbitrary widgets headless" do
    text = draw_text(width: 8, height: 2) { |frame, area| frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "hey"), area) }

    expect(text).to eq("hey     \n        \n")
  end

  # Ratacharm::Backend writes them to stdout: the clipboard, notifications and
  # title of whoever runs rspec.
  it "records the app's out-of-band escapes in order, without writing them to the terminal" do
    frames = nil

    expect { frames = run_app(TestHelperSpec::Application.new, keystroke("e"), width: 10, height: 1) }
      .not_to output.to_stdout
    expect(frames.last).to eq("marks=0   \n")
    expect(frames.escapes.map(&:payload)).to eq([
      Charming::Escape.clipboard("https://example.com/test-fixture"),
      Charming::Escape.notification("Copied!"),
      Charming::Escape.title("links - test"),
      Charming::Escape.bell
    ].map(&:payload))
    expect(frames.escapes.first.payload).to start_with("\e]52;c;")
  end

  # Charming traps them when the backend answers suspend: ctrl+z and fg brought
  # the app up on the real terminal of whoever runs rspec.
  it "leaves ctrl+z and fg to the shell, never trapping TSTP or CONT" do
    allow(Signal).to receive(:trap).and_call_original

    run_app(TestHelperSpec::Application.new, width: 10, height: 1)

    expect(Signal).to have_received(:trap).with("INT", any_args).at_least(:once) # the spy sees Runtime's traps
    expect(Signal).not_to have_received(:trap).with("TSTP", any_args)
    expect(Signal).not_to have_received(:trap).with("CONT", any_args)
  end

  # It opened /dev/tty in every run and, on a terminal left raw, would answer the
  # resizes of whoever runs rspec.
  it "asks nothing of the terminal of whoever runs rspec" do
    tty = instance_double(IO, tty?: true, echo?: false, wait_readable: nil, ioctl: 0)
    allow(IO).to receive(:for_fd).and_call_original
    allow(IO).to receive(:for_fd).with(0, autoclose: false).and_return(tty)
    allow(Signal).to receive(:trap).and_call_original

    run_app(TestHelperSpec::Application.new, width: 10, height: 1)

    expect(IO).not_to have_received(:for_fd).with(0, autoclose: false)
    expect(Signal).not_to have_received(:trap).with("WINCH", any_args)
  end

  # Charming's at_exit hook held every Runtime, with its app and frames, until the process exited.
  it "lets each run_app's runtime be collected once it returns" do
    live = -> { GC.start.then { ObjectSpace.each_object(Charming::Runtime).count } }
    before = live.call

    20.times { run_app(TestHelperSpec::Application.new, width: 10, height: 1) }

    expect(live.call - before).to be < 5 # conservative GC may keep a few
  end

  it "runs the app on the given events only, not on events a crashed run left queued" do
    RatatuiRuby.inject_test_event("key", {code: "x", modifiers: []})

    expect(run_app(TestHelperSpec::Application.new, keystroke("x"), width: 10, height: 1).last).to eq("marks=1   \n")
  end

  # Ratacharm::Backend waits on a tty crossterm holds in raw mode; a shell left
  # raw by a killed app would hide the injected events from it. Nor does the
  # test terminal get the mouse modes the Backend sets on a terminal it started.
  it "never waits on a terminal, even one left in raw mode, nor sets its mouse modes", skip: Gem.win_platform? && "needs a POSIX PTY" do
    require "pty"
    master, slave = PTY.open
    slave.raw!
    allow(IO).to receive(:for_fd).and_call_original
    allow(IO).to receive(:for_fd).with(0, autoclose: false).and_return(slave)
    frames = nil

    expect { frames = run_app(TestHelperSpec::Application.new, keystroke("x"), width: 10, height: 1, timeout: 2) }
      .not_to output.to_stdout
    expect(frames.last).to eq("marks=1   \n")
    expect(frames.escapes).to be_empty
  ensure
    [master, slave].each { it&.close }
  end

  describe "a run that ends on Charming's ErrorScreen" do
    def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    # A thread bounds the run: without run_app's timeout: it would hang rspec.
    def bounded_run_app(...)
      runner = Thread.new { run_app(...) }
      runner.report_on_exception = false
      runner.join(3) || raise("run_app ignored timeout:") # join raises the run's error
    ensure
      runner.kill.join if runner&.alive? # join re-raises a finished thread's error
    end

    # The trailing ctrl+c only dismissed that screen: run_app hung until
    # timeout: and raised Timeout::Error, the app's error left in the logger.
    it "raises the app's error at once, with the last frame in its message" do
      started = now

      expect { run_app(TestHelperSpec::Application.new, keystroke("b"), width: 50, height: 14) }
        .to raise_error(ArgumentError, /\Akaboom\n\nLast frame:\n.*kaboom/m) { |error| expect(error.backtrace.first).to include("boom") }
      expect(now - started).to be < 1
      expect(RatatuiRuby.terminal_active?).to be_falsy
    end

    # A message read as bytes met the box drawing of the frame: run_app raised
    # Encoding::CompatibilityError instead, and the app's error was lost. A C
    # locale's Latin-1 file name came out as a message that is not valid UTF-8.
    it "raises the app's error whose message is not UTF-8, read as UTF-8 next to the last frame" do
      expect { run_app(TestHelperSpec::Application.new, keystroke("y"), width: 50, height: 14) }
        .to raise_error(RuntimeError, /\Acafé \u{FFFD}\n\nLast frame:\n.*café \u{FFFD}/m)
      expect { run_app(TestHelperSpec::Application.new, keystroke("u"), width: 50, height: 14) }
        .to raise_error(Errno::EACCES, /\APermission denied - caf\u{FFFD}\.txt\n\nLast frame:\n.*caf\u{FFFD}\.txt/m)
    end

    it "stops an app that binds ctrl+c with Timeout::Error after timeout:, also on the ErrorScreen" do
      started = now

      expect { bounded_run_app(TestHelperSpec::Bound::Application.new, width: 10, height: 1, timeout: 0.2) }.to raise_error(Timeout::Error)
      expect { bounded_run_app(TestHelperSpec::Bound::Application.new, keystroke("b"), width: 50, height: 14, timeout: 0.2) }.to raise_error(Timeout::Error)
      expect(now - started).to be < 2
      expect(RatatuiRuby.terminal_active?).to be_falsy
    end
  end

  it "restores the terminal even when the block raises" do
    expect { draw_text { raise "boom" } }.to raise_error("boom")
    expect(RatatuiRuby.terminal_active?).to be_falsy
  end

  it "keeps render_text/render_match working on string bodies (ANSI stripped)" do
    response = Charming::Response.render("\e[1mbold\e[0m text")

    expect(response).to render_text("bold text")
    expect(response).to render_match(/bold\s+text/)
    expect(response).not_to render_text("missing")
  end

  # include? and match? raised Encoding::CompatibilityError on such a body.
  it "reads a string body read as bytes or in a C locale as UTF-8" do
    response = Charming::Response.render("\e[1mcaf\xC3\xA9\e[0m au lait".b) # File.binread, HTTP bodies

    expect(response).to render_text("café au lait")
    expect(response).to render_match(/café/)
    expect(Charming::Response.render(String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII))).to render_text("café") # File.read in a C locale
  end

  it "draws Ratacharm bodies at the matchers' width:/height:, 80x24 by default" do
    response = Charming::Response.render(TestHelperSpec::SizeView.new)

    expect(response).to render_text("20x3", width: 20, height: 3)
    expect(response).to render_match(/\A20x3 /, width: 20, height: 3)
    expect(response).to render_text("80x24").and render_match(/\A80x24 /)
  end

  it "reports the drawn body on a failed render_text or render_match" do
    response = Charming::Response.render(->(frame) { frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "shown"), frame.area) })

    [render_text("absent", width: 10, height: 1), render_match(/absent/, width: 10, height: 1)].each do |matcher|
      expect(matcher.matches?(response)).to be false
      expect(matcher.failure_message).to include("shown")
    end
  end
end
