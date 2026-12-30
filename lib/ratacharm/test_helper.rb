# frozen_string_literal: true

require "ratacharm"
require "charming/test_helper"
require "timeout"

module Ratacharm
  # Test ergonomics for Ratacharm apps: everything Charming::TestHelper offers
  # (build_controller, press, press_sequence, navigate_to), a key_event that
  # builds the events Ratacharm's Backend reads, plus drawing on RatatuiRuby's
  # headless test terminal — no TTY needed.
  #
  #   require "ratacharm/test_helper"
  #
  #   RSpec.describe HomeController do
  #     include Ratacharm::TestHelper
  #
  #     it "greets on enter" do
  #       expect(press(build_controller(HomeController), "enter")).to render_text("Hello")
  #     end
  #
  #     it "runs end to end" do
  #       frames = run_app(MyApp::Application.new, keystroke("j"), click(2, 3))
  #       expect(frames.last).to include("> second")
  #     end
  #   end
  #
  # Helpers:
  # - `screen_text(body, width:, height:)` — draws a Response, View, Component, or
  #   string body and returns the buffer as text (one line per row)
  # - `draw_text(width:, height:) { |frame, area| ... }` — draws anything
  # - `run_app(app, *events, width:, height:)` — the real Charming::Runtime with
  #   Ratacharm's backend and renderer, fed terminal events; returns every
  #   repainted frame as text and quits with ctrl+c (unless the app binds it:
  #   then the run ends with Timeout::Error after `timeout:`). A run that ends
  #   on Charming's ErrorScreen raises the app's error, with the last frame,
  #   unless a `q` quits that screen;
  #   `frames.escapes` holds, in order, the out-of-band escapes (copy, notify,
  #   set_title, bell, image transmits), which never reach the terminal
  # - terminal events for run_app: `keystroke("ctrl+p")`, `type("hello")`,
  #   `click(x, y)`, `release(x, y)`, `drag(x, y)`, `scroll(x, y, :up)`,
  #   `paste("text")`, `resize(width, height)`
  #
  # The render_text / render_match matchers also accept Ratacharm bodies (they
  # draw them at 80x24, or pass width:/height:).
  #
  # Limitation: RatatuiRuby's event injection accepts ASCII characters only (a
  # non-ASCII code reaches the app as :null); real terminal input is unaffected.
  module TestHelper
    include Charming::TestHelper

    # Charming key names → crossterm codes for injection. A terminal sends Enter
    # and Tab for "\n", "\r" and "\t", never the control characters.
    CODES = {"escape" => "esc", "space" => " ", "return" => "enter", "backslash" => "\\", "square_close" => "]",
             "\n" => "enter", "\r" => "enter", "\t" => "tab"}.freeze

    # One injectable terminal event (RatatuiRuby.inject_test_event arguments).
    TerminalEvent = Data.define(:type, :data)

    # The KeyEvent the Backend reads for keystroke(description), so press and
    # press_sequence see what the app sees: "space" carries " ", enter and tab
    # carry "\n" and "\t", ctrl chords carry no char. Charming's own key_event
    # does none of this, and raised NoMethodError on "+" and "ctrl++".
    def key_event(description)
      Backend.new.send(:key_event, RatatuiRuby::Event::Key.new(**keystroke(description).data))
    end

    module_function

    def screen_text(body, width: 80, height: 24)
      body = body.body if body.is_a?(Charming::Response)
      headless(width, height) do
        Renderer.new.render(body)
        RatatuiRuby.get_buffer_content
      end
    end

    # Yields the same ClippedFrame production views draw on.
    def draw_text(width: 80, height: 24)
      headless(width, height) do
        RatatuiRuby.draw { |frame| yield ClippedFrame.new(frame), frame.area }
        RatatuiRuby.get_buffer_content
      end
    end

    def run_app(application, *events, width: 80, height: 24, quit: true, timeout: 5)
      renderer = RecordingRenderer.new
      backend = HeadlessBackend.new
      renderer.frames.escapes = backend.escapes
      headless(width, height) do
        RatatuiRuby.clear_events # the queue is global: a crashed run leaves its events unread
        (events.flatten + (quit ? [keystroke("ctrl+c")] : [])).each do |event|
          RatatuiRuby.inject_test_event(event.type, event.data)
        end
        error = Timeout.timeout(timeout) do
          HeadlessRuntime.new(application, backend: backend, renderer: renderer).tap(&:run).failure
        end
        # Same class and backtrace; an error class that overrides message keeps its own.
        # The message reads as UTF-8: one read as bytes could not join the frame.
        raise error.exception("#{Ansi.utf8(error.message)}\n\nLast frame:\n#{renderer.frames.last}") if error
      end
      renderer.frames
    end

    # "j", "G", "enter", "ctrl+p", "shift+tab", "alt+x", "f5", "space", "escape", "+".
    def keystroke(description)
      head, _, name = description.to_s.rpartition("+")
      head, name = head.chomp("+"), "+" if name.empty? # "+" and "ctrl++"
      modifiers = head.split("+").map { |m| (m.downcase == "control") ? "ctrl" : m.downcase }
      code = CODES.fetch(name, name)
      code = "back_tab" if code == "tab" && modifiers.include?("shift")
      TerminalEvent.new(type: "key", data: {code: code, modifiers: modifiers})
    end

    # One keystroke per character (ASCII only, see the limitation above).
    def type(text)
      text.each_char.map { |char| keystroke(char) }
    end

    def click(x, y, button: :left)
      mouse("down", x, y, button)
    end

    def release(x, y, button: :left)
      mouse("up", x, y, button)
    end

    def drag(x, y, button: :left)
      mouse("drag", x, y, button)
    end

    def scroll(x, y, direction = :down)
      mouse("scroll_#{direction}", x, y, :none)
    end

    def paste(text)
      TerminalEvent.new(type: "paste", data: {content: text})
    end

    def resize(width, height)
      TerminalEvent.new(type: "resize", data: {width: width, height: height})
    end

    def mouse(kind, x, y, button)
      TerminalEvent.new(type: "mouse", data: {kind: kind, button: button.to_s, x: x, y: y, modifiers: []})
    end

    # Runs the block on a fresh headless terminal of the given size.
    def headless(width, height)
      RatatuiRuby.restore_terminal if RatatuiRuby.terminal_active?
      RatatuiRuby.init_test_terminal(width, height)
      yield
    ensure
      RatatuiRuby.restore_terminal if RatatuiRuby.terminal_active?
    end

    # Text of any response body: strings lose their ANSI codes, Ratacharm bodies
    # are drawn headless.
    def body_text(body, width: 80, height: 24)
      body = body.body if body.is_a?(Charming::Response)
      return Ansi.strip(Ansi.utf8(body)) if body.is_a?(String)

      screen_text(body, width: width, height: height)
    end

    # run_app's backend: the headless terminal has no tty to wait on, and
    # inject_test_event's queue lives inside poll_event. Out-of-band escapes
    # are recorded, like Charming's MemoryBackend, not written to stdout.
    # Without suspend/resume the Runtime traps neither SIGTSTP nor SIGCONT:
    # ctrl+z and fg stop rspec like any process, and resume never opens the
    # real terminal. Without the resize handlers it does not trap SIGWINCH, which
    # tells of the terminal of whoever runs the specs.
    class HeadlessBackend < Backend
      undef_method :suspend, :resume, :install_resize_handler, :restore_resize_handler

      attr_reader :escapes

      def initialize
        super
        @escapes = []
      end

      def write_escape(sequence)
        @escapes << sequence
      end

      private

      def poll(timeout) = RatatuiRuby.poll_event(timeout: timeout)
    end

    # run_app's runtime: Charming's at_exit hook would keep every run, with its
    # app and frames, alive until the process exits; headless already restores
    # the test terminal. On the ErrorScreen a ctrl+c only dismisses the error;
    # here an unbound one (run_app's trailing ctrl+c, or the spec's) quits there
    # too and keeps the error in failure, for run_app to raise.
    class HeadlessRuntime < Charming::Runtime
      attr_reader :failure

      private

      def install_exit_hook = nil

      def process_error_event(event)
        return super unless unbound_interrupt?(event)

        @failure = @error
        :quit
      end
    end

    # run_app's result: every repainted frame, plus the escapes the app emitted.
    class Frames < Array
      attr_accessor :escapes
    end

    # Renderer that snapshots the buffer after every repaint.
    class RecordingRenderer < Renderer
      attr_reader :frames

      def initialize
        super
        @frames = Frames.new
      end

      def render(body)
        super
        @frames << RatatuiRuby.get_buffer_content
      end
    end
  end
end

if defined?(RSpec)
  # Charming's matchers coerce the body with to_s; these draw Ratacharm bodies
  # first, and keep the ANSI-stripped behavior for string bodies.
  RSpec::Matchers.define :render_text do |expected, width: 80, height: 24|
    match do |response|
      response.respond_to?(:body) &&
        Ratacharm::TestHelper.body_text(response.body, width: width, height: height).include?(expected)
    end
    failure_message do |response|
      body = response.respond_to?(:body) ? Ratacharm::TestHelper.body_text(response.body, width: width, height: height) : response.inspect
      "expected response body to include #{expected.inspect}, got:\n#{body}"
    end
  end

  RSpec::Matchers.define :render_match do |pattern, width: 80, height: 24|
    match do |response|
      response.respond_to?(:body) &&
        Ratacharm::TestHelper.body_text(response.body, width: width, height: height).match?(pattern)
    end
    failure_message do |response|
      body = response.respond_to?(:body) ? Ratacharm::TestHelper.body_text(response.body, width: width, height: height) : response.inspect
      "expected response body to match #{pattern.inspect}, got:\n#{body}"
    end
  end
end
