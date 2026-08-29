# frozen_string_literal: true

module Ratacharm
  module Components
    # Scrollable text pane: a Paragraph with a vertical scroll offset driven by
    # keys (up/down, page up/down, home/end) and the mouse wheel.
    class Viewport < Component
      PAGE = 10
      WHEEL = 3

      def initialize(content:, **assigns)
        super(**assigns)
        @content = content
        @offset = 0
      end

      attr_reader :content, :offset

      def content=(content)
        @content = content
        scroll_to(@offset)
      end

      def handle_key(event)
        case Charming.key_of(event)
        when :up, :k then scroll_by(-1)
        when :down, :j then scroll_by(+1)
        when :page_up then scroll_by(-PAGE)
        when :page_down then scroll_by(+PAGE)
        when :home then scroll_to(0)
        when :end then scroll_to(max_offset)
        end
      end

      def handle_mouse(event)
        return nil unless event.respond_to?(:scroll?) && event.scroll?

        scroll_by(event.button_name == :scroll_up ? -WHEEL : +WHEEL)
      end

      def draw(frame, area)
        frame.render_widget(
          RatatuiRuby::Widgets::Paragraph.new(text: content, scroll: [@offset, 0]),
          area
        )
        draw_scrollbar(frame, area) if content.lines.length > area.height
      end

      # Public: controllers reset the scroll (e.g. when the shown document
      # changes) with scroll_to(0).
      def scroll_to(offset)
        @offset = offset.clamp(0, max_offset)
        Result.handled
      end

      private

      # Visual scrollbar hugging the pane's right edge (widget-only: the
      # position/length live in the widget itself, no native state needed).
      def draw_scrollbar(frame, area)
        frame.render_widget(
          # ponytail: the scrollbar thumb is the only focus indicator here —
          # short content shows none; add a Block border if that ever matters.
          RatatuiRuby::Widgets::Scrollbar.new(
            content_length: content.lines.length, position: @offset,
            **focus_kwargs(:thumb_style)
          ),
          RatatuiRuby::Layout::Rect.new(
            x: area.x + area.width - 1, y: area.y, width: 1, height: area.height
          )
        )
      end

      def scroll_by(delta)
        scroll_to(@offset + delta)
      end

      # ponytail: clamps to the last content line, not content-minus-viewport —
      # the viewport height is only known at draw time. Track it there if the
      # overscroll at the bottom ever matters.
      def max_offset
        [content.lines.length - 1, 0].max
      end
    end
  end
end
