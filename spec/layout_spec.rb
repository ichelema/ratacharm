# frozen_string_literal: true

require "spec_helper"

module LayoutSpec
  Tag = SpecSupport::Tag

  # A 6-column sidebar slot on the left, the screen's view beside it.
  class AppLayout < Ratacharm::Layout
    def panes(area) = {sidebar: split(area).first, **super}

    def content_area(area) = split(area).last

    def draw(frame, area)
      sidebar.draw(frame, split(area).first)
      super
    end

    private

    def split(area)
      RatatuiRuby::Layout::Layout.split(area, direction: :horizontal,
        constraints: [RatatuiRuby::Layout::Constraint.length(6), RatatuiRuby::Layout::Constraint.fill(1)])
    end
  end

  class TagView < Ratacharm::View
    def panes(area) = {tag: area}

    def draw(frame, area) = tag.draw(frame, area)
  end

  class BaseController < Charming::Controller
    include Ratacharm::ControllerHelpers

    layout AppLayout
    slot(:sidebar) { Tag.new(text: "side") }
  end

  class HomeController < BaseController
    slot(:tag) { Tag.new(text: "main") }

    def show = draw(TagView.new(tag: tag))
  end

  class ShellController < HomeController
    include Ratacharm::Shell

    command "Quit", :quit
  end

  class BareController < HomeController
    layout nil
  end

  # A one-row slot over the content, named like Kernel#select (as a Select
  # slot often is): panes and content_area size from it.
  class PickerLayout < Ratacharm::Layout
    def panes(area) = {select: area.with(height: select.height), **super}

    def content_area(area) = area.with(y: area.y + select.height, height: area.height - select.height)

    def draw(frame, area)
      select.draw(frame, area.with(height: select.height))
      super
    end
  end

  class PickerController < HomeController
    layout PickerLayout
    slot(:select) { Tag.new(text: "pick") }
  end

  # A header row over the tag, split with ratatui's Layout.split, which raises
  # RangeError on a negative Rect.
  class SplitView < Ratacharm::View
    def panes(area) = {tag: rows(area).last}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "head"), rows(area).first)
      tag.draw(frame, rows(area).last)
    end

    private

    def rows(area)
      RatatuiRuby::Layout::Layout.split(area, direction: :vertical,
        constraints: [RatatuiRuby::Layout::Constraint.length(1), RatatuiRuby::Layout::Constraint.fill(1)])
    end
  end

  # PickerLayout over a real Select: open, it is taller than a short screen.
  class DropdownController < HomeController
    layout PickerLayout
    slot(:select) { Ratacharm::Components::Select.new(options: %w[o1 o2 o3 o4 o5 o6]) }

    def show = draw(SplitView.new(tag: tag))
  end

  class DropdownApplication < Charming::Application
    routes { root "dropdown#show" }
  end

  # A Charming string layout: it wraps `render`, `draw` skips it.
  class StringLayout < Charming::View
    def render = "framed #{yield_content}"
  end

  class StringLayoutController < Charming::Controller
    include Ratacharm::ControllerHelpers

    layout StringLayout

    def show = draw(Ratacharm::View.new)

    def text = render("hi")

    def raw = draw(->(_frame) {})
  end

  class ThemedApplication < Charming::Application
    theme :nord, built_in: "nord"
    theme :mocha, built_in: "catppuccin-mocha"
    routes { root "home#show" }
  end

  # A status bar on the last row, read with controller.component_for as the
  # README says: no pane, so no assign. The explicit focus_ring leaves the slot
  # unbuilt until the layout draws it.
  class StatusLayout < Ratacharm::Layout
    def content_area(area) = area.with(height: area.height - 1)

    def draw(frame, area)
      controller.component_for(:status).draw(frame, area.with(y: area.y + area.height - 1, height: 1))
      super
    end
  end

  class StatusController < Charming::Controller
    include Ratacharm::ControllerHelpers

    layout StatusLayout
    focus_ring :tag
    slot(:tag) { Tag.new(text: "main") }
    slot(:status) { Ratacharm::Components::StatusBar.new(left: "3 jobs") }
    slot(:panel) { Ratacharm::View.new } # a plain View: no focus flag to take

    def show = draw(TagView.new(tag: tag))
  end

  # A Tag painted with the theme: its focus style while focused.
  class ThemedTag < Tag
    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "#{"*" if focused}#{text}", style: focused ? focus_style : theme_style(:text)), area)
    end
  end

  # A pane named like Object#display, which no assign can take: the layout
  # reads its slot with controller.component_for.
  class DisplayLayout < Ratacharm::Layout
    def panes(area) = {display: area.with(height: 1), **super}

    def content_area(area) = area.with(y: area.y + 1, height: area.height - 1)

    def draw(frame, area)
      controller.component_for(:display).draw(frame, area.with(height: 1))
      super
    end
  end

  class DisplayController < Charming::Controller
    include Ratacharm::ControllerHelpers

    layout DisplayLayout
    slot(:display) { ThemedTag.new(text: "shown") }
    slot(:tag) { Tag.new(text: "main") }

    def show = draw(TagView.new(tag: tag))
  end

  # DisplayLayout's slot under the content and read once, in panes: before
  # Charming moves the focus to the first pane (tag) when the action returns.
  class MemoLayout < Ratacharm::Layout
    def panes(area) = {**super, display: row(area)}

    def content_area(area) = area.with(height: area.height - shown.height)

    def draw(frame, area)
      shown.draw(frame, row(area))
      super
    end

    private

    def shown = @shown ||= controller.component_for(:display)

    def row(area) = area.with(y: area.y + area.height - shown.height, height: shown.height)
  end

  class MemoController < DisplayController
    layout MemoLayout
  end

  # A theme picker on the last row, in a slot and a pane named theme: in a
  # layout `theme` is the app's, so it reads the slot with component_for. The
  # open list goes above the field, the only side with room.
  class ThemeLayout < Ratacharm::Layout
    def panes(area) = {**super, theme: field(area)}

    def content_area(area) = area.with(height: area.height - 1)

    def draw(frame, area)
      super
      picker.draw(frame, field(area))
    end

    private

    def picker = controller.component_for(:theme)

    def field(area) = picker.rect(area.with(y: area.y + area.height - 1, height: 1))
  end

  class ThemeController < HomeController
    layout ThemeLayout
    slot(:theme) { Ratacharm::Components::Select.new(options: %w[nord mocha]) }
  end

  # A form on the content's last rows, its pane from rect: the Select's list
  # opens above the field.
  class FormLayout < Ratacharm::Layout
    def panes(area) = {**super, form: field(area)}

    def content_area(area) = area.with(height: area.height - 3)

    def draw(frame, area)
      super
      form.draw(frame, field(area))
    end

    def field(area) = form.rect(area.with(y: area.bottom - 2, width: 24, height: 1))
  end

  class FormController < HomeController
    layout FormLayout
    slot(:form) { Ratacharm::Components::Form.new(fields: [{name: :color, input: Ratacharm::Components::Select.new(options: %w[red green blue])}]) }
  end

  # A screen previewing another theme: its view pins its own `theme:`.
  class PreviewView < Ratacharm::View
    def draw(frame, area) = frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "x", style: theme_style(:text)), area.with(width: 1, height: 1))
  end

  class PreviewController < BaseController
    def show = draw(PreviewView.new(theme: Charming::UI::Theme.load_builtin("catppuccin-mocha")))
  end
