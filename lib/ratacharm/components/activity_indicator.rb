# frozen_string_literal: true

require "forwardable"

module Ratacharm
  module Components
    # Charming's ActivityIndicator drawn by ratatui: a row of hashed glyphs
    # colored along a two-color gradient, then an optional label with a
    # cycling ellipsis ("8F0d@3 Working.."). Charming computes every glyph
    # and color from the same keywords (label, index, seed, chars, gradient,
    # label_style, max_width, fallback_label); its ANSI render becomes ratatui
    # spans. Display only, one row tall: no keys, no mouse, no Result.
    #
    # Unlike Charming's fixed 10 columns, the bar spans the pane; `width:`
    # narrows it, never past the pane. With a label the pane also caps the
    # whole line (on top of `max_width:`): the bar shrinks so the label and
    # ellipsis fit, and `fallback_label:` replaces a label too long to fit
    # beside a 4-column bar. The label paints with `label_style:`, else the
    # theme's :muted token, else Charming's gray.
    #
    # It starts no timer: `tick(count = 1)` advances the animation and
    # returns self, so a controller timer drives it.
    #
    #   slot(:loading) { Ratacharm::Components::ActivityIndicator.new(label: "Fetching feeds", fallback_label: "Fetching") }
    #   timer :spin, every: 0.1, action: :spin
    #
    #   def spin = loading.tick && show
    class ActivityIndicator < Component
      extend Forwardable

      def_delegators :@indicator, :label, :index, :seed, :chars, :gradient, :label_style, :max_width, :fallback_label

      # Charming's keywords; theme: is the only Ratacharm one (Charming
      # raises on unknown keywords and validates the rest).
      def initialize(width: nil, theme: nil, **options)
        super(theme: theme)
        @width = width&.to_i
        @indicator = Charming::Components::ActivityIndicator.new(**options)
      end

      attr_reader :width

      def tick(count = 1) = tap { @indicator.tick(count) }

      def focusable? = false

      def draw(frame, area)
        text = Ansi.text(fitted(area.width).render)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: text, style: theme_style(:text)), area)
      end

      private

      # Charming's widths are fixed at construction, so each draw renders a
      # copy of the current state sized for the pane. Charming's gray label
      # is unreadable on light themes, hence :muted (theme_style guards
      # themes without it).
      def fitted(pane_width)
        Charming::Components::ActivityIndicator.new(
          width: [width, pane_width].compact.min, max_width: [max_width, pane_width].compact.min,
          label: Ansi.utf8(label), index: index, seed: seed, chars: chars, gradient: gradient, fallback_label: Ansi.utf8(fallback_label),
          label_style: label_style || (theme.style(:muted) if theme_style(:muted))
        )
      end
    end
  end
end
