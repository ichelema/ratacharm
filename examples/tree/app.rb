# frozen_string_literal: true

# Collapsible tree demo: arrows expand/collapse (left jumps to the parent),
# enter on a leaf picks it, a click selects and toggles branches. q quits.
# Run with: bundle exec ruby examples/tree/app.rb
require "ratacharm"

module TreeDemo
  NODES = [
    {label: "app", children: [
      {label: "controllers", children: [
        {label: "home_controller.rb"}, {label: "entries_controller.rb"}
      ]},
      {label: "views", children: [{label: "show_view.rb"}]}
    ]},
    {label: "config", children: [{label: "routes.rb"}]},
    {label: "README.md"}
  ].freeze

  class ShowView < Ratacharm::View
    def panes(area)
      {tree: RatatuiRuby::Layout::Rect.new(x: 2, y: 2, width: area.width - 4, height: area.height - 4)}
    end

    def draw(frame, area)
      status = "arrows expand/collapse · enter on a leaf picks · click toggles · q quits   |   picked: #{picked || "-"}"
      frame.render_widget(
        RatatuiRuby::Widgets::Paragraph.new(text: status),
        RatatuiRuby::Layout::Rect.new(x: 2, y: 0, width: area.width - 4, height: 1)
      )
      tree.draw(frame, panes(area)[:tree])
    end
  end

  class DemoController < Charming::Controller
    include Ratacharm::ControllerHelpers

    focus_ring :tree
    key "q", :quit
    on_select :tree, :pick

    slot(:tree) { Ratacharm::Components::Tree.new(nodes: NODES) }

    def show
      draw ShowView.new(tree: tree, picked: @picked)
    end

    def pick(node)
      @picked = node[:label]
      show
    end
  end

  class Application < Charming::Application
    routes do
      root "demo#show"
    end
  end
end

Ratacharm.run(TreeDemo::Application.new)