end

RSpec.describe Ratacharm::Layout do
  let(:controller) { build_controller(LayoutSpec::HomeController) }

  def component(name) = controller.component_for(name)

  # PickerController with its slot named *name*: panes and content_area size
  # from the slot. *own* adds methods to the layout class; *slot* builds the
  # slot's component, *show* replaces the controller's action.
  def picker_named(name, slot: proc { LayoutSpec::Tag.new(text: "pick") }, show: nil, &own)
    layout_class = Class.new(Ratacharm::Layout) do
      define_method(:picked) { send(name) }
      define_method(:panes) { |area| {name => area.with(height: picked.height), **super(area)} }

      def content_area(area) = area.with(y: area.y + picked.height, height: area.height - picked.height)

      def draw(frame, area)
        picked.draw(frame, area.with(height: picked.height))
        super
      end
    end
    layout_class.class_eval(&own) if own
    Class.new(LayoutSpec::HomeController) do
      layout layout_class
      slot(name, &slot)
      define_method(:show, &show) if show
    end.then { |controller_class| build_controller(controller_class) }
  end

  def picker_rows(picker) = screen_text(picker.dispatch(:show), width: 10, height: 2).lines.map(&:rstrip)

  it "draws the chrome and the screen's view in content_area" do
    lines = screen_text(controller.dispatch(:show), width: 20, height: 2).lines

    expect(lines.first).to start_with("*side main")
  end

  it "moves the content's panes into content_area and adds the layout's slot panes" do
    controller.dispatch(:show)

    targets = controller.mouse_targets.to_h { |target| [target[:name], target[:rect]] }
    expect(targets.keys).to eq(%i[sidebar tag])
    expect(targets[:tag]).to have_attributes(x: 6, y: 0, width: 74, height: 24)
    expect(controller.focus.ring).to eq(%i[sidebar tag])
  end

  it "routes clicks to the layout's slot and to the content's panes" do
    controller.dispatch(:show)
    controller.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 2, y: 1))
    controller.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 10, y: 3))

    expect(component(:sidebar).clicks).to eq([[2, 1]])
    expect(component(:tag).clicks).to eq([[4, 3]])
  end

  it "syncs the focus flag onto the layout's slot component" do
    controller.dispatch(:show)
    expect([component(:sidebar).focused, component(:tag).focused]).to eq([true, false])

    response = controller.dispatch_key(key_event("tab"))
    expect([component(:sidebar).focused, component(:tag).focused]).to eq([false, true])
    expect(screen_text(response, width: 20, height: 1)).to start_with("side  *main")
  end

  it "hands the app theme to the layout, the content view and every component" do
    app = LayoutSpec::ThemedApplication.new
    themed = build_controller(LayoutSpec::HomeController, app: app)
    nord = app.class.themes[:nord]

    body = themed.dispatch(:show).body

    expect([body.theme, body.content.theme]).to all(equal(nord))
    expect([themed.component_for(:sidebar).theme, themed.component_for(:tag).theme]).to all(equal(nord))
  end

  it "themes a slot the layout reads with controller.component_for, built while the layout draws, following use_theme" do
    app = LayoutSpec::ThemedApplication.new
    controller = build_controller(LayoutSpec::StatusController, app: app)
    footer = ->(name) { Ratacharm::Theme.style(app.class.themes[name], :footer).then { |style| [style.fg, style.bg] } }
    status_cell = lambda do
      body = controller.dispatch(:show).body
      headless(20, 2) do
        Ratacharm::Renderer.new.render(body)
        RatatuiRuby.get_cell_at(0, 1).then { |status| [status.fg, status.bg] }
      end
    end

    expect(status_cell.call).to eq(footer.call(:nord))
    app.use_theme(:mocha)
    expect(status_cell.call).to eq(footer.call(:mocha))
    expect(footer.call(:mocha)).not_to eq(footer.call(:nord))
    expect(controller.component_for(:status).focused).to be(false)
    expect(controller.component_for(:panel)).to be_a(Ratacharm::View) # no focused= on a plain View
  end

  it "themes a slot read before the focus exists and leaves its focus flag alone" do
    app = LayoutSpec::ThemedApplication.new
    controller = build_controller(LayoutSpec::StatusController, app: app)

    expect(controller.component_for(:status)).to have_attributes(theme: equal(app.class.themes[:nord]), focused: nil)
  end

  it "gives focus and theme to the slot of a pane with a reserved name, and takes the focus back" do
    app = LayoutSpec::ThemedApplication.new
    controller = build_controller(LayoutSpec::DisplayController, app: app)
    rows = ->(response) { screen_text(response, width: 10, height: 2).lines.map(&:rstrip) }

    response = controller.dispatch(:show)
    expect(rows.call(response)).to eq(["*shown", "main"])
    focus_fg = headless(10, 2) do
      Ratacharm::Renderer.new.render(response.body)
      RatatuiRuby.get_cell_at(0, 0).fg
    end
    expect(focus_fg).to eq(Ratacharm::Theme.style(app.class.themes[:nord], :title).fg)
    expect(controller.component_for("display").focused).to be(true) # Charming takes a String too
    expect(rows.call(controller.dispatch_key(key_event("tab")))).to eq(["shown", "*main"])
  end

  it "shows one focus on the first frame when a layout keeps a slot it read before the focus moved" do
    controller = build_controller(LayoutSpec::MemoController)

    expect(screen_text(controller.dispatch(:show), width: 10, height: 2).lines.map(&:rstrip)).to eq(["*main", "shown"])
  end

  # Charming keeps a scope's names as given.
  it "focuses a slot read by its Symbol when a scope names it with a String" do
    controller = build_controller(LayoutSpec::DisplayController)
    controller.dispatch(:show)
    controller.focus.push_scope(["display"])

    expect(controller.component_for(:display).focused).to be(true)
  end

  # Charming would call Kernel#format as a slot of that name.
  it "unfocuses a slot read while a scope focuses a name that is no slot" do
    controller = build_controller(LayoutSpec::DisplayController)
    controller.dispatch(:show)
    controller.focus.push_scope([:format])

    expect(controller.component_for(:display).focused).to be(false)
  end

  # Charming's layout_assigns end with the controller's theme.
  it "paints the chrome with the app theme under a view that pins its own, which keeps it" do
    app = LayoutSpec::ThemedApplication.new
    body = build_controller(LayoutSpec::PreviewController, app: app).dispatch(:show).body
    background = ->(theme) { Ratacharm::Theme.style(theme, :text).bg }

    cells = headless(20, 2) do
      Ratacharm::Renderer.new.render(body)
      [RatatuiRuby.get_cell_at(19, 1).bg, RatatuiRuby.get_cell_at(6, 0).bg] # an empty cell, the view's widget
    end

    expect(cells).to eq([background.call(app.class.themes[:nord]), background.call(body.content.theme)])
    expect(background.call(body.content.theme)).not_to eq(background.call(app.class.themes[:nord]))
  end

  # The slot's component took the place of the layout's theme: NoMethodError on style.
  it "draws a slot named theme in a layout pane and paints with the app theme" do
    [LayoutSpec::ThemedApplication.new, nil].each do |app|
      picking = build_controller(LayoutSpec::ThemeController, app: app, screen: Charming::Screen.new(width: 10, height: 4))
      theme = app && app.class.themes[:nord]

      body = picking.dispatch(:show).body
      rows, background = headless(10, 4) do
        Ratacharm::Renderer.new.render(body)
        [RatatuiRuby.get_buffer_content.lines.map(&:rstrip), RatatuiRuby.get_cell_at(9, 1).bg]
      end

      expect(rows).to eq(["*main", "", "", "nord ▾"])
      expect(body.theme).to equal(theme)
      expect(background).to eq(theme && Ratacharm::Theme.style(theme, :text).bg)
    end
  end

  # A slot can build more than a Ratacharm::Component, and none of it is a theme.
  it "paints with the app theme over a slot named theme that builds anything else" do
    app = LayoutSpec::ThemedApplication.new
    layout_class = Class.new(Ratacharm::Layout) { def panes(area) = {**super, theme: area.with(height: 1)} }

    [Ratacharm::View.new, Charming::Components::Badge.new("new"), "text", nil].each do |built|
      controller_class = Class.new(LayoutSpec::HomeController) do
        layout layout_class
        slot(:theme) { built }
      end
      body = build_controller(controller_class, app: app).dispatch(:show).body

      expect(screen_text(body, width: 10, height: 2)).to include("main")
      expect(body.theme).to equal(app.class.themes[:nord])
    end
  end

  it "gives a slot named theme the clicks, the focus and the screen's area of its layout pane" do
    picking = build_controller(LayoutSpec::ThemeController, app: LayoutSpec::ThemedApplication.new, screen: Charming::Screen.new(width: 10, height: 4))
    picking.dispatch(:show)
    picking.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 1, y: 3))

    expect(screen_text(picking.dispatch(:show), width: 10, height: 4).lines.map(&:rstrip)).to eq(["main", "> nord", "  mocha", "nord ▴"])
    expect(picking.focus.current).to eq(:theme)
  end

  it "opens a Form's Select above its field in a layout pane from rect, and picks on a click" do
    form = build_controller(LayoutSpec::FormController, screen: Charming::Screen.new(width: 40, height: 8))
    form.dispatch(:show)
    form.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 3, y: 7))

    opened = screen_text(form.dispatch(:show), width: 40, height: 8).lines.map(&:rstrip)
    expect(opened[4..7]).to eq(["  > red", "    green", "    blue", "  red ▴"])

    form.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 3, y: 5))
    expect(screen_text(form.dispatch(:show), width: 40, height: 8).lines.map(&:rstrip)[7]).to eq("  green ▾")
    expect(form.component_for(:form).values).to eq(color: "green")
  end

  it "keeps the theme given to a layout built by hand" do
    mocha = Charming::UI::Theme.load_builtin("catppuccin-mocha")

    expect(described_class.new(content: Ratacharm::View.new, theme: mocha).theme).to equal(mocha)
  end

  # warn counts uplevel: from its caller: the reader's own frame came first.
  it "names the layout's line in a warning from panes, over a slot named warn", :warnings do
    line = __LINE__ + 3
    warned = picker_named(:warn) do
      def panes(area)
        warn("narrow", uplevel: 0)
        {warn: area.with(height: 1), **super}
      end
    end

    expect { warned.dispatch(:show) }.to output("#{__FILE__}:#{line}: warning: narrow\n" * 2).to_stderr # the probe's panes, then the layout's
  end

  it "gives the layout Charming's layout assigns" do
    body = controller.dispatch(:show).body

    expect(body).to be_a(LayoutSpec::AppLayout)
    expect(body.content).to be_a(LayoutSpec::TagView)
    expect(body.screen).to equal(controller.screen)
    expect(body.controller).to equal(controller)
    expect(body.tag).to equal(component(:tag))
  end

  it "gives a slot pane the slot's component even when the view has an assign of that name" do
    controller.define_singleton_method(:show) { draw(LayoutSpec::TagView.new(tag: tag, sidebar: :collapsed)) }
    body = controller.dispatch(:show).body

    expect(body.sidebar).to equal(component(:sidebar))
    expect(screen_text(body, width: 20, height: 1)).to start_with("*side main")
  end

  it "leaves the view's assign to a pane of a focus_ring entry without a component" do
    ring_only = Class.new(Charming::Controller) do
      include Ratacharm::ControllerHelpers

      layout LayoutSpec::AppLayout
      focus_ring :sidebar, :tag
      slot(:tag) { LayoutSpec::Tag.new(text: "main") }
      define_method(:show) { draw(LayoutSpec::TagView.new(tag: tag, sidebar: LayoutSpec::Tag.new(text: "mine"))) }
    end

    expect(screen_text(build_controller(ring_only).dispatch(:show), width: 20, height: 1)).to start_with("*mine main")
  end

  it "keeps the view as the layout's content next to a slot and pane named content" do
    view = Class.new(Ratacharm::View) { def panes(area) = {content: area} }
    main = Class.new(LayoutSpec::BaseController) do
      slot(:content) { LayoutSpec::Tag.new(text: "body") }
      define_method(:show) { draw(view.new(content: content)) }
    end.then { |controller_class| build_controller(controller_class) }

    expect(main.dispatch(:show).body.content).to be_a(view)
    expect(main.mouse_targets.map { |target| target[:name] }).to eq(%i[sidebar content])
  end

  it "keeps a slot pane named like a method every object has out of the layout's assigns" do
    view = Class.new(Ratacharm::View) do
      def panes(area) = {display: area}

      def draw(frame, area) = readout.draw(frame, area)
    end
    calculator = Class.new(LayoutSpec::BaseController) do
      slot(:display) { LayoutSpec::Tag.new(text: "0") }
      define_method(:show) { draw(view.new(readout: display)) }
    end.then { |controller_class| build_controller(controller_class) }

    expect(screen_text(calculator.dispatch(:show), width: 10, height: 1)).to start_with("*side 0")
    expect(calculator.mouse_targets.map { |target| target[:name] }).to eq(%i[sidebar display])
  end

  it "lets panes and content_area size from a slot component" do
    picker = build_controller(LayoutSpec::PickerController)
    response = picker.dispatch(:show)

    expect(screen_text(response, width: 10, height: 2).lines.map(&:rstrip)).to eq(%w[*pick main])
    expect(picker.mouse_targets.map { |target| target[:name] }).to eq(%i[select tag])
  end

  # ActiveSupport's Object#presence returns the object itself: the probe read
  # the layout instead of the slot, and .height raised NoMethodError.
  it "lets panes and content_area read a slot named like a public method a library adds to every object" do
    Object.define_method(:presence) { self }
    picker = picker_named(:presence)

    expect(picker_rows(picker)).to eq(%w[*pick main])
    expect(picker.mouse_targets.map { |target| target[:name] }).to eq(%i[presence tag])
  ensure
    Object.remove_method(:presence)
  end

  it "lets panes and content_area read a slot named like a private method of Object, as a top-level def is" do
    Object.class_eval { private def status = :helper }
    picker = picker_named(:status)

    expect(picker_rows(picker)).to eq(%w[*pick main])
    expect(picker.mouse_targets.map { |target| target[:name] }).to eq(%i[status tag])
  ensure
    Object.remove_method(:status)
  end

  # The probe's reader is the view's: called with arguments the name reaches
  # the method it hides, which raised ArgumentError.
  it "lets the layout call the method a slot hides with arguments" do
    Object.define_method(:presence) { |rows = nil, **options, &block| block&.call || rows || options[:rows] || self }
    picker = picker_named(:presence) do
      def content_area(area) = area.with(y: area.y + presence(1), height: area.height - presence(rows: 1) - presence { 0 })
    end

    expect(picker_rows(picker)).to eq(%w[*pick main])
  ensure
    Object.remove_method(:presence)
  end

  # As in the layout that draws, a slot without a component leaves the
  # view's assign of the same name to the probe.
  it "lets the probe read the view's assign when the slot of that name has no component" do
    Object.define_method(:presence) { self }
    picker = picker_named(:presence, slot: proc {},
      show: proc { draw(LayoutSpec::TagView.new(tag: tag, presence: LayoutSpec::Tag.new(text: "assign"))) })

    expect(picker_rows(picker)).to eq(%w[*assign main])
  ensure
    Object.remove_method(:presence)
  end

  # The probe keeps the layout's own method too: format is a row count here,
  # which the slot's component cannot stand for.
  it "keeps the layout's own method over a slot of the same name in the probe" do
    layout_class = Class.new(Ratacharm::Layout) do
      def format = 1

      def panes(area) = {format: area.with(height: format), **super}

      def content_area(area) = area.with(y: area.y + format, height: area.height - format)
    end
    picker = Class.new(LayoutSpec::HomeController) do
      layout layout_class
      slot(:format) { LayoutSpec::Tag.new(text: "pick") }
    end.then { |controller_class| build_controller(controller_class) }

    expect(picker_rows(picker)).to eq(["", "main"])
  end

  # The layout's own methods, its class's or an included module's, win over a
  # slot of the same name in the probe and in the layout that draws.
  it "keeps the layout's own methods over a slot named like a method of every object" do
    Object.define_method(:presence) { self }
    own_presence = picker_named(:presence) { def presence = LayoutSpec::Tag.new(text: "own") }
    helpers = Module.new { def format = LayoutSpec::Tag.new(text: "own") }
    own_format = picker_named(:format) { include helpers }

    expect([picker_rows(own_presence), picker_rows(own_format)]).to eq([%w[own main], %w[own main]])
  ensure
    Object.remove_method(:presence)
  end

  it "sizes a slot pane from the slot's component when the view has an assign of that name" do
    top = Class.new(Ratacharm::Layout) do
      def panes(area) = {sidebar: area.with(height: sidebar.height), **super}

      def content_area(area) = area.with(y: area.y + sidebar.height, height: area.height - sidebar.height)

      def draw(frame, area)
        sidebar.draw(frame, area.with(height: sidebar.height))
        super
      end
    end
    stacked = Class.new(LayoutSpec::HomeController) do
      layout top
      def show = draw(LayoutSpec::TagView.new(tag: tag, sidebar: :collapsed))
    end

    expect(screen_text(build_controller(stacked).dispatch(:show), width: 10, height: 2).lines.map(&:rstrip)).to eq(%w[*side main])
  end

  describe "content_area" do
    # The areas the content view gets from the layout's draw and panes.
    def handed(content_area, area: RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 30, height: 6))
      seen = {}
      content = Class.new(Ratacharm::View) do
        define_method(:draw) { |_frame, given| seen[:draw] = given }
        define_method(:panes) { |given| (seen[:panes] = given) && {} }
      end.new
      layout = Class.new(described_class) { define_method(:content_area, &content_area) }.new(content: content)

      draw_text(width: 30, height: 6) { |frame, _| layout.draw(frame, area) }
      layout.panes(area)
      seen
    end

    it "hands the view no negative size when the chrome leaves no room: in draw and in panes" do
      seen = handed(->(area) { area.with(y: area.y + 7, height: area.height - 7) })

      expect(seen[:draw]).to have_attributes(x: 0, y: 7, width: 30, height: 0)
      expect(seen[:panes]).to have_attributes(x: 0, y: 7, width: 30, height: 0)
    end

    it "hands the view a valid content_area as it is, also where it reaches past the layout's area" do
      wide = RatatuiRuby::Layout::Rect.new(x: 25, y: 0, width: 10, height: 6)
      seen = handed(->(_area) { wide })

      expect(seen[:draw]).to eq(wide)
      expect(seen[:panes]).to eq(wide)
    end

    it "keeps a view that splits its area on screen while an open dropdown leaves it no room" do
      frames = run_app(LayoutSpec::DropdownApplication.new, keystroke("enter"), width: 30, height: 6)

      expect(frames.last.lines.map(&:rstrip)).to eq(["o1 ▴", "> o1", "  o2", "  o3", "  o4", "  o5"])
    end
  end

  it "keeps the layout's own helpers over slots of the same name" do
    split = build_controller(Class.new(LayoutSpec::HomeController) { slot(:split) { LayoutSpec::Tag.new(text: "split") } })

    expect(screen_text(split.dispatch(:show), width: 20, height: 1)).to start_with("*side main")
  end

  it "draws the content on the whole area without a content_area" do
    plain = build_controller(Class.new(LayoutSpec::HomeController) { layout Class.new(Ratacharm::Layout) })
    plain.dispatch(:show)

    expect(plain.mouse_targets.map { |target| target[:rect] }).to contain_exactly(have_attributes(x: 0, y: 0, width: 80, height: 24))
  end

  it "keeps Charming's render plain: a Ratacharm::Layout wraps draw only" do
    controller.define_singleton_method(:status) { render("plain status") }
    controller.define_singleton_method(:noop) { nil }

    expect(controller.dispatch(:status).body).to eq("plain status")
    expect(controller.dispatch(:noop).body).to eq("") # Charming's implicit render("")
  end

  it "keeps the Shell palette over the layout" do
    shell = build_controller(LayoutSpec::ShellController)
    response = shell.dispatch(:open_palette)

    expect(response.body.__getobj__).to be_a(LayoutSpec::AppLayout)
    expect(response).to render_text("Search commands", width: 40, height: 12)
  end

  it "leaves draw alone with `layout nil`, Charming string layouts and lambdas" do
    expect(build_controller(LayoutSpec::BareController).dispatch(:show).body).to be_a(LayoutSpec::TagView)

    strings = build_controller(LayoutSpec::StringLayoutController)
    expect(strings.dispatch(:show).body).to be_an_instance_of(Ratacharm::View)
    expect(strings.dispatch(:raw).body).to be_a(Proc)
    expect(strings.dispatch(:text).body).to eq("framed hi")

    controller.define_singleton_method(:raw) { draw(->(frame) { frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "raw"), frame.area) }) }
    response = controller.dispatch(:raw) # under a Ratacharm::Layout
    expect(response.body).to be_a(Proc)
    expect(response).to render_text("raw", width: 10, height: 1)
  end

  # The Renderer draws any object with draw(frame, area); without assigns it
  # has nothing to hand the layout, so it gets the whole frame.
  it "leaves a body that only responds to draw out of the layout, on the whole frame" do
    given = nil
    card = Object.new
    card.define_singleton_method(:draw) do |frame, area|
      given = area
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "card"), area)
    end
    controller.define_singleton_method(:card) { draw(card) }

    response = controller.dispatch(:card)

    expect(response.body).to equal(card)
    expect(screen_text(response, width: 20, height: 2).lines.map(&:rstrip)).to eq(["card", ""])
    expect(given).to have_attributes(x: 0, y: 0, width: 20, height: 2)
  end
end
