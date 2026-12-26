# frozen_string_literal: true

require_relative "line_gauge"

module Ratacharm
  module Components
    # Charming's Progressbar API on a LineGauge, for apps ported from Charming:
    # the same keywords and methods, drawn by ratatui across the pane width.
    # Display only, like Gauge (whose value/total/advance/progress(event) it keeps).
    #
    #   slot(:bar) { Ratacharm::Components::Progressbar.new(total: 40, gradient: ["#ff5f6d", "#ffc371"]) }
    #
    #   bar.tick        # +1, clamped to 0..total; returns self
    #   bar.update(30)  # sets the value; complete! jumps to total
    #   bar.percent     # => 75
    #
    # Charming's options, as honored here:
    # - total: the unit count (integer, at least 0). The bar spans the pane,
    #   not total columns.
    # - complete: / incomplete: the LineGauge filled / unfilled symbols ("=", " "),
    #   one single-width character each: every cell gets one (Charming repeats
    #   any string).
    # - label: drawn left of the line (Charming appends it after the bar);
    #   without one the line shows #percent (" 75%"), where Charming shows nothing.
    #   A String label keeps its ANSI styling when it has one visible style, like
    #   Gauge's.
    # - gradient: ["#rrggbb", "#rrggbb"] colors each filled cell along the full
    #   line width, first to last color like Charming's sweep: cells keep their
    #   color as the bar fills. The colors follow Charming's color level.
    # - bar_format: stored only; Charming reserves it for future variants too.
    # Charming's #render has no counterpart: views call draw(frame, area).
    class Progressbar < LineGauge
      def initialize(total:, complete: "=", incomplete: " ", bar_format: :classic, label: nil, gradient: nil, **assigns)
        super(total: [total.to_i, 0].max, label: label, filled_symbol: complete.to_s, unfilled_symbol: incomplete.to_s, **assigns)
        @bar_format = bar_format.to_sym
        @gradient = gradient
      end

      attr_accessor :bar_format

      alias_method :current, :value
      alias_method :current=, :value=
      alias_method :complete, :filled_symbol
      alias_method :complete=, :filled_symbol=
      alias_method :incomplete, :unfilled_symbol
      alias_method :incomplete=, :unfilled_symbol=

      # Advances by *count*, clamped to 0..total. Returns self.
      def tick(count = 1)
        update(current + count)
      end

      # Sets the current value (as an integer, clamped to 0..total). Returns self.
      def update(value)
        self.value = value.to_i
        self
      end

      def complete!
        update(total)
      end

      def draw(frame, area)
        super
        paint_gradient(frame, area) if @gradient
      end

      private

      # LineGauge has one filled style, so repaint the cells it filled: on the
      # visible part of the pane (draw gets no other), after the label and one
      # space, floor(line width * ratio) cells — ratatui's math.
      def paint_gradient(frame, area)
        return if area.empty?

        start = label_width + 1
        width = area.width - start
        return unless width.positive?

        colors = Charming::UI::Gradient.steps(@gradient.first, @gradient.last, width).first((width * ratio).floor)
        frame.render_widget(
          RatatuiRuby::Widgets::Paragraph.new(
            text: RatatuiRuby::Text::Line.new(
              spans: colors.map { |color| RatatuiRuby::Text::Span.new(content: complete, style: Ansi.style(Charming::UI::Style.new(foreground: color))) }
            )
          ),
          RatatuiRuby::Layout::Rect.new(x: area.x + start, y: area.y, width: colors.length, height: 1)
        )
      end

      # The columns ratatui gives the label (a Text::Span draws its content):
      # it skips control characters.
      def label_width
        text = line_label
        text = text.content if text.is_a?(RatatuiRuby::Text::Span)
        RatatuiRuby::Text.width(text.to_s.gsub(/[[:cntrl:]]/, ""))
      end
    end
  end
end
