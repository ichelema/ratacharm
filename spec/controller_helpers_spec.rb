# frozen_string_literal: true

require "spec_helper"

module ControllerHelpersSpec
  Rect = RatatuiRuby::Layout::Rect

  class PanesView < Ratacharm::View
    def panes(_area)
      {list: Rect.new(x: 1, y: 2, width: 10, height: 3), button: Rect.new(x: 1, y: 6, width: 4, height: 1),
       decoration: Rect.new(x: 0, y: 0, width: 5, height: 1)}
    end

    def draw(frame, area) = list.draw(frame, panes(area)[:list])
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    slot(:list) { Ratacharm::Components::List.new(items: %w[a b]) }
    slot(:button) { Ratacharm::Components::Button.new(label: "go") }
    on_select :list, :show
    on_select :button, :show

    def show(_ = nil) = draw(PanesView.new(list: list, button: button))
  end

  class Label < Ratacharm::Component
    def focusable? = false

    def draw(_frame, _area) = nil
  end

  class LabelView < Ratacharm::View
    def panes(_area)
      {list: Rect.new(x: 0, y: 0, width: 10, height: 2), label: Rect.new(x: 0, y: 3, width: 5, height: 1)}
    end

    def draw(frame, area) = list.draw(frame, panes(area)[:list])
  end

  class OverlayController < Charming::Controller
    include Ratacharm::ControllerHelpers

    slot(:list) { Ratacharm::Components::List.new(items: %w[a b]) }
    slot(:label) { Label.new }
    slot(:confirm) { Ratacharm::Components::Modal.new(message: "Sure?") }

    def show(_ = nil) = draw(LabelView.new(list: list, label: label))
  end

  # Panes in the opposite order of the explicit ring, plus a focusable pane outside it.
  class RingView < Ratacharm::View
    def panes(_area)
      {list: Rect.new(x: 0, y: 0, width: 10, height: 2), extra: Rect.new(x: 0, y: 3, width: 5, height: 1),
       button: Rect.new(x: 0, y: 5, width: 5, height: 1)}
    end

    def draw(_frame, _area) = nil
  end

  class RingController < Charming::Controller
    include Ratacharm::ControllerHelpers

    focus_ring :button, :list
    slot(:list) { Ratacharm::Components::List.new(items: %w[a b]) }
    slot(:button) { Ratacharm::Components::Button.new(label: "go") }
    slot(:extra) { Ratacharm::Components::Button.new(label: "no stop") }

    def show = draw(RingView.new(list: list, button: button, extra: extra))
  end

  # The first slot of the implicit ring has no pane: the layout scope moves the focus.
  class FirstFrameView < Ratacharm::View
    def panes(_area) = {list: Rect.new(x: 0, y: 0, width: 10, height: 2)}

    def draw(_frame, _area) = nil
  end

  class FirstFrameController < Charming::Controller
    include Ratacharm::ControllerHelpers

    slot(:name) { Ratacharm::Components::TextInput.new }
    slot(:list) { Ratacharm::Components::List.new(items: %w[a b]) }

    def show = draw(FirstFrameView.new(name: name, list: list))
  end

  # Layout-only panes named like Kernel and Charming::Controller methods, and a hidden pane.
  class KernelPanesView < Ratacharm::View
    def panes(_area)
      {format: Rect.new(x: 0, y: 0, width: 2, height: 1), display: Rect.new(x: 0, y: 1, width: 2, height: 1),
       screen: Rect.new(x: 0, y: 2, width: 2, height: 1), list: nil, button: Rect.new(x: 1, y: 6, width: 4, height: 1)}
    end

    def draw(_frame, _area) = nil
  end

  # A list pane and a :details pane that only the explicit focus_ring names.
  class DetailsView < Ratacharm::View
    def panes(_area) = {list: Rect.new(x: 0, y: 0, width: 10, height: 2), details: Rect.new(x: 0, y: 3, width: 10, height: 2)}

    def draw(_frame, _area) = nil
  end

  class DetailsController < Charming::Controller
    include Ratacharm::ControllerHelpers

    focus_ring :details, :list
    slot(:list) { Ratacharm::Components::List.new(items: %w[a b]) }

    def show = draw(DetailsView.new(list: list))
  end

  # Panes from the spec: Rects, or nil/false for hidden ones.
  class PlacedView < Ratacharm::View
    def panes(_area) = {list: list_at, name: name_at}

    def draw(frame, _area)
      list.draw(frame, list_at) if list_at
      name.draw(frame, name_at) if name_at
    end
  end

  class PlacedController < Charming::Controller
    include Ratacharm::ControllerHelpers

    slot(:list) { Ratacharm::Components::List.new(items: %w[a b c]) }
    slot(:name) { Ratacharm::Components::TextInput.new(value: "abcdefgh") }
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end

  # A list pane from view math (`area.height - 6`) that starts above a short screen.
  module Offscreen
    class ShowView < Ratacharm::View
      def panes(area) = {list: Rect.new(x: 0, y: area.height - 6, width: 12, height: 6)}

      def draw(frame, area)
        list.draw(frame, panes(area)[:list])
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "picked=#{picked}"), Rect.new(x: 13, y: 0, width: 13, height: 1))
      end
    end

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      on_select :list, :pick
      slot(:list) { Ratacharm::Components::List.new(items: %w[alpha beta gamma delta epsilon zeta]) }

      def show = draw(ShowView.new(list: list, picked: @picked))

      def pick(item) = (@picked = item) && show
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end

  class ThemedApplication < Charming::Application
    theme :nord, built_in: "nord"
    theme :mocha, built_in: "catppuccin-mocha"
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::ControllerHelpers do
  let(:controller) { build_controller(ControllerHelpersSpec::HomeController, app: ControllerHelpersSpec::Application.new) }

  it "responds with the view itself as the body (no String coercion)" do
    response = controller.dispatch(:show)

    expect(response.body).to be_a(ControllerHelpersSpec::PanesView)
    expect(response).to render_text("> a", width: 20, height: 6)
  end

  it "registers declared panes as focus slots and mouse targets, skipping layout-only ones" do
    controller.dispatch(:show)

    targets = controller.mouse_targets
    expect(targets.map { |target| target[:name] }).to eq(%i[list button])
    expect(targets.first[:rect]).to have_attributes(x: 1, y: 2, width: 10, height: 3)
  end

  it "routes a click inside a pane to its component with pane-local coordinates" do
    controller.dispatch(:show)
    controller.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 3, y: 3))

    expect(controller.send(:component_for, :list).selected_item).to eq("b")
  end

  it "gives an open overlay scope without a pane the whole screen for the mouse, above the panes" do
    overlay = build_controller(ControllerHelpersSpec::OverlayController, app: ControllerHelpersSpec::Application.new)
    overlay.dispatch(:show)
    overlay.focus.push_scope([:confirm], origin: :modal)
    overlay.dispatch(:show)
    received = []
    overlay.send(:component_for, :confirm).define_singleton_method(:handle_mouse) { |event| received << [event.x, event.y] and nil }

    overlay.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 3, y: 1)) # on the list's pane

    expect(received).to eq([[3, 1]]) # screen coordinates, the list underneath untouched
    expect(overlay.send(:component_for, :list).selected_item).to eq("a")
    expect(overlay.mouse_targets.last).to include(name: :confirm)
  end

  it "drops clicks beside the panes of an open dialog's slots: no button is pressed, as in Charming" do
    controller.dispatch(:show)
    controller.focus.push_scope([:button], origin: :modal)
    controller.dispatch(:show)
    received = []
    controller.send(:component_for, :button).define_singleton_method(:handle_mouse) { |event| received << [event.x, event.y] and nil }

    controller.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 3, y: 3)) # the list's pane, behind the dialog
    controller.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 2, y: 6)) # the button's own pane

    expect(received).to eq([[1, 0]])
    expect(controller.send(:component_for, :list).selected_item).to eq("a")
    expect(controller.focus.current).to eq(:button)
  end

  it "lets the panes of an open scope's own slots take their clicks, pane-local, as Charming does" do
    controller.dispatch(:show)
    controller.focus.push_scope(%i[list button], origin: :modal)
    controller.dispatch(:show)
    pressed = []
    controller.send(:component_for, :button).define_singleton_method(:handle_mouse) { |event| pressed << [event.x, event.y] and nil }

    controller.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 3, y: 3)) # the focused list's pane, row 1
    expect(controller.send(:component_for, :list).selected_item).to eq("b")

    controller.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 2, y: 6)) # the other slot's pane
    expect([controller.focus.current, pressed]).to eq([:button, [[1, 0]]])
  end

  it "drops the previous view's mouse targets when a view without panes draws" do
    controller.dispatch(:show)
    controller.define_singleton_method(:show) { |_ = nil| draw(Ratacharm::View.new) }
    controller.dispatch(:show)

    expect(controller.mouse_targets).to be_empty
  end

  it "admits Ratacharm components into the implicit focus ring, next to Charming's" do
    expect(controller.focus.ring).to eq(%i[list button])

    mixed = Class.new(ControllerHelpersSpec::HomeController) { slot(:query) { Charming::Components::TextInput.new } }
    expect(build_controller(mixed, app: ControllerHelpersSpec::Application.new).focus.ring).to eq(%i[list button query])
  end

  it "keeps non-focusable components (overlays, display-only) off the Tab stops, not off the mouse" do
    overlays = build_controller(ControllerHelpersSpec::OverlayController, app: ControllerHelpersSpec::Application.new)
    expect(overlays.focus.ring).to eq(%i[list])

    overlays.dispatch(:show)
    expect(overlays.mouse_targets.map { |target| target[:name] }).to eq(%i[list label])

    overlays.dispatch_key(key_event("tab"))
    expect(overlays.focus.current).to eq(:list)
  end

  it "syncs focused through an explicit ring, skipping assigns that are no component" do
    first = Ratacharm::Components::Button.new(label: "x")
    second = Ratacharm::Components::Button.new(label: "y")
    second.focused = true
    controller_class = Class.new(Charming::Controller) do
      include Ratacharm::ControllerHelpers

      focus_ring :one, :two
      define_method(:show) { draw Ratacharm::View.new(one: first, two: second, count: 3) }
    end

    build_controller(controller_class).dispatch(:show)

    expect([first.focused, second.focused]).to eq([true, false])
  end

  it "syncs focused onto component assigns from the focus ring" do
    controller.dispatch(:show)
    list = controller.send(:component_for, :list)
    button = controller.send(:component_for, :button)
    expect([list.focused, button.focused]).to eq([true, false])

    controller.dispatch_key(key_event("tab"))
    expect([list.focused, button.focused]).to eq([false, true])
  end

  it "marks the focused slot's component under any assign name" do
    controller.define_singleton_method(:show) { |_ = nil| draw(Ratacharm::View.new(list: list, primary: list, field: button)) }
    controller.dispatch(:show)

    expect([controller.send(:component_for, :list).focused, controller.send(:component_for, :button).focused]).to eq([true, false])
  end

  it "keeps an explicit focus_ring's order and members as the Tab stops after a draw" do
    ringed = build_controller(ControllerHelpersSpec::RingController, app: ControllerHelpersSpec::Application.new)
    ringed.dispatch(:show)

    expect(ringed.focus.ring).to eq(%i[button list])
    expect(ringed.mouse_targets.map { |target| target[:name] }).to eq(%i[list extra button])
    ringed.dispatch_key(key_event("tab"))
    expect(ringed.focus.current).to eq(:list)

    ringed.define_singleton_method(:show) { draw(ControllerHelpersSpec::FirstFrameView.new(list: list)) }
    ringed.dispatch(:show)
    expect(ringed.focus.ring).to eq(%i[list]) # the button has no pane now
  end

  it "keeps the panes of focus_ring entries that have no slot" do
    details = build_controller(ControllerHelpersSpec::DetailsController, app: ControllerHelpersSpec::Application.new)
    details.dispatch(:show)

    expect(details.focus.ring).to eq(%i[details list])
    expect(details.mouse_targets.map { |target| target[:name] }).to eq(%i[list details])
  end

  it "shows the focus where the keys go on the first frame, after Charming commits the panes" do
    first = build_controller(ControllerHelpersSpec::FirstFrameController, app: ControllerHelpersSpec::Application.new)
    first.dispatch(:show)

    expect(first.focus.current).to eq(:list)
    expect([first.send(:component_for, :name).focused, first.send(:component_for, :list).focused]).to eq([false, true])
  end

  it "skips hidden panes and layout-only panes named like Kernel or Charming::Controller methods" do
    controller.define_singleton_method(:show) { |_ = nil| draw(ControllerHelpersSpec::KernelPanesView.new) }

    expect { controller.dispatch(:show) }.not_to output.to_stdout
    expect(controller.mouse_targets.map { |target| target[:name] }).to eq(%i[button])
  end

  describe "panes partly off the screen" do
    def rect(x, y, width, height) = ControllerHelpersSpec::Rect.new(x: x, y: y, width: width, height: height)

    def placed(list_at, name_at = nil, width: 80, height: 24)
      build_controller(ControllerHelpersSpec::PlacedController, app: ControllerHelpersSpec::Application.new,
        screen: Charming::Screen.new(width: width, height: height)).tap do |controller|
        controller.define_singleton_method(:show) { draw(ControllerHelpersSpec::PlacedView.new(list: list, name: name, list_at: list_at, name_at: name_at)) }
        controller.dispatch(:show)
      end
    end

    def target(controller, name) = controller.mouse_targets.find { |target| target[:name] == name }

    it "registers the part at non-negative coordinates as the pane's rect and inner_rect" do
      target = target(placed(rect(-3, -2, 10, 6)), :list)

      expect(target[:rect]).to have_attributes(x: 0, y: 0, width: 7, height: 4)
      expect(target[:inner_rect]).to have_attributes(x: 0, y: 0, width: 7, height: 4)
    end

    it "registers the part on the screen of a pane past its right and bottom edges" do
      target = target(placed(rect(20, 2, 10, 6), width: 26, height: 4), :list)

      expect(target[:rect]).to have_attributes(x: 20, y: 2, width: 6, height: 2)
      expect(target[:inner_rect]).to have_attributes(x: 20, y: 2, width: 6, height: 2)
    end

    it "still skips hidden panes, nil or false" do
      expect(placed(nil, false).mouse_targets).to be_empty
    end

    it "hits the drawn column of a pane that starts left of the screen" do
      controller = placed(nil, rect(-3, 1, 12, 1), width: 26, height: 4)
      expect(screen_text(controller.dispatch(:show), width: 26, height: 4).lines[1]).to start_with("abcdefgh ")

      controller.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 2, y: 1)) # on the drawn "c"
      controller.dispatch_key(key_event("X"))

      expect(controller.component_for(:name).value).to eq("abXcdefgh")
    end

    it "hits the drawn row of a pane that starts above the screen, end to end" do
      app = ControllerHelpersSpec::Offscreen::Application.new
      frames = run_app(app, click(1, 0), release(1, 0), keystroke("enter"), width: 26, height: 4)

      expect(frames.first.lines.first).to start_with("> alpha")
      expect(frames.last.lines.first).to include("picked=alpha")
    end
  end

  it "draws lambda bodies too, with no panes" do
    controller.define_singleton_method(:show) do |_ = nil|
      draw(->(frame) { frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "lambda"), frame.area) })
    end

    expect(controller.dispatch(:show)).to render_text("lambda", width: 10, height: 1)
    expect(controller.mouse_targets).to be_empty
  end

  describe "theming" do
    it "leaves views and components unthemed when the app registers no theme" do
      response = controller.dispatch(:show)

      expect(response.body.theme).to be_nil
      expect(controller.send(:component_for, :list).theme).to be_nil
    end

    it "hands the app's active theme to the view and its components, following use_theme" do
      app = ControllerHelpersSpec::ThemedApplication.new
      themed = build_controller(ControllerHelpersSpec::HomeController, app: app)

      expect(themed.dispatch(:show).body.theme).to equal(app.class.themes[:nord])
      expect(themed.send(:component_for, :list).theme).to equal(app.class.themes[:nord])

      app.use_theme(:mocha)
      expect(themed.dispatch(:show).body.theme).to equal(app.class.themes[:mocha])
      expect(themed.send(:component_for, :list).theme).to equal(app.class.themes[:mocha])
    end

    it "follows use_theme on a view drawn more than once" do
      app = ControllerHelpersSpec::ThemedApplication.new
      view = Ratacharm::View.new
      themed = build_controller(ControllerHelpersSpec::HomeController, app: app)
      themed.define_singleton_method(:show) { |_ = nil| draw(view) }
      themed.dispatch(:show)

      app.use_theme(:mocha)
      expect(themed.dispatch(:show).body.theme).to equal(app.class.themes[:mocha])
    end

    it "keeps a theme the view brings itself" do
      own = Charming::UI::Theme.load_builtin("phosphor")
      view = Ratacharm::View.new(theme: own)
      themed = build_controller(ControllerHelpersSpec::HomeController, app: ControllerHelpersSpec::ThemedApplication.new)
      themed.define_singleton_method(:show) { |_ = nil| draw(view) }

      expect(themed.dispatch(:show).body.theme).to equal(own)
    end
  end
end
