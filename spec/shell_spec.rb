# frozen_string_literal: true

require "spec_helper"
require "fileutils"
require "tmpdir"

# examples/shell in miniature: a route sidebar, the palette on ctrl+p, the theme
# picker on ctrl+t, and a global ctrl+a that navigates — so the screen can change
# while the palette is open. Each screen prints its name, a log and the focus.
module ShellSpec
  Rect = RatatuiRuby::Layout::Rect

  class ShellView < Ratacharm::View
    def panes(area) = {sidebar: Rect.new(x: 0, y: 0, width: 14, height: area.height)}

    def draw(frame, area)
      sidebar.draw(frame, panes(area)[:sidebar])
      status = "#{body} log: #{log} focus=#{focus_name}"
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: status), Rect.new(x: 15, y: 0, width: area.width - 15, height: 1))
    end
  end

  class BaseController < Charming::Controller
    include Ratacharm::ControllerHelpers
    include Ratacharm::Shell

    key "ctrl+p", :open_palette, scope: :global
    key "ctrl+t", :open_theme_palette, scope: :global
    key "ctrl+a", :go_about, scope: :global
    command("Log hello") { log("hello") }
    command("Log bye") { log("bye") }
    command "Go to about", :go_about
    focus_ring :sidebar
    on_select :sidebar, :go
    slot(:sidebar) { Ratacharm::Components::Sidebar.new(routes: application.routes.all, current: route&.name) }

    def show
      @log ||= []
      draw ShellView.new(sidebar: sidebar, body: body, log: @log.join(","), focus_name: focus.current.inspect)
    end

    def log(word) = (@log << word) && show

    def go_about = navigate(:about)

    def go(target) = navigate(target.name)
  end

  class HomeController < BaseController
    def body = "Home"
  end

  class AboutController < BaseController
    command("Shout") { log("shout") }

    def body = "About"
  end

  class Application < Charming::Application
    theme :nord, built_in: "nord"
    theme :tokyo_night, built_in: "tokyonight"
    routes do
      root "home#show"
      screen :about, "about#show", title: "About"
    end
  end

  # A slot that cannot be built, as in an --database app before db:migrate.
  # BUILDS records each attempt: exiting must not build it again.
  BUILDS = []

  class BrokenController < Charming::Controller
    include Ratacharm::ControllerHelpers
    include Ratacharm::Shell

    slot(:items) { (BUILDS << :items) && raise("no such table: items") }

    def show = draw(items)
  end

  # A guard that redirects before the first draw.
  class GuardController < BrokenController
    def show = navigate(:home)
  end

  class BrokenApplication < Charming::Application
    routes { root "broken#show" }
  end

  class GuardApplication < Charming::Application
    routes do
      root "guard#show"
      screen :home, "home#show"
    end
  end

  # A drawing screen with a palette of its own: a slot(:palette) of colors.
  class PaintView < Ratacharm::View
    def panes(_area) = {palette: Rect.new(x: 0, y: 0, width: 10, height: 3)}

    def draw(frame, area)
      palette.draw(frame, panes(area)[:palette])
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "picked=#{picked}"), Rect.new(x: 11, y: 0, width: area.width - 11, height: 1))
    end
  end

  class PaintBaseController < Charming::Controller
    include Ratacharm::ControllerHelpers
    include Ratacharm::Shell

    key "ctrl+p", :open_palette, scope: :global
    command "Mix colors", :show
  end

  class PaintController < PaintBaseController
    on_select :palette, :pick
    slot(:palette) { Ratacharm::Components::List.new(items: %w[red green blue]) }

    def show = draw(PaintView.new(palette: palette, picked: @picked))

    def pick(color) = (@picked = color) && show
  end

  class PaintApplication < Charming::Application
    routes { root "paint#show" }
  end

  # Screens that answer with Charming's render, not draw: a String, a view
  # class, a template, nothing at all (Charming's implicit render("")), and a
  # body with panes of its own, as a Charming string layout hands them over.
  class RenderBaseController < Charming::Controller
    include Ratacharm::ControllerHelpers
    include Ratacharm::Shell

    key "ctrl+p", :open_palette, scope: :global
    key "q", :quit, scope: :global
    command("Log hello") { log("hello") }
    command("Log bye") { log("bye") }
    command("Mark") { @log = "mark" } # no response of its own

    def log(word) = (@log = word) && show
  end

  class TextController < RenderBaseController
    def show = render("plain string screen log=#{@log}")
  end

  class CardView < Charming::View
    def render = "card view screen"
  end

  class CardController < RenderBaseController
    def show = render_view(CardView)
  end

  class PageController < RenderBaseController
    def show = render_template("page/show")
  end

  # Opens the palette from a key no binding dispatches: Charming's key
  # dispatch has no render("") to fall back on, as `dispatch` has.
  class Opener
    def handle_key(_event) = Charming::Components::Result.selected(:open)
  end

  class BlankController < RenderBaseController
    focus_ring :opener
    on_select :opener, :open_from
    slot(:opener) { Opener.new }

    def show = nil

    def open_from(_value) = open_palette
  end

  # Counts the clicks that reach it.
  class Clicked
    attr_reader :clicks

    def handle_mouse(_event) = (@clicks = @clicks.to_i + 1) && Charming::Components::Result.handled
  end

  # What a view rendered through Charming's screen_layout carries: two
  # focusable panes, the second with a mouse target on the two bottom rows.
  class PanesBody
    PANE = Charming::Layout::Rect.new(x: 0, y: 10, width: 20, height: 2)

    def initialize(text) = @text = text

    def render = @text

    def render_artifacts = [Charming::RenderArtifacts.new(focus_slots: %i[first second], mouse_targets: [{name: :second, rect: PANE, inner_rect: PANE}])]
  end

  class PanesController < RenderBaseController
    focus_ring :first, :second
    slot(:first) { Clicked.new }
    slot(:second) { Clicked.new }

    def show = render(PanesBody.new("panes focus=#{focus.current.inspect} clicks=#{second.clicks.inspect}"))
  end

  # A Charming layout class around render's String.
  class FrameLayout < Charming::View
    def render = "layout top\n#{content}\nlayout bottom"
  end

  class FramedController < RenderBaseController
    layout FrameLayout

    def show = render("framed body")
  end

  # Charming's own sidebar next to the palette: a :sidebar mouse target down
  # the left edge, as its layout registers it. Route rows start on row 2.
  class NavBody
    PANE = Charming::Layout::Rect.new(x: 0, y: 0, width: 10, height: 12)

    def initialize(text) = @text = text

    def render = @text

    def render_artifacts = [Charming::RenderArtifacts.new(mouse_targets: [{name: :sidebar, rect: PANE, inner_rect: PANE}])]
  end

  class NavBaseController < RenderBaseController
    include Charming::Shell::Sidebar

    def show = render(NavBody.new("#{route.name} screen"))
  end

  class NavController < NavBaseController
  end

  class OtherController < NavBaseController
  end

  class NavApplication < Charming::Application
    routes do
      root "nav#show"
      screen :other, "other#show"
    end
  end

  # Screens whose default action draws nothing. A key draws this one: a List
  # and, once a command without a response of its own set it, a notice.
  class ClockView < Ratacharm::View
    def panes(area) = {colors: Rect.new(x: 0, y: 1, width: 10, height: 3), toast: (toast.rect(area) unless toast.message.empty?)}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "clock #{ticks} log=#{log}"), Rect.new(x: 0, y: 0, width: 40, height: 1))
      colors.draw(frame, panes(area)[:colors])
      toast.draw(frame, area) unless toast.message.empty?
    end
  end

  class StillController < RenderBaseController
    key "r", :tick, scope: :global
    command("Notify") { @notice = "Saved" }
    on_select :colors, :pick
    on_cancel :toast, :dismiss
    slot(:colors) { Ratacharm::Components::List.new(items: %w[red green blue]) }
    slot(:toast) { Ratacharm::Components::Toast.new(message: -> { @notice }) }

    def show = nil

    def tick = draw(ClockView.new(ticks: @ticks = @ticks.to_i + 1, log: @log, colors: colors, toast: toast))

    def pick(color) = (@log = color) && tick

    def dismiss
      @notice = nil
      pick("dismissed")
    end
  end

  # A timer draws these: it ticks once, before the first event of run_app, so
  # every other frame comes before the next tick.
  class ClockController < StillController
    timer :tick, every: 1e-9, action: :tick

    def tick
      stop_timer(:tick)
      super
    end
  end

  class TextClockController < RenderBaseController
    layout FrameLayout
    timer :tick, every: 1e-9, action: :tick

    def show = nil

    def tick
      stop_timer(:tick)
      render("text clock")
    end
  end

  # A view and a layout that print the name of the theme they paint with.
  module ThemeName
    def theme_line(part) = RatatuiRuby::Widgets::Paragraph.new(text: "#{part}=#{Application.themes.key(theme) || "none"}")
  end

  class ThemedView < Ratacharm::View
    include ThemeName

    def draw(frame, area) = frame.render_widget(theme_line("content"), area)
  end

  class ThemedLayout < Ratacharm::Layout
    include ThemeName

    def content_area(area) = Rect.new(x: 0, y: 1, width: area.width, height: area.height - 1)

    def draw(frame, area)
      frame.render_widget(theme_line("layout"), area)
      super
    end
  end

  class ThemedController < StillController
    layout ThemedLayout
    key "ctrl+t", :open_theme_palette, scope: :global

    def tick = draw(ThemedView.new)
  end

  class HandLayoutController < StillController
    key "ctrl+t", :open_theme_palette, scope: :global

    def tick = draw(ThemedLayout.new(content: ThemedView.new))
  end

  # run_app starts from the root: one application per screen.
  class TextApplication < Charming::Application
    routes { root "text#show" }
  end

  class BlankApplication < Charming::Application
    routes { root "blank#show" }
  end

  class PanesApplication < Charming::Application
    routes { root "panes#show" }
  end

  class StillApplication < Charming::Application
    routes { root "still#show" }
  end

  class ClockApplication < Charming::Application
    routes { root "clock#show" }
  end

  class TextClockApplication < Charming::Application
    routes { root "text_clock#show" }
  end
