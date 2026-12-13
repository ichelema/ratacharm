# frozen_string_literal: true

module Ratacharm
  # Renderer for Charming's Runtime: instead of diffing strings onto a terminal,
  # hands the response body to RatatuiRuby's draw. Bodies can be:
  # - a callable (lambda/Ratacharm::View) receiving the frame
  # - any object responding to #draw(frame, area)
  # - a string (Charming's welcome/error screens, string views) → its ANSI styling
  #   converted to ratatui spans, so it shows colors instead of escape codes
  # Views draw on a ClippedFrame, never on the raw RatatuiRuby frame.
  class Renderer
    def render(body)
      if body.respond_to?(:call)
        RatatuiRuby.draw { |frame| body.call(ClippedFrame.new(frame)) }
      elsif body.respond_to?(:draw)
        RatatuiRuby.draw { |frame| body.draw(ClippedFrame.new(frame), frame.area) }
      else
        RatatuiRuby.draw(RatatuiRuby::Widgets::Paragraph.new(text: Ansi.text(body.to_s)))
      end
    end

    # Repaints are unconditional in ratatui's buffers; nothing to invalidate.
    def invalidate = nil
  end

  # RatatuiRuby's Frame with every widget area clipped to the buffer. ratatui's
  # Clear panics on cells outside the buffer — an unrescuable Ruby `fatal` that
  # kills the app — e.g. a dropdown opening below the last row of a short
  # terminal. Rects may even start off-screen or at negative coordinates here;
  # only the visible part reaches ratatui. Same interface as RatatuiRuby::Frame.
  class ClippedFrame
    # The style View#paint_background laid under the whole frame, or nil: a
    # dropdown that clears cells above its field paints it back (Component.cleared_background).
    attr_accessor :background

    # ratatui asserts 0 <= ratio <= 1 for these and panics the same way, so a
    # stray ratio (rounding, a task overshooting its total, 0/0) is clamped.
    GAUGES = [RatatuiRuby::Widgets::Gauge, RatatuiRuby::Widgets::LineGauge].freeze
    # ratatui draws these children itself, so a gauge among them never reaches
    # render_widget: they are clamped on the way in.
    CONTAINERS = {
      RatatuiRuby::Widgets::Block => :children,
      RatatuiRuby::Layout::Layout => :children,
      RatatuiRuby::Widgets::Overlay => :layers,
      RatatuiRuby::Widgets::Center => :child
    }.freeze

    def initialize(frame)
      @frame = frame
    end

    def area
      @frame.area
    end

    # A Ratacharm component or view draws itself: ratatui skips unknown objects silently.
    def render_widget(widget, rect)
      return widget.draw(self, rect) if widget.respond_to?(:draw)

      visible = clip(rect)
      @frame.render_widget(safe(widget), visible) if visible
    end

    def render_stateful_widget(widget, rect, state)
      visible = clip(rect)
      @frame.render_stateful_widget(widget, visible, state) if visible
    end

    def set_cursor_position(x, y)
      @frame.set_cursor_position(x, y) if area.contains?(x, y)
    end

    private

    # Rect#intersection keeps a negative size (`area.width - 4` on a narrow
    # terminal) as is, and ratatui raises RangeError on it.
    def clip(rect)
      visible = rect.intersection(area)
      visible unless visible.nil? || visible.width <= 0 || visible.height <= 0
    end

    def safe(widget)
      return clamp_ratio(widget) if GAUGES.any? { |gauge| widget.is_a?(gauge) }

      field = CONTAINERS.find { |container, _| widget.is_a?(container) }&.last
      return widget unless field

      children = widget.public_send(field)
      widget.with(field => children.is_a?(Array) ? children.map { |child| safe(child) } : safe(children))
    end

    def clamp_ratio(widget)
      ratio = widget.ratio
      return widget.with(ratio: 0.0) if ratio.nan? # before between?, which raises on NaN
      return widget if ratio.between?(0.0, 1.0)

      widget.with(ratio: ratio.clamp(0.0, 1.0))
    end
  end
end
