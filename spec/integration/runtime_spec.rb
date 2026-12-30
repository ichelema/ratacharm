# frozen_string_literal: true

require "spec_helper"

# End to end: the real Charming::Runtime with Ratacharm's backend and renderer on
# RatatuiRuby's headless terminal, fed terminal events (crossterm's own queue).
module RuntimeSpecApps
  Rect = RatatuiRuby::Layout::Rect

  # One TextInput, one List, and a log line; bindings for space, G, and ctrl+p.
  module Keys
    class ShowView < Ratacharm::View
      def panes(area)
        {name: Rect.new(x: 0, y: 1, width: area.width, height: 1),
         list: Rect.new(x: 0, y: 3, width: area.width, height: 5)}
      end

      def draw(frame, area)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
        name.draw(frame, panes(area)[:name])
        list.draw(frame, panes(area)[:list])
      end
    end

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      key "space", :mark_space
      key "G", :mark_g
      key "ctrl+p", :mark_ctrl_p, scope: :global
      on_submit :name, :submitted
      on_select :list, :picked
      slot(:name) { Ratacharm::Components::TextInput.new(placeholder: "name") }
      slot(:list) { Ratacharm::Components::List.new(items: %w[alpha beta gamma]) }

      def show
        @log ||= []
        draw ShowView.new(name: name, list: list, log: @log.join(","))
      end

      def mark_space = (@log << "space") && show

      def mark_g = (@log << "G") && show

      def mark_ctrl_p = (@log << "ctrl+p") && show

      def submitted(value) = (@log << "submit=#{value}") && show

      def picked(item) = (@log << "pick=#{item}") && show
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end

  # A Button that counts activations; no explicit focus_ring.
  module Clicks
    class ShowView < Ratacharm::View
      def panes(_area) = {button: Rect.new(x: 2, y: 1, width: 12, height: 1)}

      def draw(frame, area)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "count=#{count} focus=#{focus_name}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
        button.draw(frame, panes(area)[:button])
      end
    end

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      on_select :button, :bump
      slot(:button) { Ratacharm::Components::Button.new(label: "[ press ]") }

      def show
        @count ||= 0
        draw ShowView.new(button: button, count: @count, focus_name: focus.current.inspect)
      end

      def bump(_ = nil) = (@count += 1) && show
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end

  # An action that raises on "x", on "y" with a truncated truecolor SGR in the message, on "b"
  # with a message read as bytes, on "e" with an Errno on a file name read in a C locale, and on
  # "m" with the app's error; so does every show with fail_on_show.
  module Errors
    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      key "x", :explode
      key "y", :explode_sgr
      key "b", :explode_bytes
      key "e", :explode_errno
      key "m", :explode_mixed

      def show
        raise application.error if application.fail_on_show

        draw(Ratacharm::View.new.tap { |v| v.define_singleton_method(:draw) { |f, a| f.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "fine"), a) } })
      end

      def explode = raise("kaboom")

      def explode_sgr = raise("\e[38;2;255mboom")

      def explode_bytes = raise("caf\xC3\xA9 \xFF".b)

      def explode_errno = raise(Errno::EACCES, "caf\xC3\xA9.txt".dup.force_encoding(Encoding::US_ASCII))

      def explode_mixed = raise(application.error)
    end

    class Application < Charming::Application
      attr_accessor :error, :fail_on_show

      routes { root "home#show" }
    end
  end

  # [LEFT] and [RIGHT] side by side, each on half the screen; "x" raises.
  module ErrorResize
    class ShowView < Ratacharm::View
      def panes(area)
        half = area.width / 2
        {left: Rect.new(x: 0, y: 0, width: half, height: 1),
         right: Rect.new(x: half, y: 0, width: area.width - half, height: 1)}
      end

      def draw(frame, area)
        left.draw(frame, panes(area)[:left])
        right.draw(frame, panes(area)[:right])
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "shows=#{shows} pressed=#{pressed}"), Rect.new(x: 0, y: 1, width: area.width, height: 1))
      end
    end

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      key "x", :explode
      on_select :left, :press_left
      on_select :right, :press_right
      slot(:left) { Ratacharm::Components::Button.new(label: "[LEFT]") }
      slot(:right) { Ratacharm::Components::Button.new(label: "[RIGHT]") }

      def show
        @shows = @shows.to_i + 1
        draw ShowView.new(left: left, right: right, shows: @shows, pressed: @pressed.inspect)
      end

      def explode = raise("kaboom")

      def press_left(_ = nil) = (@pressed = "LEFT") && show

      def press_right(_ = nil) = (@pressed = "RIGHT") && show
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end

  # No routes at all: Charming's built-in welcome screen.
  module Welcome
    class Application < Charming::Application
    end
  end

  # Two screens, navigate on "n"; a timer and a task that finish the run.
  module Flow
    class LabelView < Ratacharm::View
      def draw(frame, area) = frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: label), area)
    end

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      key "n", :go
      def show = draw(LabelView.new(label: "home screen"))

      def go = navigate(:other)
    end

    class OtherController < Charming::Controller
      include Ratacharm::ControllerHelpers

      timer :tick, every: 0.01, action: :tick
      on_task :work, action: :worked

      def show
        @ticks ||= 0
        draw LabelView.new(label: "other ticks=#{@ticks} task=#{@result || "-"}")
      end

      def screen_entered = run_task(:work) { 21 * 2 }

      def worked
        @result = event.value
        show
      end

      def tick
        @ticks += 1
        (@ticks >= 3 && @result) ? quit : show
      end
    end

    class Application < Charming::Application
      routes do
        root "home#show"
        screen :other, "other#show"
      end
    end
  end

  # The given view, whose draw raises: Charming rescues string views inside the
  # action, Ratacharm views fail later, at draw time.
  module DrawErrors
    class RaisingView < Ratacharm::View
      def draw(_frame, _area) = raise(error)
    end

    # draw misspelled, in a view and in a component.
    class TypoView < Ratacharm::View
      def drow(frame, area) = nil
    end

    class TypoComponent < Ratacharm::Component
      def drow(frame, area) = nil
    end

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      def show = draw(application.view)
    end

    class Application < Charming::Application
      attr_accessor :view

      routes { root "home#show" }
    end

    def self.app(view) = Application.new.tap { |app| app.view = view }
  end

  # coalesce_input: a held key's auto-repeat burst reaches the app once.
  module Coalesce
    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      key "j", :press_j
      key "k", :press_k

      def show
        @presses ||= +""
        draw Flow::LabelView.new(label: "presses=#{@presses}")
      end

      def press_j = (@presses << "j") && show

      def press_k = (@presses << "k") && show
    end

    class Application < Charming::Application
      coalesce_input true
      routes { root "home#show" }
    end
  end
