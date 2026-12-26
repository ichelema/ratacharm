# frozen_string_literal: true

require_relative "gauge"

module Ratacharm
  module Components
    # One-row progress bar on ratatui's LineGauge, with Gauge's API (value/total,
    # advance, progress(event), live label): the label sits on the left
    # (#percent by default, padded like ratatui's " 42%"), then the line —
    # filled_symbol for the done part, unfilled_symbol for the rest, one
    # single-width character each (one per cell). A String label keeps its ANSI
    # styling like Gauge's. Display only, like Gauge. It draws on the top row of
    # its pane, so a one-row pane fits it.
    #
    #   slot(:upload) { Ratacharm::Components::LineGauge.new(filled_symbol: "━", unfilled_symbol: "─") }
    #   on_task_progress :upload, action: :uploading
    #
    #   def uploading = upload.progress(event) && show
    #
    # The filled part paints with :info (cyan without a theme, the focus style
    # while focused), the unfilled part with :muted (dark gray without a theme).
    # Gauge's use_unicode: has no effect here.
    class LineGauge < Gauge
      def initialize(filled_symbol: "█", unfilled_symbol: "░", **options)
        super(**options)
        @filled_symbol = filled_symbol
        @unfilled_symbol = unfilled_symbol
      end

      attr_accessor :filled_symbol, :unfilled_symbol

      def draw(frame, area)
        frame.render_widget(
          RatatuiRuby::Widgets::LineGauge.new(
            ratio: ratio, label: line_label,
            filled_symbol: filled_symbol, unfilled_symbol: unfilled_symbol,
            filled_style: filled_style, unfilled_style: theme_style(:muted, {fg: :dark_gray})
          ),
          area
        )
      end

      private

      # ratatui's own default rounds ties to even (1 of 8 → " 12%"), unlike #percent.
      def line_label = label_text || format("%3d%%", percent)
    end
  end
end
