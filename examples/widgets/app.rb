# frozen_string_literal: true

# Demo of the interactive components: Button, TextInput, Tabs, Table, Viewport
# and a Modal. Tab cycles focus; enter/click activate; a click on a table
# header sorts; the wheel scrolls; d asks to reset the counter; q quits.
# Run with: bundle exec ruby examples/widgets/app.rb
require "ratacharm"

module WidgetsDemo
  PLANETS = [
    ["Mercury", "0.39 AU"], ["Venus", "0.72 AU"], ["Earth", "1.00 AU"],
    ["Mars", "1.52 AU"], ["Jupiter", "5.20 AU"], ["Saturn", "9.58 AU"],
    ["Uranus", "19.2 AU"], ["Neptune", "30.1 AU"]
  ].freeze

  LOREM = {
    "Lorem" => (1..120).map { |i| "line #{i} — scroll me with the wheel or arrows" }.join("\n"),
    "Numbers" => (1..120).map { |i| (i**2).to_s }.join("\n"),
    "Help" => "tab → focus\nenter/click → activate\nleft/right → switch tab\nwheel → scroll\nd → reset the counter\nq → quit"
  }.freeze

  class DemoView < Ratacharm::View
    HEADER = 2
    MIN_WIDTH = 26 # the button and its margin
    MIN_HEIGHT = 6 # down to the table's header and one planet

    # Button and input share a row, the tabs sit on the next one above the
    # viewport, so no pane overlaps another on a narrow terminal. Without room
    # the input has no pane: a 0-wide one would be an invisible Tab stop.
    # On a terminal too small for the rest, the notice is the only pane: it has
    # no component, so the hidden controls get no key and no click.
    def panes(area)
      return {notice: area} if area.width < MIN_WIDTH || area.height < MIN_HEIGHT

      half = area.width / 2
      body = area.height - HEADER - 2
      {
        demo_button: RatatuiRuby::Layout::Rect.new(x: 2, y: HEADER, width: 24, height: 1),
        name_input: (RatatuiRuby::Layout::Rect.new(x: 28, y: HEADER, width: area.width - 30, height: 1) if area.width > 30),
        tabs: RatatuiRuby::Layout::Rect.new(x: half, y: HEADER + 1, width: area.width - half - 2, height: 1),
        table: RatatuiRuby::Layout::Rect.new(x: 2, y: HEADER + 2, width: half - 4, height: body),
        viewport: RatatuiRuby::Layout::Rect.new(x: half, y: HEADER + 2, width: area.width - half - 2, height: body)
      }
    end

    def draw(frame, area)
      rects = panes(area)
      rects[:notice] ? draw_notice(frame, area) : draw_controls(frame, area, rects)
      confirm&.draw(frame, area) # last: draws over everything
    end

    private

    def draw_notice(frame, area)
      text = "Terminal too small\nmin #{MIN_WIDTH}x#{MIN_HEIGHT} · q quits"
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: text), area)
    end

    def draw_controls(frame, area, rects)
      status = "clicks: #{clicks} · picked: #{picked || "-"} · #{hello || "…"}\n" \
        "q quits · d resets · tab focus · enter/click activate · wheel scrolls"
      frame.render_widget(
        RatatuiRuby::Widgets::Paragraph.new(text: status),
        RatatuiRuby::Layout::Rect.new(x: 2, y: 0, width: area.width - 4, height: 2)
      )
      demo_button.draw(frame, rects[:demo_button])
      name_input.draw(frame, rects[:name_input]) if rects[:name_input]
      tabs.draw(frame, rects[:tabs])
      table.draw(frame, rects[:table])
      viewport.draw(frame, rects[:viewport])
    end
  end

  class DemoController < Charming::Controller
    include Ratacharm::ControllerHelpers

    focus_ring :demo_button, :name_input, :tabs, :table, :viewport, :notice

    key "q", :quit
    key "d", :ask_reset
    on_select :demo_button, :bump
    on_select :tabs, :switch_tab
    on_select :table, :pick
    on_submit :name_input, :hello
    on_submit :confirm, :do_reset
    on_cancel :confirm, :keep

    slot(:demo_button) { Ratacharm::Components::Button.new(label: -> { "[ Clicked #{@clicks} times ]" }) }
    slot(:name_input) { Ratacharm::Components::TextInput.new(placeholder: "type your name, enter greets") }
    slot(:tabs) { Ratacharm::Components::Tabs.new(titles: LOREM.keys) }
    slot(:table) do
      Ratacharm::Components::Table.new(rows: PLANETS, header: ["Planet", "Distance"])
    end
    slot(:viewport) { Ratacharm::Components::Viewport.new(content: LOREM.values.first) }
    slot(:confirm) do
      Ratacharm::Components::Modal.new(
        title: "Reset", message: -> { "Reset the counter? (now #{@clicks})" }
      )
    end

    def show
      @clicks ||= 0
      text = LOREM.fetch(tabs.selected_title)
      viewport.scroll_to(0) unless viewport.content.equal?(text) # another tab: its text from the top
      viewport.content = text
      draw DemoView.new(
        demo_button: demo_button, name_input: name_input, tabs: tabs,
        table: table, viewport: viewport,
        clicks: @clicks, picked: @picked, hello: @hello,
        confirm: (confirm if @confirm_open)
      )
    end

    def hello(name)
      @hello = name.empty? ? nil : "Hello, #{name}!"
      show
    end

    def ask_reset
      @confirm_open = true
      focus.push_scope([:confirm], origin: :modal)
      show
    end

    def do_reset(_value)
      @clicks = 0
      close_confirm
    end

    def keep
      close_confirm
    end

    private

    def close_confirm
      @confirm_open = false
      focus.pop_scope
      show
    end

    def bump(_ = nil)
      @clicks = (@clicks || 0) + 1
      show
    end

    def pick(row)
      @picked = row.join(" @ ")
      show
    end

    # enter on the tab bar: show already follows the selected tab
    def switch_tab(_index) = show
  end

  class Application < Charming::Application
    routes do
      root "demo#show"
    end
  end
end

Ratacharm.run(WidgetsDemo::Application.new)
