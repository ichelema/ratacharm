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