end

RSpec.describe Ratacharm::Shell do
  let(:app) { ShellSpec::Application.new }
  let(:controller) { build_controller(ShellSpec::HomeController, app: app) }

  def labels(palette) = palette.filtered.map { |command| command[:label] }

  def palette_of(controller) = controller.send(:component_for, :ratacharm_palette)

  describe "commands" do
    it "registers commands per class and inherits them in subclasses" do
      expect(ShellSpec::HomeController.palette_commands.map { |c| c[:label] }).to eq(["Log hello", "Log bye", "Go to about"])
      expect(ShellSpec::AboutController.palette_commands.map { |c| c[:label] }).to eq(["Log hello", "Log bye", "Go to about", "Shout"])
    end

    it "runs a block command or sends a symbol one, closing the palette first" do
      frames = run_app(app, keystroke("ctrl+p"), *type("bye"), keystroke("enter"), width: 70, height: 14)
      expect(frames.last).to include("Home log: bye focus=:sidebar").and not_include("Command palette")

      frames = run_app(app, keystroke("ctrl+p"), *type("about"), keystroke("enter"), keystroke("ctrl+p"), *type("shout"), keystroke("enter"), width: 70, height: 14)
      expect(frames.last).to include("About log: shout focus=:sidebar") # the screen's own command
    end
  end

  describe "opening and closing" do
    it "opens on its key and closes on escape, giving the keys back to the screen" do
      frames = run_app(app, keystroke("ctrl+p"), keystroke("escape"), keystroke("down"), keystroke("enter"), width: 70, height: 14)

      expect(frames[1]).to include("focus=:ratacharm_palette").and include("Command palette")
      expect(frames.last).to include("About log:  focus=:sidebar")
    end

    it "is a no-op when already open: one escape still closes it" do
      frames = run_app(app, keystroke("ctrl+p"), *type("by"), keystroke("ctrl+p"), keystroke("escape"),
        keystroke("down"), keystroke("enter"), width: 70, height: 14)

      expect(frames[4]).to include("│> by") # the second ctrl+p kept the query
      expect(frames.last).to include("About log:  focus=:sidebar") # no hidden palette ran "Log bye"
    end

    it "pops only its own scope" do
      controller.dispatch(:open_palette)
      controller.focus.push_scope([:sidebar], origin: :modal) # something opened over the palette
      controller.dispatch(:close_palette)
      expect([controller.focus.overlay?, controller.focus.ring]).to eq([true, [:sidebar]])

      controller.focus.pop_scope
      expect(controller.palette_open?).to be true
      controller.dispatch(:close_palette)
      expect([controller.palette_open?, controller.focus.overlay?]).to eq([false, false])
    end

    it "leaves no scope behind when the screen exits while it is open" do
      frames = run_app(app, keystroke("ctrl+p"), keystroke("ctrl+a"), keystroke("up"), keystroke("enter"), width: 70, height: 14)

      expect(frames[2]).to include("About log:  focus=:sidebar")
      expect(frames.last).to include("Home log:  focus=:sidebar").and not_include("Command palette")
    end

    # Read off the drawn frame: a read through component_for would hand them over
    # itself. The cursor sits in the query only while the palette is focused.
    def expect_focused_themed_palette(body)
      lines = screen_text(body, width: 70, height: 14).lines
      y = lines.index { |line| line.include?("╭Command palette") }
      x = lines[y].index("╭")

      corner, cursor = headless(70, 14) do
        Ratacharm::Renderer.new.render(body)
        [RatatuiRuby.get_cell_at(x, y).fg, RatatuiRuby.get_cursor_position]
      end

      expect([corner, cursor]).to eq([Ratacharm::Theme.style(app.theme, :border).fg, [x + 3, y + 1]])
    end

    it "draws the open palette with the app theme and the focus" do
      expect_focused_themed_palette(controller.dispatch(:open_palette).body)
    end

    # No assigns: ratacharm_sync_view leaves the palette to its slot reader.
    it "draws the open palette with the app theme and the focus over a lambda body" do
      controller_class = Class.new(Charming::Controller) do
        include Ratacharm::ControllerHelpers
        include Ratacharm::Shell

        define_method(:show) { draw(->(_frame) {}) }
      end

      expect_focused_themed_palette(build_controller(controller_class, app: app).dispatch(:open_palette).body)
    end

    it "draws over String bodies and objects that only #draw, as the Renderer does" do
      card = Object.new.tap { |o| o.define_singleton_method(:draw) { |frame, area| frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "card body"), area) } }
      ["\e[1mtext\e[0m body", card].each do |body| # ANSI styling becomes spans, as in the Renderer
        controller_class = Class.new(Charming::Controller) do
          include Ratacharm::ControllerHelpers
          include Ratacharm::Shell

          define_method(:show) { draw(body) }
        end

        response = build_controller(controller_class).dispatch(:open_palette)
        expect(response).to render_text("Search commands", width: 40, height: 12)
        expect(response).to render_text("#{body.is_a?(String) ? "text" : "card"} body", width: 40, height: 12)
      end
    end

    it "opens over a screen with a slot(:palette) of its own, which still picks" do
      frames = run_app(ShellSpec::PaintApplication.new, keystroke("ctrl+p"), keystroke("escape"), keystroke("down"), keystroke("enter"), width: 40, height: 12)

      expect(frames[1]).to include("Command palette").and include("Mix colors")
      expect(frames.last).to include("picked=green").and not_include("Command palette")
    end

    it "stays off the implicit focus ring, whatever the include order" do
      controller_class = Class.new(Charming::Controller) do
        include Ratacharm::Shell
        include Ratacharm::ControllerHelpers

        slot(:list) { Ratacharm::Components::List.new(items: %w[a b]) }
      end

      expect(build_controller(controller_class).focus.ring).to eq([:list])
    end

    it "paints the palette once over a draw response" do
      palette = palette_of(controller)
      response = controller.dispatch(:open_palette)
      allow(palette).to receive(:draw).and_call_original

      screen_text(response, width: 70, height: 14)

      expect(palette).to have_received(:draw).once
    end

    # Charming's render, render_view, render_template and its implicit
    # render("") never pass through draw. The palette is 52 columns wide and
    # centered: on 60x12, with three commands, "Log bye" is on row 5.
    describe "over a screen that answers with render" do
      let(:text_app) { ShellSpec::TextApplication.new }

      it "shows over the text, takes the typed keys and goes away on escape" do
        frames = run_app(text_app, keystroke("ctrl+p"), keystroke("q"), keystroke("escape"), width: 60, height: 12)

        expect(frames.length).to eq(4) # q typed in the filter: it did not quit
        expect(frames.first).to include("plain string screen").and not_include("Command palette")
        expect(frames[1]).to include("plain string screen").and include("│> Search commands")
        expect(frames[2]).to include("plain string screen").and include("│> q")
        expect(frames.last).to eq(frames.first)
      end

      it "draws the open palette with the app theme and the focus" do
        expect_focused_themed_palette(build_controller(ShellSpec::TextController, app: app).dispatch(:open_palette).body)
      end

      it "shows over a view class and over a template" do
        Dir.mktmpdir("ratacharm-shell") do |root|
          FileUtils.mkdir_p(File.join(root, "app/views/page"))
          File.write(File.join(root, "app/views/page/show.tui.erb"), "template screen")
          application = Class.new(Charming::Application) { root(root) }

          {ShellSpec::CardController => "card view screen", ShellSpec::PageController => "template screen"}.each do |controller_class, text|
            screen = build_controller(controller_class, app: application.new)

            expect(screen.dispatch(:show)).to render_text(text, width: 60, height: 12)
            expect(screen.dispatch(:open_palette)).to render_text(text, width: 60, height: 12).and render_text("Search commands", width: 60, height: 12)
          end
        end
      end

      it "sends the click to the palette, as over a draw response" do
        frames = run_app(text_app, keystroke("ctrl+p"), click(7, 5), width: 60, height: 12)

        expect(frames[1].lines[5]).to include("Log bye")
        expect(frames.last).to include("plain string screen log=bye").and not_include("Command palette")
      end

      it "leaves no click target behind when it closes" do
        frames = run_app(text_app, keystroke("ctrl+p"), keystroke("escape"), click(7, 5), keystroke("ctrl+p"), width: 60, height: 12)

        expect(frames.length).to eq(4) # the click ran no hidden command, and painted nothing
        expect(frames.last).to include("plain string screen log= ").and include("Command palette")
      end

      it "adds no mouse target to a screen that never opened it" do
        controller.define_singleton_method(:help) { render("help") }
        controller.dispatch(:show)

        expect(controller.dispatch(:help).artifacts).to be_nil
        expect(controller.mouse_targets).to be_empty
      end

      it "builds no slot for the first frame, nor after a rescue_from handler that renders nothing" do
        builds = []
        controller_class = Class.new(ShellSpec::RenderBaseController) do
          rescue_from ArgumentError, with: :recover
          slot(:items) { (builds << :items) && Ratacharm::Components::List.new(items: %w[a b]) }

          define_method(:show) { render("items") unless @failed }
          define_method(:boom) { raise ArgumentError }
          define_method(:recover) { |_error| @failed = true }
        end
        screen = build_controller(controller_class)

        expect(screen.dispatch(:show)).to render_text("items")
        expect(screen.dispatch(:boom).body).to eq("") # Charming's own render("")
        expect(screen.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 1, y: 1))).to be_nil
        expect(builds).to be_empty
      end

      it "keeps the focus of the body's panes, and their clicks while it is open" do
        frames = run_app(ShellSpec::PanesApplication.new, keystroke("tab"), keystroke("ctrl+p"), click(2, 11),
          keystroke("escape"), click(2, 11), width: 60, height: 12)

        expect(frames[1]).to include("panes focus=:second clicks=nil")
        expect(frames[3]).to include("clicks=nil").and include("Command palette") # the pane is under the palette
        expect(frames[4]).to include("panes focus=:second clicks=nil").and not_include("Command palette")
        expect(frames.last).to include("panes focus=:second clicks=1")
      end

      # A render of a String carries no panes: Charming leaves the layout focus
      # scope of the draw before it alone, and so must the palette.
      it "keeps the focus of a draw screen's panes when one of its actions answers with render" do
        view = Class.new(Ratacharm::View) do
          def panes(area) = {left: ShellSpec::Rect.new(x: 0, y: 0, width: 10, height: area.height), right: ShellSpec::Rect.new(x: 10, y: 0, width: 10, height: area.height)}

          def draw(frame, area) = panes(area).each { |name, rect| send(name).draw(frame, rect) }
        end
        controller_class = Class.new(ShellSpec::RenderBaseController) do
          focus_ring :left, :right
          command("Help") { help }
          slot(:left) { Ratacharm::Components::List.new(items: %w[a b]) }
          slot(:right) { Ratacharm::Components::List.new(items: %w[c d]) }

          define_method(:show) { draw(view.new(left: left, right: right)) }
          define_method(:help) { render("help text") }
        end
        screen = build_controller(controller_class)
        screen.dispatch(:show)
        press(screen, "tab")
        expect(screen.focus.current).to eq(:right)

        expect(press_sequence(screen, %w[ctrl+p h e l p enter])).to render_text("help text") # a command that answers with render
        screen.dispatch(:show)
        expect(screen.focus.current).to eq(:right)

        press(screen, "ctrl+p")
        expect(screen.dispatch(:help)).to render_text("help text").and render_text("Search commands") # render under the open palette
        press(screen, "escape")
        expect(screen.focus.current).to eq(:right)
      end

      # Charming asks Shell::Sidebar about a click before the mouse targets, by
      # the name of the :sidebar target, whatever is drawn over it.
      it "takes the click on a route row of Charming's Shell::Sidebar under it" do
        frames = run_app(ShellSpec::NavApplication.new, keystroke("ctrl+p"), click(2, 3), keystroke("escape"), click(2, 3), width: 60, height: 12)

        expect(frames[2]).to include("root screen").and include("Command palette") # row 3 is the second route
        expect(frames[3]).to include("root screen").and not_include("Command palette")
        expect(frames.last).to include("other screen") # the sidebar has its clicks back
      end

      it "goes over the controller's Charming layout, which stays in the frame" do
        screen = build_controller(ShellSpec::FramedController)

        ["layout top", "framed body", "layout bottom", "Search commands"].each { |text| expect(screen.dispatch(:open_palette)).to render_text(text) }
      end

      it "leaves a screen whose action renders nothing unpainted until it opens" do
        expect(press(build_controller(ShellSpec::BlankController), "tab")).to be_nil
      end

      it "follows a resize: the click reaches a row outside the old screen" do
        frames = run_app(text_app, keystroke("ctrl+p"), resize(60, 12), click(7, 5), width: 60, height: 4)

        expect(frames.last).to include("plain string screen log=bye").and not_include("Command palette")
      end

      it "repaints a screen whose action renders nothing while it is open, and once it closed" do
        blank = ShellSpec::BlankApplication.new
        frames = run_app(blank, keystroke("ctrl+p"), keystroke("b"), keystroke("escape"), width: 60, height: 12)

        expect(frames.length).to eq(4)
        expect(frames[1]).to include("│> Search commands")
        expect(frames[2]).to include("│> b").and include("Log bye").and not_include("Log hello")
        expect(frames.last).to eq(frames.first).and not_include("Command palette")

        frames = run_app(blank, keystroke("ctrl+p"), *type("mar"), keystroke("enter"), width: 60, height: 12)
        expect(frames.last).to eq(frames.first) # a command with no response of its own
      end

      it "shows on a screen whose action renders nothing when a component's handler opens it" do
        frames = run_app(ShellSpec::BlankApplication.new, keystroke("enter"), width: 60, height: 12)

        expect(frames.last).to include("│> Search commands")
      end
    end

    # Shell has no frame of the default action to put the palette over: the
    # last one of the screen stays under it, and on the screen once it closed.
    describe "over a screen whose default action renders nothing" do
      {
        "a timer draws" => [ShellSpec::ClockApplication, [], ["clock 1", "> red"]],
        "a timer renders" => [ShellSpec::TextClockApplication, [], ["layout top", "text clock", "layout bottom"]],
        "another action draws" => [ShellSpec::StillApplication, ["r"], ["clock 1", "> red"]]
      }.each do |screen, (application, keys, content)|
        it "keeps the last frame that #{screen}" do
          frames = run_app(application.new, *keys.map { |key| keystroke(key) }, keystroke("ctrl+p"), keystroke("b"), keystroke("escape"), width: 60, height: 14)
          _blank, last, *open, closed = frames

          expect(frames.length).to eq(5)
          expect([last, *open]).to all(satisfy { |frame| content.all? { |text| frame.scan(text).length == 1 } })
          expect(open.first).to include("│> Search commands")
          expect(open.last).to include("│> b").and include("Log bye").and not_include("Log hello")
          expect(closed).to eq(last)
        end
      end

      it "shows over a screen that painted nothing yet" do
        expect(build_controller(ShellSpec::StillController).dispatch(:open_palette)).to render_text("Search commands")
      end

      it "gives the keys and the clicks back to the panes of the frame it leaves" do
        frames = run_app(ShellSpec::ClockApplication.new, keystroke("ctrl+p"), keystroke("escape"), keystroke("down"), keystroke("enter"), width: 60, height: 14)
        expect(frames.last).to include("clock 2 log=green")

        frames = run_app(ShellSpec::ClockApplication.new, keystroke("ctrl+p"), keystroke("escape"), click(2, 3), keystroke("enter"), width: 60, height: 14)
        expect(frames.last).to include("clock 2 log=blue")
      end

      it "takes the clicks on a pane that a command opened in the frame it leaves" do
        frames = run_app(ShellSpec::ClockApplication.new, keystroke("ctrl+p"), *type("noti"), keystroke("enter"), click(55, 1), width: 60, height: 14)

        expect(frames[-2]).to include("clock 1").and include("│ Saved │").and not_include("Command palette")
        expect(frames.last).to include("clock 2 log=dismissed").and not_include("Saved")
      end

      it "keeps the panes of a body rendered with its own" do
        screen = build_controller(Class.new(ShellSpec::PanesController) do
          define_method(:show) { nil }
          define_method(:tick) { render(ShellSpec::PanesBody.new("panes")) }
        end)
        screen.dispatch(:tick)
        press_sequence(screen, %w[tab ctrl+p escape])
        screen.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 2, y: 11))

        expect([screen.focus.current, screen.component_for(:second).clicks]).to eq([:second, 1])
      end

      it "paints the last frame, a Ratacharm::Layout and its content, with the theme picked over it" do
        screen = build_controller(ShellSpec::ThemedController, app: app)

        expect(screen.dispatch(:tick)).to render_text("layout=nord").and render_text("content=nord")
        expect(press_sequence(screen, %w[ctrl+t t o k enter])).to render_text("layout=tokyo_night").and render_text("content=tokyo_night")
      end

      it "keeps a lambda body, which the controller's layout does not wrap" do
        screen = build_controller(Class.new(ShellSpec::ThemedController) do
          define_method(:tick) { draw(->(frame) { frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "lambda body"), frame.area) }) }
        end)
        screen.dispatch(:tick)

        expect(press(screen, "ctrl+p")).to render_text("lambda body").and render_text("Search commands")
      end

      # draw gives the app theme to such a layout, not to the view inside it.
      it "leaves the content of a layout built by hand as draw painted it" do
        screen = build_controller(ShellSpec::HandLayoutController, app: app)

        expect(screen.dispatch(:tick)).to render_text("layout=nord").and render_text("content=none")
        expect(press(screen, "ctrl+t")).to render_text("layout=nord").and render_text("content=none")
        expect(press_sequence(screen, %w[t o k enter])).to render_text("layout=tokyo_night").and render_text("content=none")
      end
    end
  end

  describe "exiting the screen" do
    before { ShellSpec::BUILDS.clear }

    it "quits from the ErrorScreen without building the slots again, and saves the session" do
      app = ShellSpec::BrokenApplication.new
      allow(app).to receive(:save_session).and_call_original

      frames = run_app(app, keystroke("q"), quit: false, width: 70, height: 14) # q: ctrl+c only dismisses the ErrorScreen

      expect(frames.first).to include("no such table: items")
      expect(ShellSpec::BUILDS).to eq([:items]) # the first draw only
      expect(app).to have_received(:save_session)
    end

    it "navigates away before the first draw without building the screen's slots" do
      frames = run_app(ShellSpec::GuardApplication.new, width: 70, height: 14)

      expect(frames.last).to include("Home log:  focus=:sidebar")
      expect(ShellSpec::BUILDS).to be_empty
    end
  end

  describe "theme picker" do
    it "lists the registered themes like Charming and switches to the picked one" do
      controller.dispatch(:open_theme_palette)
      expect(labels(palette_of(controller))).to eq(["Nord", "Tokyo Night"])
      expect(controller.dispatch(:show)).to render_text("> Search themes", width: 70, height: 14)

      %w[t o k enter].each { |key| press(controller, key) }
      expect(app.theme).to equal(ShellSpec::Application.themes[:tokyo_night])
      expect(controller.palette_open?).to be false
    end

    it "gives the command palette its own commands back on the next opening" do
      controller.dispatch(:open_theme_palette)
      press(controller, "escape")
      controller.dispatch(:open_palette)

      expect(labels(palette_of(controller))).to eq(["Log hello", "Log bye", "Go to about"])
    end
  end
end

RSpec.describe Ratacharm::Shell, "commands" do
  it "registers commands per class and inherits them in subclasses" do
    base = Class.new(Charming::Controller) do
      include Ratacharm::ControllerHelpers
      include Ratacharm::Shell

      command "Base", :base_action
    end
    child = Class.new(base) do
      command "Child", :child_action
    end

    expect(base.palette_commands.map { |c| c[:label] }).to eq(["Base"])
    expect(child.palette_commands.map { |c| c[:label] }).to eq(["Base", "Child"])
  end

  it "sends a String action as a method name, as Charming's palette does" do
    controller_class = Class.new(Charming::Controller) do
      include Ratacharm::ControllerHelpers
      include Ratacharm::Shell

      command "Mark", "mark"
      attr_reader :marked

      def mark = (@marked = true)
    end
    controller = build_controller(controller_class)

    controller.dispatch(:open_palette)
    press(controller, "enter")
    expect(controller.marked).to be true
  end
end
