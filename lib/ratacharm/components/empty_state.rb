# frozen_string_literal: true

module Ratacharm
  module Components
    # Placeholder for a pane with nothing to show, centered horizontally and
    # vertically in its area. Three states, as in Charming: `loading: true`
    # shows loading_message; an error (`error_message:`, else `error:` — an
    # exception reads as its message) shows that text in the theme's :warn
    # style (yellow without a theme) plus the `help` line if any; otherwise
    # `message`. Messages and help are :muted (dark gray without a theme).
    # Display only: no keys, no mouse.
    #
    #   # in the view's draw
    #   if rows.empty?
    #     EmptyState.new(loading: loading, error: error, help: "r retries", theme: theme).draw(frame, area)
    #   else
    #     table.draw(frame, area)
    #   end
    #
    # Built in a view, pass it the view's `theme:`; passed as a view assign it
    # gets the app theme from ControllerHelpers#draw.
    class EmptyState < Component
      FALLBACKS = {muted: {fg: :dark_gray}, warn: {fg: :yellow}}.freeze

      def initialize(message: "Nothing to show.", loading: false, loading_message: "Loading...",
        error: nil, error_message: nil, help: nil, **assigns)
        super(**assigns)
        @message = message
        @loading = loading
        @loading_message = loading_message
        @error = error
        @error_message = error_message
        @help = help
      end

      def focusable? = false

      def draw(frame, area)
        content = lines
        rect = area.centered_vertically(RatatuiRuby::Layout::Constraint.length(content.size))
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: content, alignment: :center), rect)
      end

      private

      # Charming's precedence: loading, then error (+ help), then the message.
      def lines
        return styled(@loading_message, :muted) if @loading

        error = error_text
        return styled(@message, :muted) unless error

        styled(error, :warn) + (blank?(@help) ? [] : styled(@help, :muted))
      end

      # The first non-blank of error_message and error, or nil.
      def error_text
        [@error_message, @error].map(&:to_s).find { |text| !blank?(text) }
      end

      def blank?(text) = Ansi.utf8(text.to_s).strip.empty?

      def styled(text, token)
        style = theme_style(token, FALLBACKS[token])
        Ansi.expand_rows(text.to_s).split("\n").map do |line|
          RatatuiRuby::Text::Line.new(spans: [RatatuiRuby::Text::Span.new(content: line, style: style)])
        end
      end
    end
  end
end
