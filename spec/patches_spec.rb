# frozen_string_literal: true

require "spec_helper"
require "tmpdir"

module PatchesSpec
  class PaneView < Ratacharm::View
    def panes(_area) = {pad: RatatuiRuby::Layout::Rect.new(x: 2, y: 1, width: 10, height: 3)}

    def draw(frame, area) = pad.draw(frame, panes(area)[:pad])
  end

  class Pad < Ratacharm::Component
    attr_reader :events

    def initialize(**assigns)
      super
      @events = []
    end

    def handle_mouse(event)
      @events << event
      nil
    end

    def draw(_frame, _area) = nil
  end

  class PadController < Charming::Controller
    include Ratacharm::ControllerHelpers

    slot(:pad) { Pad.new }

    def show = draw(PaneView.new(pad: pad))
  end

  # Charming's own sidebar/content convention, without Charming's Shell.
  class ContentController < Charming::Controller
    focus_ring :sidebar, :content
    key "x", :mark

    def show = render("marks=#{@marks.to_i}")

    def mark
      @marks = @marks.to_i + 1
      show
    end
  end

  class Application < Charming::Application
    routes { root "pad#show" }
  end

  # The session's component in the pad's pane; :moved is there for on_change.
  class ChangeController < PadController
    slot(:pad) { session[:pad] }
    attr_reader :value

    def moved(value) = (@value = value) && show
  end

  # Records out-of-band escapes and painted frames in one list, without writing
  # to stdout.
  class LogBackend < Ratacharm::Backend
    def initialize(log)
      super()
      @log = log
    end

    def write_escape(sequence)
      @log << [:escape, sequence.payload]
    end
  end

  class LogRenderer < Ratacharm::Renderer
    def initialize(log)
      super()
      @log = log
    end

    def render(body)
      super
      @log << :frame
    end
  end

  # Records whether the terminal was still the app's when the escape went out.
  class SuspendLogBackend < LogBackend
    def write_escape(_sequence)
      @log << [:escape, RatatuiRuby.terminal_active?]
    end
  end

  class NoEscapeBackend < Ratacharm::Backend
    undef_method :write_escape
  end

  # A draw that raises the first time, after the embedded Charming Image
  # registered its transmit.
  module DrawFailure
    class ShowView < Ratacharm::View
      def draw(frame, area)
        image.draw(frame, area)
        raise "kaboom-draw" if attempt == 1
      end
    end

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      slot(:image) do
        source = Charming::Image::Source.new(data: "fake-png-bytes", terminal: Charming::Image::Terminal.new(env: {"TERM" => "xterm-kitty"}))
        Ratacharm::Components::Embed.new(Charming::Components::Image.new(source: source, rows: 1, cols: 1))
      end

      def show
        @attempts = @attempts.to_i + 1
        draw(ShowView.new(image: image, attempt: @attempts))
      end
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end

  # "p" runs a task that reports progress, "b" one whose last progress frame
  # raises, "r" three tasks without progress, "m" the first and then the last,
  # "n" a task whose result comes after its progress and another task's result.
  module Progress
    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      key "p", :load
      key "b", :break_progress
      key "r", :burst
      key "m", :mixed
      key "n", :nested

      on_task_progress :load, action: :progress
      on_task_progress :broken, action: :broken_progress
      on_task :load, action: :finish
      on_task :broken, action: :finish
      %i[one two three].each { |name| on_task name, action: :landed }

      def show = paint("ready")

      def load
        run_job(:load)
        show
      end

      def break_progress
        run_job(:broken)
        show
      end

      def burst
        %i[one two three].each { |name| run_task(name) { name } }
        show
      end

      def mixed
        run_job(:load)
        burst
      end

      def nested
        run_task(:load) { |task| task.report(3) || run_task(:one) { 1 } }
        show
      end

      def progress
        Charming::Escape.register(Charming::Escape.title("p#{event.current}"))
        paint("progress #{event.current}")
      end

      def broken_progress = draw(->(_frame) { raise "kaboom-draw" })

      def finish
        Charming::Escape.register(Charming::Escape.title("done"))
        session[:seen] = RatatuiRuby.get_buffer_content.strip
        session[:leave] ? quit : paint("done")
      end

      def landed = paint("landed #{session[:landed] = session[:landed].to_i + 1}")

      private

      def run_job(name)
        run_task(name) { |task| 3.times { |index| task.report(index + 1, of: 3) } }
      end

      def paint(text) = draw(Ratacharm::Components::Paragraph.new(text: text))
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end
end

