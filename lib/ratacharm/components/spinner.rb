# frozen_string_literal: true

require "forwardable"

module Ratacharm
  module Components
    # Charming's Spinner drawn by ratatui: the current frame, in the theme's
    # :info token (cyan without a theme), then the label after a space
    # ("⠋ loading"); the label's ANSI styling becomes cell styles. `style:`
    # picks one of Charming's presets (Charming::Components::Spinner::STYLES:
    # :line, :dots, :moon, …), `frames:` overrides it with any array of
    # strings, `index:` is the starting frame. Display only, one row tall: no
    # keys, no mouse, no Result.
    #
    # It starts no timer: `tick` advances one frame (wrapping) and returns
    # self, so a controller timer animates it.
    #
    #   slot(:spinner) { Ratacharm::Components::Spinner.new(style: :dots, label: "loading") }
    #   timer :spin, every: 0.1, action: :spin
    #
    #   def spin = spinner.tick && show
    class Spinner < Component
      extend Forwardable

      def_delegators :@spinner, :frames, :index

      def initialize(style: :line, frames: nil, index: 0, label: nil, **assigns)
        super(**assigns)
        # Charming validates the style and the frames; the label stays here,
        # so its render is the bare frame.
        @spinner = Charming::Components::Spinner.new(style: style, frames: frames, index: index)
        @label = label
      end

      attr_reader :label

      def tick = tap { @spinner.tick }

      # The current frame string.
      def frame = @spinner.render

      def focusable? = false

      def draw(frame, area)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: line, style: theme_style(:text)), area)
      end

      private

      def line
        # ratatui drops a non-UTF-8 span: frame and label read as UTF-8 (Ansi.utf8, Ansi.row).
        spans = [RatatuiRuby::Text::Span.new(content: Ansi.utf8(frame), style: theme_style(:info, {fg: :cyan}))]
        if label
          spans << RatatuiRuby::Text::Span.new(content: " ")
          spans.concat(Ansi.row(label).spans)
        end
        RatatuiRuby::Text::Line.new(spans: spans)
      end
    end
  end
end
