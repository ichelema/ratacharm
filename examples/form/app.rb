# frozen_string_literal: true

# Multi-field form demo: tab moves between fields, ctrl+s submits (with
# validation — name is required), esc cancels and quits. The color field is a
# dropdown; notes is a multiline TextArea.
# Run with: bundle exec ruby examples/form/app.rb
require "ratacharm"

module FormDemo
  class ShowView < Ratacharm::View
    def panes(area)
      {profile_form: RatatuiRuby::Layout::Rect.new(x: 2, y: 2, width: 46, height: profile_form.height)}
    end

    def draw(frame, area)
      status = "tab next field · ctrl+s submit · esc quits   |   #{saved || "not saved yet"}"
      frame.render_widget(
        RatatuiRuby::Widgets::Paragraph.new(text: status),
        RatatuiRuby::Layout::Rect.new(x: 2, y: 0, width: area.width - 4, height: 1)
      )
      profile_form.draw(frame, panes(area)[:profile_form])
    end
  end

  class DemoController < Charming::Controller
    include Ratacharm::ControllerHelpers

    focus_ring :profile_form
    on_submit :profile_form, :save
    on_cancel :profile_form, :quit

    slot(:profile_form) do
      Ratacharm::Components::Form.new(fields: [
        {name: :name, label: "Name", required: true,
         input: Ratacharm::Components::TextInput.new(placeholder: "your name")},
        {name: :color, label: "Favorite color",
         input: Ratacharm::Components::Select.new(options: %w[red green blue])},
        {name: :notes, label: "Notes", rows: 3,
         input: Ratacharm::Components::TextArea.new(placeholder: "free text…")}
      ])
    end

    def show
      draw ShowView.new(profile_form: profile_form, saved: @saved)
    end

    def save(values)
      @saved = "saved: #{values.inspect}"
      show
    end
  end

  class Application < Charming::Application
    routes do
      root "demo#show"
    end
  end
end

Ratacharm.run(FormDemo::Application.new)