end

RSpec.describe "Ratacharm on the Charming runtime (end to end)" do
  describe "keys" do
    let(:app) { RuntimeSpecApps::Keys::Application.new }

    it "types into the focused TextInput and submits on enter" do
      frames = run_app(app, *type("hi"), keystroke("enter"), width: 40, height: 10)

      expect(frames.last).to include("log: submit=hi")
    end

    it "does not type unbound ctrl chords into the input" do
      frames = run_app(app, *type("hi"), keystroke("ctrl+a"), keystroke("enter"), width: 40, height: 10)

      expect(frames.last).to include("log: submit=hi").and not_include("submit=hia")
    end

    it "fires global bindings even while a text field is focused" do
      expect(run_app(app, keystroke("ctrl+p"), width: 40, height: 10).last).to include("log: ctrl+p")
    end

    it "matches space and uppercase-letter bindings" do
      frames = run_app(app, keystroke("tab"), keystroke("space"), keystroke("shift+G"), width: 40, height: 10)

      expect(frames.last).to include("log: space,G")
    end

    it "routes list navigation and enter to on_select" do
      frames = run_app(app, keystroke("tab"), keystroke("down"), keystroke("enter"), width: 40, height: 10)

      expect(frames.last).to include("pick=beta")
    end

    it "pastes into the focused input" do
      frames = run_app(app, paste("pasted\ntext"), keystroke("enter"), width: 40, height: 10)

      expect(frames.last).to include("submit=pastedtext")
    end
  end

  describe "mouse" do
    let(:app) { RuntimeSpecApps::Keys::Application.new }

    it "clicks focus the pane and select the row under the pointer" do
      frames = run_app(app, click(2, 5), release(2, 5), keystroke("enter"), width: 40, height: 10)

      expect(frames.last).to include("pick=gamma")
    end

    it "does not treat drags as clicks" do
      frames = run_app(app, keystroke("tab"), drag(2, 5), keystroke("enter"), width: 40, height: 10)

      expect(frames.last).to include("pick=alpha")
    end

    it "scrolls the list with the wheel" do
      frames = run_app(app, keystroke("tab"), scroll(2, 4, :down), keystroke("enter"), width: 40, height: 10)

      expect(frames.last).to include("pick=beta")
    end

    it "fires a Button once per click (the release is not a second click)" do
      app = RuntimeSpecApps::Clicks::Application.new
      frames = run_app(app, click(3, 1), release(3, 1), click(3, 1), release(3, 1), width: 30, height: 3)

      expect(frames.last).to include("count=2")
    end
  end

  it "puts Ratacharm components in Charming's implicit focus ring" do
    frames = run_app(RuntimeSpecApps::Clicks::Application.new, keystroke("enter"), width: 30, height: 3)

    expect(frames.first).to include("focus=:button")
    expect(frames.last).to include("count=1")
  end

  it "repaints at the new size on resize" do
    frames = run_app(RuntimeSpecApps::Clicks::Application.new, resize(50, 4), width: 30, height: 3)

    expect(frames.last.lines.first.chomp.length).to eq(50)
  end

  describe "error screen" do
    let(:app) { RuntimeSpecApps::Errors::Application.new }

    it "shows the error without raw escape codes" do
      frames = run_app(app, keystroke("x"), keystroke("q"), quit: false, width: 50, height: 14)

      expect(frames.last).to include("kaboom").and not_include("[0m")
    end

    it "dismisses on any key and quits on q" do
      frames = run_app(app, keystroke("x"), keystroke("z"), keystroke("x"), keystroke("q"), quit: false, width: 50, height: 14)

      expect(frames.map { |frame| frame.include?("kaboom") }).to eq([false, true, false, true])
    end

    # Ansi.text raised on the SGR while drawing the error screen: the app exited.
    it "shows an error whose message holds a truncated truecolor SGR" do
      frames = run_app(app, keystroke("y"), keystroke("q"), quit: false, width: 50, height: 14)

      expect(frames.last).to include("boom")
    end

    # Charming's error screen measured the message with UTF-8 regexps, which raised
    # inside the rescue on a message that is not UTF-8: the app exited.
    it "shows an error whose message is bytes, a stray byte as U+FFFD, until a key; q quits" do
      frames = run_app(app, keystroke("b"), keystroke("z"), keystroke("b"), keystroke("q"), quit: false, width: 50, height: 14)

      expect(frames.map { |frame| frame.include?("café \u{FFFD}") }).to eq([false, true, false, true])
    end

    it "shows an Errno whose message holds a file name read in a C locale" do
      frames = run_app(app, keystroke("e"), keystroke("q"), quit: false, width: 50, height: 14)

      expect(frames.last).to include("Errno::EACCES").and include("Permission denied - café.txt")
    end

    it "logs the message as it was raised" do
      log = StringIO.new(+"".b)
      app.logger = Logger.new(log)

      run_app(app, keystroke("b"), keystroke("q"), quit: false, width: 50, height: 14)

      expect(log.string).to include("RuntimeError: caf\xC3\xA9 \xFF".b)
    end

    # ICH-641: Charming's log line joins the message and the backtrace, and raised
    # inside the rescue on two encodings that don't mix: the app exited.
    describe "whose message and backtrace don't mix" do
      # An app that exits fails the example here: RSpec crashes while it prints
      # an error whose cause has such a backtrace.
      def run_open(app, *events)
        frames = nil
        expect { frames = run_app(app, *events, quit: false, width: 70, height: 16) }.not_to raise_error
        frames
      end

      utf8_line = "/home/jos\u00e9/app.rb:1:in 'explode'"
      c_locale_line = utf8_line.dup.force_encoding(Encoding::US_ASCII)
      named_error = ->(name, message) { Class.new(StandardError).set_temporary_name(name).new(message) }
      let(:bytes_error) { RuntimeError.new("caf\xC3\xA9".b).tap { it.set_backtrace([utf8_line]) } }

      {
        "bytes, in a folder that is not ASCII" => [RuntimeError.new("caf\xC3\xA9 \xFF".b), utf8_line, "caf\u00e9 \u{FFFD}"],
        "UTF-8, in a C locale and a folder that is not ASCII" => [RuntimeError.new("caf\u00e9"), c_locale_line, "caf\u00e9"],
        "an Errno, in a C locale and a folder that is not ASCII" => [Errno::ENOENT.new("caf\u00e9.txt"), c_locale_line, "caf\u00e9.txt"],
        "UTF-16, in an ASCII folder" => [RuntimeError.new("caf\u00e9".encode("UTF-16LE")), "/srv/app.rb:1:in 'explode'", "caf\u00e9"],
        "bytes, from a class whose name is not ASCII" => [named_error.call("Erreur r\u00e9seau", "caf\xC3\xA9 \xFF".b), "/srv/app.rb:1:in 'explode'", "Erreur r\u00e9seau"],
        "UTF-8, from a class whose name is ISO-8859-1" => [named_error.call("Erreur r\u00e9seau".encode("ISO-8859-1"), "caf\u00e9"), "/srv/app.rb:1:in 'explode'", "Erreur r\u00e9seau"],
        # These mix in the log: only the error screen raised, after Charming's log entry.
        "ASCII, from a class whose name is ISO-8859-1" => [named_error.call("Erreur r\u00e9seau".encode("ISO-8859-1"), "kaboom"), "/srv/app.rb:1:in 'explode'", "Erreur r\u00e9seau"]
      }.each do |name, (error, line, shown)|
        it "shows the error until a key, q quits, and the log gets the original bytes once (#{name})" do
          log = StringIO.new(+"".b)
          app.logger = Logger.new(log)
          app.error = error.tap { it.set_backtrace([line, line]) }

          frames = run_open(app, keystroke("m"), keystroke("z"), keystroke("m"), keystroke("q"))

          expect(frames.map { |frame| frame.include?(shown) }).to eq([false, true, false, true])
          expect(log.string.scan("#{error.class.to_s.b}: #{error.message.b}\n#{line.b}\n#{line.b}\n").size).to eq(2)
          expect(log.string.scan("ERROR -- ").size).to eq(2)
        end
      end

      it "shows the error of the first frame's action, and of the action a key runs again" do
        app.error = bytes_error
        app.fail_on_show = true

        frames = run_open(app, keystroke("z"), keystroke("q"))

        expect(frames.size).to eq(2)
        expect(frames).to all(include("RuntimeError", "caf\u00e9"))
      end

      it "shows the error of a draw" do
        frames = run_open(RuntimeSpecApps::DrawErrors.app(RuntimeSpecApps::DrawErrors::RaisingView.new(error: bytes_error)), keystroke("q"))

        expect(frames).to match([include("RuntimeError", "caf\u00e9")])
      end

      it "leaves the log line to Charming when they mix" do
        logged = []
        app.logger = Logger.new(StringIO.new, formatter: ->(_severity, _time, _program, message) { logged << message && "" })
        app.error = RuntimeError.new("caf\u00e9").tap { it.set_backtrace([utf8_line]) }

        run_app(app, keystroke("m"), keystroke("q"), quit: false, width: 70, height: 16)

        expect(logged).to eq(["RuntimeError: caf\u00e9\n#{utf8_line}"])
      end
    end

    it "shows draw errors on the first frame and after a dismissal instead of crashing" do
      frames = run_app(RuntimeSpecApps::DrawErrors.app(RuntimeSpecApps::DrawErrors::RaisingView.new(error: "draw failed")), keystroke("z"), keystroke("q"), quit: false, width: 50, height: 14)

      expect(frames.size).to eq(2)
      expect(frames).to all(include("draw failed"))
    end

    # ICH-377: NotImplementedError is a ScriptError, which a bare rescue lets through.
    {"view" => RuntimeSpecApps::DrawErrors::TypoView, "component" => RuntimeSpecApps::DrawErrors::TypoComponent}.each do |kind, view_class|
      it "shows a #{kind} without draw, on the first frame and after a dismissal, until q" do
        frames = run_app(RuntimeSpecApps::DrawErrors.app(view_class.new), keystroke("z"), keystroke("q"), quit: false)

        expect(frames.size).to eq(2)
        # The panel wraps the message.
        expect(frames).to all(include("NotImplementedError", "#{view_class}#draw(frame,", "not implemented"))
      end
    end

    it "lets exit and a LoadError out of a draw" do
      [SystemExit, LoadError].each do |error|
        app = RuntimeSpecApps::DrawErrors.app(RuntimeSpecApps::DrawErrors::RaisingView.new(error: error))

        expect { run_app(app, keystroke("q"), quit: false) }.to raise_error(error)
      end
    end

    describe "and a resize" do
      let(:app) { RuntimeSpecApps::ErrorResize::Application.new }

      it "sends clicks to the panes at the new size once a key dismisses it (wider)" do
        right = run_app(app, keystroke("x"), resize(80, 6), keystroke("z"), click(60, 0), width: 40, height: 6)
        left = run_app(RuntimeSpecApps::ErrorResize::Application.new, keystroke("x"), resize(80, 6), keystroke("z"), click(30, 0), width: 40, height: 6)

        expect(right.last).to include('pressed="RIGHT"')
        expect(left.last).to include('pressed="LEFT"')
      end

      it "sends clicks to the panes at the new size once a key dismisses it (narrower)" do
        frames = run_app(app, keystroke("x"), resize(40, 6), keystroke("z"), click(25, 0), width: 80, height: 6)

        expect(frames.last).to include('pressed="RIGHT"')
      end

      it "runs no action and keeps the error screen until a key" do
        # run_app's trailing ctrl+c raises the error only if the error screen is still up.
        expect { run_app(RuntimeSpecApps::ErrorResize::Application.new, keystroke("x"), resize(80, 6), width: 40, height: 6) }
          .to raise_error(RuntimeError, /kaboom/)

        frames = run_app(app, keystroke("x"), resize(80, 6), keystroke("z"), width: 40, height: 6)

        expect(frames.size).to eq(4)
        expect(frames[1..2]).to all(include("kaboom"))
        expect(frames[3]).to include("shows=2").and not_include("kaboom")
      end

      it "draws the error screen again at the new size, as an error raised there, and logs it once" do
        log = StringIO.new(+"".b)
        app.logger = Logger.new(log)
        frames = run_app(app, keystroke("x"), resize(70, 20), keystroke("q"), quit: false, width: 100, height: 30)
        raised_there = run_app(RuntimeSpecApps::ErrorResize::Application.new, resize(70, 20), keystroke("x"), keystroke("q"), quit: false, width: 100, height: 30)

        expect(frames.size).to eq(3)
        expect(frames.last).to include("kaboom").and eq(raised_there.last)
        expect(log.string.scan("RuntimeError: kaboom").size).to eq(1)
      end

      # ICH-376: the first frame after the error screen writes every cell.
      it "invalidates the renderer, like a resize outside the error screen" do
        expect_any_instance_of(Ratacharm::Renderer).to receive(:invalidate).once

        run_app(app, keystroke("x"), resize(40, 6), keystroke("z"), width: 40, height: 6)
      end

      it "wipes the screen before it draws the error again, not with the frame after it" do
        drawn = []
        allow(RatatuiRuby).to receive(:draw).and_wrap_original do |draw, *widget, &block|
          draw.call(*widget, &block)
          drawn << (widget.first || RatatuiRuby.get_buffer_content)
        end

        run_app(app, keystroke("x"), resize(40, 6), keystroke("q"), quit: false, width: 40, height: 6)

        error = include("kaboom")
        expect(drawn).to match([include("shows=1"), error, Ratacharm::Renderer::HIDDEN_BLANKS, be_a(RatatuiRuby::Widgets::Clear), error])
      end
    end
  end

  # ICH-376: a resize draws blanks before the frame; run_app records the frame only.
  it "records one frame per resize, on the terminal the run started" do
    expect(RatatuiRuby).to receive(:init_test_terminal).once.and_call_original
    expect(RatatuiRuby).not_to receive(:init_terminal)

    frames = run_app(RuntimeSpecApps::ErrorResize::Application.new, resize(40, 6), width: 40, height: 6)

    expect(frames).to match([include("shows=1"), include("shows=2")])
    expect(frames.escapes).to be_empty
  end

  it "collapses a held key's auto-repeat burst with coalesce_input" do
    frames = run_app(RuntimeSpecApps::Coalesce::Application.new, Array.new(3) { keystroke("j") }, keystroke("k"), width: 30, height: 1)

    expect(frames.last).to include("presses=jk")
  end

  # ICH-375: a hover move after each repeat ended the drain: one press per repeat.
  it "collapses the burst when hover moves come between the repeats" do
    burst = Array.new(10) { [keystroke("j"), mouse("moved", 3, 0, :none)] }
    frames = run_app(RuntimeSpecApps::Coalesce::Application.new, burst, keystroke("k"), width: 30, height: 1)

    expect(frames.last).to include("presses=jk")
  end

  it "shows Charming's welcome screen without raw escape codes when no route exists" do
    frames = run_app(RuntimeSpecApps::Welcome::Application.new, width: 80, height: 30)

    expect(frames.first).to include("Charming").and not_include("\e")
    expect(frames.first).not_to include("[0m")
  end

  it "navigates between screens and runs timers and background tasks" do
    frames = run_app(RuntimeSpecApps::Flow::Application.new, keystroke("n"), quit: false, width: 40, height: 3)

    expect(frames.first).to include("home screen")
    expect(frames.last).to match(/other ticks=\d+ task=42/)
  end
end
