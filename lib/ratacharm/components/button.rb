# frozen_string_literal: true

module Ratacharm
  module Components
    # Clickable button: a pane-local left click, or enter/space while focused,
    # fires Result.selected(nil), routed via the controller's `on_select`.
    # Other buttons, drags and releases do nothing. The label is any object
    # (drawn via to_s; ratatui Text::Line/Span keep their styling) or a
    # callable returning one, so memoized slots show live values.
    class Button < Component
      def initialize(label:, **assigns)
        super(**assigns)
        @label = label
      end

      def text
        label = @label.respond_to?(:call) ? @label.call : @label
        case label
        when RatatuiRuby::Text::Line, RatatuiRuby::Text::Span, Array then label
        else Ansi.utf8(label.to_s)
        end
      end

      def handle_key(event)
        Result.selected(nil) if %i[enter space].include?(Charming.key_of(event))
      end

      def handle_mouse(event)
        Result.selected(nil) if event.click? && event.button_name == :left
      end

      def draw(frame, area)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: text, **focus_kwargs), area)
      end
    end
  end
end
