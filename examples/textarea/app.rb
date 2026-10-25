# frozen_string_literal: true

# Multiline editor demo: type freely (enter = newline), click places the
# cursor, paste keeps newlines. Esc quits (letters go to the editor).
# Run with: bundle exec ruby examples/textarea/app.rb
require "ratacharm"

module TextAreaDemo
  class ShowView < Ratacharm::View
    def panes(area)
      {editor: RatatuiRuby::Layout::Rect.new(x: 2, y: 2, width: area.width - 4, height: area.height - 4)}
    end

    def draw(frame, area)
      status = "#{lines} lines, #{chars} chars\nesc quits · type freely · enter = newline · click places cursor"
      frame.render_widget(
        RatatuiRuby::Widgets::Paragraph.new(text: status),
        RatatuiRuby::Layout::Rect.new(x: 2, y: 0, width: area.width - 4, height: 2)
      )
      editor.draw(frame, panes(area)[:editor])
    end
  end

  class DemoController < Charming::Controller
    include Ratacharm::ControllerHelpers

    focus_ring :editor
    key "escape", :quit

    slot(:editor) { Ratacharm::Components::TextArea.new(placeholder: "start typing…") }

    def show
      draw ShowView.new(
        editor: editor,
        lines: editor.value.count("\n") + 1, # String#lines misses a trailing empty line
        chars: editor.value.length
      )
    end
  end

  class Application < Charming::Application
    routes do
      root "demo#show"
    end
  end
end

Ratacharm.run(TextAreaDemo::Application.new)
