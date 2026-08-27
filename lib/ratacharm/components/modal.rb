# frozen_string_literal: true

module Ratacharm
  module Components
    # Centered confirm dialog. While open it swallows every key (modal):
    # y/enter → Result.submitted(true), n/escape → Result.cancelled, anything
    # else → Result.handled. Pair it with Charming's modal focus scope so keys
    # reach it at all:
    #
    #   focus.push_scope([:confirm], origin: :modal)   # open
    #   focus.pop_scope                                # close (in on_submit/on_cancel)
    #
    # Draw it LAST in the view (over everything) with the full screen area —
    # it centers itself and clears its backdrop.
    class Modal < Component
      def initialize(message:, title: "Confirm", help: "y confirms · n/esc cancels",
        width: 44, height: 7, **assigns)
        super(**assigns)
        @message = message
        @title = title
        @help = help
        @width = width
        @height = height
      end

      def handle_key(event)
        case Charming.key_of(event)
        when :y, :enter then Result.submitted(true)
        when :n, :escape then Result.cancelled
        else Result.handled # modal: swallow everything else while open
        end
      end

      def draw(frame, area)
        rect = centered_rect(area)
        frame.render_widget(RatatuiRuby::Widgets::Clear.new, rect)
        frame.render_widget(
          RatatuiRuby::Widgets::Paragraph.new(
            text: "\n#{message}\n\n#{@help}",
            alignment: :center,
            block: RatatuiRuby::Widgets::Block.new(
              title: @title, borders: :all, border_type: :rounded
            )
          ),
          rect
        )
      end

      def message
        @message.respond_to?(:call) ? @message.call : @message
      end

      private

      def centered_rect(area)
        width = [@width, area.width].min
        height = [@height, area.height].min
        RatatuiRuby::Layout::Rect.new(
          x: area.x + (area.width - width) / 2,
          y: area.y + (area.height - height) / 2,
          width: width, height: height
        )
      end
    end
  end
end
