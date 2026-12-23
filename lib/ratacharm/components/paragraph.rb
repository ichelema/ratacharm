# frozen_string_literal: true

module Ratacharm
  module Components
    # Read-only text on ratatui's Paragraph, styled with a theme token (:text by
    # default; :muted, :info and :warn keep their conventional colors without a
    # theme). `text:` is a String (ANSI styling becomes ratatui spans, so
    # Charming-styled strings keep their colors), a callable returning one (a
    # live value in a memoized slot), or ratatui Text::Line/Text::Span objects
    # and arrays of them (one line per element); any other value (a count,
    # nil) shows as its to_s. Refresh it with `text=`.
    #
    # `wrap: true` breaks long lines at word boundaries and, like every
    # RatatuiRuby wrap, drops their leading whitespace; `wrap: false` clips.
    # No keys, no mouse.
    #
    #   slot(:status) { Ratacharm::Components::Paragraph.new(text: -> { "#{jobs.count} jobs" }, token: :muted) }
    class Paragraph < Component
      FALLBACKS = {muted: {fg: :dark_gray}, info: {fg: :cyan}, warn: {fg: :yellow}}.freeze

      def initialize(text:, wrap: true, alignment: :left, token: :text, **assigns)
        super(**assigns)
        @text = text
        @wrap = wrap
        @alignment = alignment
        @token = token
      end

      attr_writer :text

      def text
        @text.respond_to?(:call) ? @text.call : @text
      end

      def focusable? = false

      def draw(frame, area)
        frame.render_widget(
          RatatuiRuby::Widgets::Paragraph.new(
            text: ratatui_text, wrap: @wrap, alignment: @alignment, style: theme_style(@token, FALLBACKS[@token])
          ),
          area
        )
      end

      private

      # Anything else reads as a string: ratatui raises on a live count or a Symbol.
      def ratatui_text
        case (content = text)
        when Array, RatatuiRuby::Text::Line, RatatuiRuby::Text::Span then content
        else Ansi.text(content.to_s)
        end
      end
    end
  end
end
