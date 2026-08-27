# frozen_string_literal: true

module Ratacharm
  module Components
    # Clickable button: pane-local click or enter (while focused) fires
    # Result.selected(nil), routed via the controller's `on_select`. The label
    # can be a callable so memoized slots show live values.
    class Button < Component
      def initialize(label:, **assigns)
        super(**assigns)
        @label = label
      end

      def text
        @label.respond_to?(:call) ? @label.call : @label
      end

      def handle_key(event)
        return Result.selected(nil) if Charming.key_of(event) == :enter

        nil
      end

      def handle_mouse(event)
        return Result.selected(nil) if event.respond_to?(:click?) && event.click?

        nil
      end

      def draw(frame, area)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: text, **focus_kwargs), area)
      end
    end
  end
end
