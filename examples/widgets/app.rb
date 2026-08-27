# frozen_string_literal: true

# Demo of the interactive components: Button, Table, Viewport.
# Tab cycles focus; enter/click activate; wheel scrolls the viewport; q quits.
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
    "Help" => "tab → focus\nenter/click → activate\nleft/right → switch tab\nwheel → scroll\nq → quit"
  }.freeze

  class DemoView < Ratacharm::View
    HEADER = 2

    def panes(area)
      half = area.width / 2
      body = area.height - HEADER - 2
      {
        demo_button: RatatuiRuby::Layout::Rect.new(x: 2, y: HEADER, width: 24, height: 1),
        name_input: RatatuiRuby::Layout::Rect.new(x: 28, y: HEADER, width: 30, height: 1),
        tabs: RatatuiRuby::Layout::Rect.new(x: half, y: HEADER, width: area.width - half - 2, height: 1),
        table: RatatuiRuby::Layout::Rect.new(x: 2, y: HEADER + 2, width: half - 4, height: body),
        viewport: RatatuiRuby::Layout::Rect.new(x: half, y: HEADER + 2, width: area.width - half - 2, height: body)
      }
    end

    def draw(frame, area)
      rects = panes(area)
      status = "tab focus · enter/click activate · wheel scrolls · q quits   |   " \
        "clicks: #{clicks} · picked: #{picked || "-"} · #{hello || "…"}"
      frame.render_widget(
        RatatuiRuby::Widgets::Paragraph.new(text: status),
        RatatuiRuby::Layout::Rect.new(x: 2, y: 0, width: area.width - 4, height: 1)
      )
      demo_button.draw(frame, rects[:demo_button])
      name_input.draw(frame, rects[:name_input])
      tabs.draw(frame, rects[:tabs])
      table.draw(frame, rects[:table])
      viewport.draw(frame, rects[:viewport])
      confirm.draw(frame, area) if confirm # last: draws over everything
    end
  end

  class DemoController < Charming::Controller
    include Ratacharm::ControllerHelpers

    focus_ring :demo_button, :name_input, :tabs, :table, :viewport

    key "q", :quit
    key "d", :ask_reset
    on_select :demo_button, :bump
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
      viewport.content = LOREM.fetch(tabs.selected_title)
      name_input.focused = focus.current == :name_input
      draw DemoView.new(
        demo_button: demo_button, name_input: name_input, tabs: tabs,
        table: table, viewport: viewport,
        clicks: @clicks, picked: @picked, hello: @hello,
        confirm: @confirm_open && confirm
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
  end

  class Application < Charming::Application
    routes do
      root "demo#show"
    end
  end
end

Ratacharm.run(WidgetsDemo::Application.new)
