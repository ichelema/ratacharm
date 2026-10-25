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

  # An action that raises on "x".
  module Errors
    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      key "x", :explode

      def show = draw(Ratacharm::View.new.tap { |v| v.define_singleton_method(:draw) { |f, a| f.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "fine"), a) } })

      def explode = raise("kaboom")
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

  # A view whose draw raises: Charming rescues string views inside the action,
  # Ratacharm views fail later, at draw time.
  module DrawErrors
    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      def show = draw(Ratacharm::View.new.tap { |v| v.define_singleton_method(:draw) { |_f, _a| raise "draw failed" } })
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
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

    it "shows draw errors on the first frame and after a dismissal instead of crashing" do
      frames = run_app(RuntimeSpecApps::DrawErrors::Application.new, keystroke("z"), keystroke("q"), quit: false, width: 50, height: 14)

      expect(frames.size).to eq(2)
      expect(frames).to all(include("draw failed"))
    end
  end

  it "collapses a held key's auto-repeat burst with coalesce_input" do
    frames = run_app(RuntimeSpecApps::Coalesce::Application.new, Array.new(3) { keystroke("j") }, keystroke("k"), width: 30, height: 1)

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
