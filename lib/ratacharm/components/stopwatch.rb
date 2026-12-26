# frozen_string_literal: true

require "forwardable"

module Ratacharm
  module Components
    # Charming's Stopwatch drawn by ratatui, with Charming's own text: the
    # elapsed time as Charming::Components::TimeDisplay formats it, then the
    # label ("01:05 lap", "1:01:05" past an hour). ANSI styling in the label
    # becomes cell styles. Elapsed time accumulates only while running. Display
    # only, one row tall: no keys, no mouse, no Result.
    #
    # It starts no timer: `tick(seconds = 1)` adds time while running; start,
    # stop, toggle and reset (stops and zeroes) all return self.
    #
    #   slot(:stopwatch) { Ratacharm::Components::Stopwatch.new(label: "elapsed").start }
    #   timer :clock, every: 1, action: :clock
    #   key "space", :pause
    #
    #   def clock = stopwatch.tick && show
    #   def pause = stopwatch.toggle && show
    class Stopwatch < Component
      extend Forwardable

      def_delegators :@stopwatch, :elapsed, :label, :running?

      def initialize(label: nil, **assigns)
        super(**assigns)
        @stopwatch = Charming::Components::Stopwatch.new(label: label)
      end

      def start = tap { @stopwatch.start }

      def stop = tap { @stopwatch.stop }

      def toggle = running? ? stop : start

      def reset = tap { @stopwatch.reset }

      def tick(seconds = 1) = tap { @stopwatch.tick(seconds) }

      def focusable? = false

      def draw(frame, area)
        text = Ansi.text(@stopwatch.render) # Charming's own string: the time, then the label
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: text, style: theme_style(:text)), area)
      end
    end
  end
end
