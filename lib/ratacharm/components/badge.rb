# frozen_string_literal: true

module Ratacharm
  module Components
    # Small inline pill — versions, counts, statuses in headers and status
    # bars: " label " painted with a theme token (:selected by default, like
    # Charming's Badge; reversed without a theme). Only the pill's own cells
    # are styled, so the pane may be wider; `width` is the pill's display
    # width for sizing the pane. ANSI styling in the label becomes cell styles
    # over the pill's own, so Charming-styled labels keep their colors. A
    # callable label shows a live value. Display only: no keys, no mouse.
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

      # The label as drawn, without its ANSI colors: the visible text, tabs expanded.
      def label = Ansi.content(row)

      # Display columns of the pill: the label plus one space on each side.
      def width = Ansi.width(label) + 2

      def focusable? = false

      def draw(frame, area)
        line = RatatuiRuby::Text::Line.new(style: theme_style(@token, FALLBACK), spans: [" ", *row.spans, " "])
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: line), area)
      end

      private

      # The label as a Line of ratatui spans: its ANSI colors as span styles, its
      # callable read on every call.
      def row = Ansi.row(@label.respond_to?(:call) ? @label.call : @label)
    end
  end
end
