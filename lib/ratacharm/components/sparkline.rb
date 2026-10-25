# frozen_string_literal: true

module Ratacharm
  module Components
    # Trend line on ratatui's Sparkline, with Charming's `values:` naming: one
    # bar per value, scaled from 0 to `max:` (default: the largest value).
    # push(value) appends a sample and, with `capacity:`, drops the oldest — a
    # rolling window for live metrics. With more values than columns the newest
    # ones show. Bars grow from the bottom, eight levels per row: a one-row pane
    # works, taller ones add detail. Display only: no keys, no mouse, no Result.
    #
    #   slot(:cpu) { Ratacharm::Components::Sparkline.new(max: 100, capacity: 120) }
    #   timer :sample, every: 1, action: :sample
    #
    #   def sample = cpu.push(Metrics.cpu_percent) && show
    #
    # Values are what ratatui draws: non-negative integers (floats truncate,
    # negatives draw as empty bars), or nil, NaN or infinity for a gap.
    # `direction: :right_to_left` starts the series at the right edge, so the
    # newest value is leftmost.
    # Bars paint with :info (cyan without a theme), or the focus style while
    # the pane has focus.
    class Sparkline < Component
      U64 = 0..(2**64 - 1)

      def initialize(values: [], max: nil, capacity: nil, direction: :left_to_right, **assigns)
        super(**assigns)
        @max = max unless max.to_f.nan? # a NaN scale (0.0 / 0) falls back to the largest value
        @capacity = capacity
        @direction = direction
        self.values = values
      end

      attr_reader :values

      # nil means no values; beyond capacity only the newest are kept.
      def values=(values)
        values = Array(values)
        @values = @capacity ? values.last(@capacity) : values
      end

      # Appends *value* (dropping the oldest beyond capacity). Returns self.
      def push(value)
        self.values = values + [value]
        self
      end

      def focusable? = false

      def draw(frame, area)
        frame.render_widget(
          RatatuiRuby::Widgets::Sparkline.new(
            # ratatui draws the first area.width values: keep the newest ones;
            # it also rejects values outside u64, so they clamp to it (negatives
            # become empty bars), and raises on NaN/infinity, so they become gaps.
            data: values.last(area.width).map { |value| value.clamp(U64) if value&.finite? },
            max: @max&.clamp(U64), direction: @direction,
            style: focused ? focus_style : theme_style(:info, {fg: :cyan})
          ),
          area
        )
      end
    end
  end
end
