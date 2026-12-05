# frozen_string_literal: true

module SpecSupport
  # One row: its text, starred while focused; records the clicks it gets.
  class Tag < Ratacharm::Component
    def height = 1

    def clicks = (@clicks ||= [])

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "#{"*" if focused}#{text}"), area)
    end

    def handle_mouse(event)
      clicks << [event.x, event.y]
      nil
    end
  end
end
