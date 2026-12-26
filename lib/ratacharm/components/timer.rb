# frozen_string_literal: true

require "forwardable"

module Ratacharm
  module Components
    # Charming's Timer (a countdown) drawn by ratatui, with Charming's own
    # text: the remaining time as Charming::Components::TimeDisplay formats it,
    # then the label ("02:30 tea", "1:00:00" from an hour up). ANSI styling in
    # the label becomes cell styles. Once expired it paints with the theme's
    # :warn token (yellow without a theme). Display only, one row tall: no
    # keys, no mouse, no Result.
    #
    # It starts no timer: `tick(seconds = 1)` counts down, clamped at zero;
    # tick and reset (back to the full duration) return self. Act on
    # `expired?` in the timer action.
    #
    #   slot(:countdown) { Ratacharm::Components::Timer.new(duration: 150, label: "tea") }
    #   timer :clock, every: 1, action: :clock
    #
    #   def clock
    #     countdown.tick
    #     stop_timer(:clock) if countdown.expired?
    #     show
    #   end
    class Timer < Component
      extend Forwardable

      def_delegators :@timer, :duration, :remaining, :label, :expired?

      def initialize(duration:, label: nil, **assigns)
        super(**assigns)
        @timer = Charming::Components::Timer.new(duration: duration, label: label)
      end

      def tick(seconds = 1) = tap { @timer.tick(seconds) }

      def reset = tap { @timer.reset }

      def focusable? = false

      def draw(frame, area)
        text = Ansi.text(@timer.render) # Charming's own string: the time, then the label
        style = expired? ? theme_style(:warn, {fg: :yellow}) : theme_style(:text)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: text, style: style), area)
      end
    end
  end
end