RSpec.describe Ratacharm::Patches do
  describe "LocalMouseEvent" do
    it "keeps motion and release on the pane-local event" do
      controller = build_controller(PatchesSpec::PadController, app: PatchesSpec::Application.new)
      controller.dispatch(:show)

      controller.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 4, y: 2, motion: true))
      controller.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 4, y: 2, release: true))

      first, second = controller.send(:component_for, :pad).events
      expect(first).to have_attributes(x: 2, y: 1, motion: true)
      expect(first).to be_drag
      expect(first).not_to be_click
      expect(second).to be_release
      expect(second).not_to be_click
    end
  end

  describe "ContentFocus" do
    it "dispatches content keys with :content in the ring, and not while the sidebar has focus" do
      controller = build_controller(PatchesSpec::ContentController, app: PatchesSpec::Application.new)
      controller.focus.focus(:content)

      expect(controller.dispatch_key(key_event("x"))).to render_text("marks=1")
      controller.focus.focus(:sidebar)
      expect(controller.dispatch_key(key_event("x"))).not_to render_text("marks=2")
    end
  end

  describe "DeferredSuspend" do
    # RatatuiRuby lends its terminal out while a frame draws: restored there, it
    # stayed raw on the alt screen through the STOP.
    it "suspends once, after the frame a SIGTSTP interrupts, with the terminal really restored" do
      log = []
      allow(Process).to receive(:kill) { |signal, _pid| log << signal }

      headless(10, 2) do
        runtime = Charming::Runtime.new(Charming::Application.new, backend: Ratacharm::Backend.new, renderer: Ratacharm::Renderer.new)
        view = lambda do |_frame|
          log << :draw
          runtime.send(:suspend) # what the TSTP trap runs
          log << :drawn
        end
        runtime.send(:render, Charming::Response.render(view))

        expect(log).to eq([:draw, :drawn, "STOP"])
        expect { RatatuiRuby.get_buffer_content }.to raise_error(RatatuiRuby::Error::Terminal)

        RatatuiRuby.init_test_terminal(10, 2) # SIGCONT's resume
        runtime.send(:render, Charming::Response.render("next"))
        expect(log).to eq([:draw, :drawn, "STOP"])
      end
    end

    # The patch is on Charming's Runtime: an app that loads ratacharm can still run
    # on Charming's own backend, which has no read to wait for.
    it "suspends and resumes at once on Charming's own backend" do
      log = []
      allow(Process).to receive(:kill) { |signal, _pid| log << signal }
      backend = instance_double(Charming::Internal::Terminal::TTYBackend, size: [10, 2])
      allow(backend).to receive(:suspend) { log << :suspend }
      allow(backend).to receive(:resume) { log << :resume }
      allow(backend).to receive(:notify_resize)
      runtime = Charming::Runtime.new(Charming::Application.new, backend: backend, renderer: Ratacharm::Renderer.new)

      runtime.send(:suspend)
      runtime.send(:resume)

      expect(log).to eq([:suspend, "STOP", :resume])
    end
  end

  describe "DrawEscapes" do
    it "writes the escapes registered while a view draws right after the frame, after the dispatch's" do
      log = []
      headless(10, 2) do
        runtime = Charming::Runtime.new(
          Charming::Application.new,
          backend: PatchesSpec::LogBackend.new(log),
          renderer: PatchesSpec::LogRenderer.new(log)
        )
        view = lambda do |_frame|
          Charming::Escape.register(Charming::Escape.title("t"))
          Charming::Escape.register(Charming::Escape.bell)
        end
        response = Charming::Response.render(view).with(escapes: [Charming::Escape.clipboard("x")])
        runtime.send(:render, response)
      end

      expect(log).to eq([
        [:escape, Charming::Escape.clipboard("x").payload],
        :frame,
        [:escape, Charming::Escape.title("t").payload],
        [:escape, Charming::Escape.bell.payload]
      ])
    end

    it "writes an escape registered before a draw raises, with the error screen" do
      log = []
      headless(60, 16) do
        runtime = Charming::Runtime.new(
          Charming::Application.new,
          backend: PatchesSpec::LogBackend.new(log),
          renderer: PatchesSpec::LogRenderer.new(log)
        )
        view = lambda do |_frame|
          Charming::Escape.register(Charming::Escape.bell)
          raise "kaboom-draw"
        end
        runtime.send(:render, Charming::Response.render(view))

        expect(RatatuiRuby.get_buffer_content).to include("kaboom-draw")
      end

      expect(log.count([:escape, Charming::Escape.bell.payload])).to eq(1)
    end

    it "does not resend the image transmit of a draw that raised, after a key dismisses the error screen" do
      no_color = ENV.delete("NO_COLOR") # with it the image shows its fallback and sends nothing
      frames = run_app(PatchesSpec::DrawFailure::Application.new, keystroke("x"), width: 60, height: 16)

      expect(frames.escapes.length).to eq(1)
      expect(frames.escapes.first.payload).to start_with("\e_Ga=t").and include("a=p,U=1")
    ensure
      ENV["NO_COLOR"] = no_color
    end

    it "suspends after writing the escapes the draw registered" do
      log = []
      allow(Process).to receive(:kill) { |signal, _pid| log << signal }

      headless(10, 2) do
        runtime = Charming::Runtime.new(
          Charming::Application.new,
          backend: PatchesSpec::SuspendLogBackend.new(log),
          renderer: Ratacharm::Renderer.new
        )
        view = lambda do |_frame|
          log << :draw
          Charming::Escape.register(Charming::Escape.bell)
          runtime.send(:suspend) # what the TSTP trap runs
        end
        runtime.send(:render, Charming::Response.render(view))

        expect(log).to eq([:draw, [:escape, true], "STOP"])
      end
    end

    it "draws the frame when the backend cannot write escapes" do
      headless(10, 2) do
        runtime = Charming::Runtime.new(
          Charming::Application.new,
          backend: PatchesSpec::NoEscapeBackend.new,
          renderer: Ratacharm::Renderer.new
        )
        view = lambda do |frame|
          Charming::Escape.register(Charming::Escape.bell)
          frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "drawn"), frame.area)
        end

        expect { runtime.send(:render, Charming::Response.render(view)) }.not_to raise_error
        expect(RatatuiRuby.get_buffer_content).to include("drawn")
      end
    end
  end

  describe "LastProgress" do
    # Inline tasks queue all their events before the loop reads the first one,
    # as a thread that reports and returns between two frames does.
    before do
      allow(Charming::Tasks::ThreadedExecutor).to receive(:new) { |queue| Charming::Tasks::InlineExecutor.new(queue) }
    end

    let(:app) { PatchesSpec::Progress::Application.new }

    # Charming held the frame while more task events were due: on_task quit, and
    # the last progress never showed.
    it "draws a task's last progress before on_task runs, and only the last" do
      app.session[:leave] = true
      frames = run_app(app, keystroke("p"))

      expect(app.session[:seen]).to eq("progress 3")
      expect(frames.map(&:strip)).to eq(["ready", "ready", "progress 3"])
    end

    it "writes every escape once and in order" do
      frames = run_app(app, keystroke("p"))

      expect(frames.map(&:strip)).to eq(["ready", "ready", "progress 3", "done"])
      expect(frames.escapes.map(&:payload)).to eq(%w[p1 p2 p3 done].map { |title| Charming::Escape.title(title).payload })
    end

    it "still draws a burst of results once" do
      frames = run_app(app, keystroke("r"))

      expect(frames.map(&:strip)).to eq(["ready", "ready", "landed 3"])
    end

    it "draws once the results that follow the one after the progress" do
      frames = run_app(app, keystroke("m"))

      expect(frames.map(&:strip)).to eq(["ready", "ready", "progress 3", "landed 3"])
    end

    it "draws the last progress before another task's result too" do
      frames = run_app(app, keystroke("n"))

      expect(frames.map(&:strip)).to eq(["ready", "ready", "progress 3", "done"])
    end

    it "shows the error screen, and does not run on_task over it, when the progress frame raises" do
      expect { run_app(app, keystroke("b")) }.to raise_error(RuntimeError, /Last frame:.*kaboom-draw.*press any key/m)
      expect(app.session[:seen]).to be_nil
    end

    # Drawn outside the runtime's rescue, the frame closed the app.
    it "stays open on the error screen when logging the progress frame's error raises" do
      allow(app.logger).to receive(:error).and_invoke(->(_line) { raise "no space left" }, ->(_line) {})
      frames = run_app(app, keystroke("b"), keystroke("q"))

      expect(frames.last).to include("no space left").and include("press any key")
      expect(app.session[:seen]).to be_nil
    end
  end

  describe "UnhandledChange" do
    # A Charming that routes :changed like :selected, as it announces for on_change.
    def routing_changes(pad)
      app = PatchesSpec::Application.new.tap { it.session[:pad] = pad }
      build_controller(PatchesSpec::ChangeController, app: app).tap do |controller|
        screen_text(controller.dispatch(:show)) # the mouse maps through the drawn area
        dispatch = controller.send(:component_dispatch)
        allow(dispatch).to receive(:component_event_dsl).and_return("on_change")
        allow(dispatch).to receive(:component_result_action) do |slot, result|
          dispatch.send(:component_action, slot, result.kind, result.value) unless result.handled?
        end
      end
    end

    let(:drag) { Charming::Events::MouseEvent.new(button: 0, x: 4, y: 2, motion: true) }

    [
      [Ratacharm::Components::Calendar.new(date: Date.new(2026, 1, 15)), "right", :date],
      [Ratacharm::Components::Scrollbar.new(content_length: 50), "down", :position],
      [Ratacharm::Components::Paginator.new(total: 30, per_page: 10), "right", :page],
      [Ratacharm::Components::BarChart.new(data: {"a" => 1, "b" => 2}), "right", :highlighted],
      [Ratacharm::Components::Chart.new(series: [1, 2, 3]), "right", :cursor_point]
    ].each do |pad, key, state|
      it "repaints on the arrows of a #{pad.class.name.split("::").last} without a handler" do
        controller = routing_changes(pad)
        before = pad.send(state)

        expect(controller.dispatch_key(key_event(key))&.body).to be_a(PatchesSpec::PaneView)
        expect(pad.send(state)).not_to eq(before)
      end
    end

    it "repaints on a drag over a Canvas without a handler" do
      controller = routing_changes(Ratacharm::Components::Canvas.new)

      expect(controller.dispatch_mouse(drag)&.body).to be_a(PatchesSpec::PaneView)
    end

    it "gives the value to a declared handler" do
      allow(PatchesSpec::ChangeController).to receive(:component_event_bindings).and_return({[:pad, :changed] => :moved})
      controller = routing_changes(Ratacharm::Components::Paginator.new(total: 30, per_page: 10))
      controller.dispatch_key(key_event("right"))

      expect(controller.value).to eq(1)
    end

    it "still raises on a selection without a handler" do
      controller = routing_changes(Ratacharm::Components::Canvas.new)

      expect { controller.dispatch_mouse(drag.with(motion: false)) }.to raise_error(Charming::UnhandledComponentEvent, /:selected/)
    end

    {submitted: [1], cancelled: []}.each do |kind, value|
      it "still raises on a component #{kind} without a handler" do
        pad = PatchesSpec::Pad.new
        allow(pad).to receive(:handle_mouse).and_return(Charming::Components::Result.public_send(kind, *value))
        controller = routing_changes(pad)

        expect { controller.dispatch_mouse(drag) }.to raise_error(Charming::UnhandledComponentEvent, /:#{kind}/)
      end
    end
  end

  describe "FinishedSound" do
    let(:system) do
      instance_double(Charming::Audio::System, which?: true, alive?: true, terminate: nil, wait: nil).tap do |system|
        allow(system).to receive(:spawn).and_return(41, 42)
      end
    end
    let(:player) { Charming::Audio::Player.new(system: system) }

    # Its pid may be another process by now.
    it "sends no signal to a sound that playing? found finished" do
      player.play("a.wav")
      allow(system).to receive(:alive?).with(41).and_return(false)

      expect(player).not_to be_playing
      expect(player.stop).to be_nil
      expect(player.wait).to be_nil
      expect(system).not_to have_received(:terminate)
      expect(system).not_to have_received(:wait)
    end

    it "stops and reaps a sound that still plays" do
      player.play("a.wav")

      expect(player).to be_playing
      player.stop
      expect(system).to have_received(:terminate).with(41).once
      expect(system).to have_received(:wait).with(41).once
    end

    it "plays, and stops, another sound after the first one finished" do
      player.play("a.wav")
      allow(system).to receive(:alive?).with(41).and_return(false)

      expect(player).not_to be_playing
      expect(player.play("b.wav")).to eq(42)
      expect(player).to be_playing
      player.stop
      expect(system).to have_received(:terminate).with(42).once
    end

    it "keeps a sound another thread starts while playing? looks at the finished one" do
      player.play("a.wav")
      allow(system).to receive(:alive?).with(41).and_invoke(->(_pid) { player.play("b.wav") && false }, ->(_pid) { false })

      expect(player).not_to be_playing
      expect(player).to be_playing
      player.stop
      expect(system).to have_received(:terminate).with(42).once
    end
  end

  describe "PlusKey" do
    it "binds the + key, alone or with modifiers, and still normalizes the modifiers" do
      expect(Charming.key_binding_name("+")).to eq(:+)
      expect(Charming.key_binding_name("Alt+Control++")).to eq(:"ctrl+alt++")
      expect(Charming.key_binding_name("control+p")).to eq(:"ctrl+p")

      zoom = Class.new(Charming::Controller) do
        include Ratacharm::ControllerHelpers

        key "+", :zoom_in
        key "ctrl++", :zoom_reset
        attr_reader :zoom

        def show = draw(->(_frame) {})

        def zoom_in = (@zoom = :in) && show

        def zoom_reset = (@zoom = :reset) && show
      end
      controller = build_controller(zoom)

      controller.dispatch_key(key_event("+"))
      expect(controller.zoom).to eq(:in)
      controller.dispatch_key(key_event("ctrl++"))
      expect(controller.zoom).to eq(:reset)
    end
  end

  describe "WindowsAudioSystem" do
    it "finds Windows executables by their extension, and only on Windows" do
      Dir.mktmpdir("ratacharm-path") do |dir|
        File.write(File.join(dir, "ffplay.exe"), "")
        File.chmod(0o755, File.join(dir, "ffplay.exe"))

        expect(Charming::Audio::System.new(host_os: "mingw32", path: dir).which?("ffplay")).to be true
        expect(Charming::Audio::System.new(host_os: "linux", path: dir).which?("ffplay")).to be false
      end
    end

    it "terminates with KILL on Windows and TERM elsewhere, ignoring exited processes" do
      allow(Process).to receive(:kill)

      Charming::Audio::System.new(host_os: "mingw32", path: "").terminate(42)
      Charming::Audio::System.new(host_os: "linux", path: "").terminate(43)

      expect(Process).to have_received(:kill).with("KILL", 42)
      expect(Process).to have_received(:kill).with("TERM", 43)

      allow(Process).to receive(:kill).and_raise(Errno::ESRCH)
      expect(Charming::Audio::System.new(host_os: "mingw32", path: "").terminate(44)).to be_nil
    end
  end

  describe "Utf8ErrorScreen" do
    def error_screen(error, root:)
      panel = Charming::Components::ErrorScreen.new(error: error, root: root, theme: Charming::UI::Theme.default).render
      Ratacharm::Ansi.strip(panel)
    end

    # In a C locale, under a folder that is not ASCII, Dir.pwd is BINARY and the
    # backtrace lines are US-ASCII with UTF-8 bytes: the error screen raised on them.
    it "shows the backtrace of an app in a folder that is not ASCII, in a C locale" do
      error = RuntimeError.new("kaboom")
      error.set_backtrace(["/srv/caff\xC3\xA8/app/home.rb:3:in 'explode'".dup.force_encoding(Encoding::US_ASCII)])

      screen = error_screen(error, root: "/srv/caff\xC3\xA8".b)

      expect(screen).to include("app/home.rb:3:in 'explode'").and not_include("caff")
    end

    # Charming's UTF-8 regexps raised Encoding::CompatibilityError on such a message, and the app quit.
    it "shows an ISO-8859-1 or Windows-1252 message" do
      expect(error_screen(RuntimeError.new("caffè freddo".encode("ISO-8859-1")), root: "/srv")).to include("caffè freddo")
      expect(error_screen(RuntimeError.new("“Tè” –".encode("Windows-1252")), root: "/srv")).to include("“Tè” –")
    end

    it "shows a UTF-8 message as it is" do
      screen = error_screen(RuntimeError.new("café ✓"), root: "/srv")

      expect(screen).to include("café ✓").and not_include("\u{FFFD}")
    end
  end
end
