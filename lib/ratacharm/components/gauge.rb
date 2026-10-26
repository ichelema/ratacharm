# frozen_string_literal: true

module Ratacharm
  module Components
    # Progress bar on ratatui's Gauge: fills value / total of the pane and
    # centers a label — the percentage ("42%", #percent) unless `label:` is
    # given; a callable label is called on every draw. Display only: no keys,
    # no mouse, no Result (handle_key/handle_mouse return nil).
    #
    # The default total is 1.0, so a bare value reads as a ratio (0.42 → 42%).
    # value= clamps to 0..total, total= reclamps the value, advance(by) moves
    # it. progress(event) applies a Charming::Events::TaskProgressEvent from a
    # background task: current/total (a report without `of:` keeps the previous
    # total) and, when present, the message as the label.
    #
    #   slot(:gauge) { Ratacharm::Components::Gauge.new }
    #   on_task_progress :copy, action: :copying
    #
    #   def screen_entered
    #     run_task(:copy, with: {files: files}) do |ctx|
    #       ctx[:files].each_with_index do |file, index|
    #         FileUtils.cp(file, "backup/")
    #         ctx.report(index + 1, of: ctx[:files].size)
    #       end
    #     end
    #   end
    #
    #   def copying = gauge.progress(event) && show
    #
    # The filled part paints with the theme's :info token (cyan without a
    # theme), or with the focus style while the pane has focus.
    class Gauge < Component
      def initialize(value: 0, total: 1.0, label: nil, use_unicode: true, **assigns)
        super(**assigns)
        @total = total
        @label = label
        @use_unicode = use_unicode
        self.value = value
      end

      attr_reader :value, :total
      attr_accessor :label

      # Comparable#clamp raises on NaN (0.fdiv(0) for an empty job): a NaN
      # value clamps to 0, and so does any value under a NaN total.
      def value=(value)
        top = total.positive? ? total : 0
        @value = value.to_f.nan? ? 0 : value.clamp(0, top)
      end

      def total=(total)
        @total = total
        self.value = value
      end

      # Moves the value by *by*, clamped to 0..total. Returns self.
      def advance(by = 1)
        self.value = value + by
        self
      end

      # Applies a TaskProgressEvent (current, total, message). Returns self.
      def progress(event)
        self.total = event.total if event.total
        self.value = event.current
        self.label = event.message if event.message
        self
      end

      # value / total, 0.0 unless total is positive and finite. Never leaves
      # 0.0..1.0 (value= clamps; ∞/∞ would be NaN): ratatui panics outside it,
      # an unrescuable fatal that kills the app.
      def ratio
        (total.positive? && total.finite?) ? value.fdiv(total) : 0.0
      end

      # Rounded like Charming's Progressbar#percent, from value * 100 / total:
      # 23 of 40 is 58, where ratio * 100 (ratatui's label) gives 57.49….
      def percent
        (total.positive? && total.finite?) ? (value * 100).fdiv(total).round : 0
      end

      def focusable? = false

      def draw(frame, area)
        frame.render_widget(
          RatatuiRuby::Widgets::Gauge.new(
            ratio: ratio, label: label_text || "#{percent}%", use_unicode: @use_unicode, gauge_style: filled_style
          ),
          area
        )
      end

      private

      # A String label reads as UTF-8 (Ansi.utf8): ratatui raises on byte reads.
      def label_text
        text = label.respond_to?(:call) ? label.call : label
        text.is_a?(String) ? Ansi.utf8(text) : text
      end

      def filled_style
        focused ? focus_style : theme_style(:info, {fg: :cyan})
      end
    end
  end
end
