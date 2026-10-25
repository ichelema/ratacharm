# frozen_string_literal: true

module Ratacharm
  module Components
    # Small inline pill — versions, counts, statuses in headers and status
    # bars: " label " painted with a theme token (:selected by default, like
    # Charming's Badge; reversed without a theme). Only the pill's own cells
    # are styled, so the pane may be wider; `width` is the pill's display
    # width for sizing the pane. A callable label shows a live value. Display
    # only: no keys, no mouse.
    #
    #   badge = Badge.new(label: -> { "#{errors.size} errors" }, token: :warn, theme: theme)
    #   badge.draw(frame, Rect.new(x: area.x, y: area.y, width: badge.width, height: 1))
    #
    # Built in a view, pass it the view's `theme:`; passed as a view assign it
    # gets the app theme from ControllerHelpers#draw.
    class Badge < Component
      FALLBACK = {modifiers: [:reversed]}.freeze

      def initialize(label:, token: :selected, **assigns)
        super(**assigns)
        @label = label
        @token = token
      end

      # The label as drawn: read as UTF-8 (Ansi.utf8), tabs expanded, since
      # ratatui drops "\t".
      def label
        Ansi.expand_tabs(Ansi.utf8((@label.respond_to?(:call) ? @label.call : @label).to_s), 0).first
      end

      # Display columns of the pill: the label plus one space on each side.
      def width
        RatatuiRuby::Text.width(label) + 2
      end

      def focusable? = false

      def draw(frame, area)
        pill = RatatuiRuby::Text::Span.new(content: " #{label} ", style: theme_style(@token, FALLBACK))
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: RatatuiRuby::Text::Line.new(spans: [pill])), area)
      end
    end
  end
end
