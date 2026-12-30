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
    # Blank cells that differ from plain blanks in the buffer, not on the screen.
    HIDDEN_BLANKS = RatatuiRuby::Widgets::Block.new(borders: [], style: RatatuiRuby::Style::Style.new(modifiers: [:hidden]))
    # Drawn over a frame, sets every color back to the terminal's own; the text
    # and the modifiers stay.
    NO_COLORS = RatatuiRuby::Widgets::Block.new(borders: [], style: RatatuiRuby::Style::Style.new(fg: :reset, bg: :reset, underline_color: :reset))

    # Draws a body of any kind on the whole of a ClippedFrame.
    def self.draw_body(body, frame)
      return body.call(frame) if body.respond_to?(:call)

      frame.render_widget(body.respond_to?(:draw) ? body : RatatuiRuby::Widgets::Paragraph.new(text: Ansi.text(body.to_s)), frame.area)
    end

    # no_color: true is for a terminal with NO_COLOR set. ratatui writes a cell's
    # modifiers, then its colors, and there crossterm 0.29 writes a color as an
    # empty SGR, which resets the modifiers too: the focused row lost its bold.
    # Cells without colors have none to write. crossterm's main branch has the
    # fix: this can go once ratatui_ruby is built with a release that has it.
    def initialize(no_color: false)
      @no_color = no_color
    end

    def render(body)
      wipe if @invalidated
      RatatuiRuby.draw do |frame|
        Renderer.draw_body(body, ClippedFrame.new(frame))
      ensure # a frame whose body raises is written too
        frame.render_widget(NO_COLORS, frame.area) if @no_color
      end
    end

    # ratatui diffs each frame with the previous buffer and writes only the cells
    # that changed: after a resize back to the same size, or a SIGCONT, what
    # something else wrote on the screen stayed there. The next render wipes the
    # screen first. Only a flag: Runtime#resume calls this in SIGCONT's trap.
    def invalidate = @invalidated = true

    private

    # Terminal#clear, which RatatuiRuby doesn't expose: every cell differs between
    # the two frames, so the second one writes them all. It is plain blanks, like
    # the screen under the first frame: over the hidden ones ratatui also writes
    # the trailing cell of an emoji like ❤️, which shifts the row by a column. The
    # flag drops first: a SIGCONT in here holds for the next render.
    #
    # A resize to a new size needs both frames too, though ratatui clears the
    # screen itself then: that clear and the hidden blanks paint with the
    # background color another program left on. ratatui resets it at the end of
    # the first frame, so the second one writes its blanks with no color.
    def wipe
      @invalidated = false
      RatatuiRuby.draw(HIDDEN_BLANKS)
      RatatuiRuby.draw(RatatuiRuby::Widgets::Clear.new)
    end
  end

  # RatatuiRuby's Frame with every widget area clipped to the buffer. ratatui's
  # Clear panics on cells outside the buffer — an unrescuable Ruby `fatal` that
  # kills the app — e.g. a dropdown opening below the last row of a short
  # terminal. Rects may even start off-screen or at negative coordinates here;
  # only the visible part reaches ratatui. Same interface as RatatuiRuby::Frame.
  class ClippedFrame
    # The style View#paint_background laid under the whole frame, or nil: a
    # dropdown that clears cells over the app's paints it back (Component.cleared_background).
    attr_accessor :background

    # ratatui asserts 0 <= ratio <= 1 for these and panics the same way, so a
    # stray ratio (rounding, a task overshooting its total, 0/0) is clamped.
    GAUGES = [RatatuiRuby::Widgets::Gauge, RatatuiRuby::Widgets::LineGauge].freeze
    # ratatui draws these children itself, so a gauge, canvas or chart among them
    # never reaches render_widget: they are made safe on the way in.
    CONTAINERS = {
      RatatuiRuby::Widgets::Block => :children,
      RatatuiRuby::Layout::Layout => :children,
      RatatuiRuby::Widgets::Overlay => :layers,
      RatatuiRuby::Widgets::Center => :child
    }.freeze

    # Whether ratatui can plot on a bound: from 1e300 on in size its canvas math
    # can overflow, and a line never ends (100% CPU, signals ignored). False for
    # NaN and infinities too. Read as the Float ratatui gets: 10**300 is under
    # 1e300 as an Integer only.
    def self.plottable?(bound) = bound.abs.to_f < 1e300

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
      case widget
      when *GAUGES then return clamp_ratio(widget)
      when RatatuiRuby::Widgets::Canvas then return safe_plot(widget, :shapes, widget.x_bounds, widget.y_bounds)
      when RatatuiRuby::Widgets::Chart then return safe_plot(widget, :datasets, widget.x_axis.bounds, widget.y_axis.bounds)
      end

      field = CONTAINERS.find { |container, _| widget.is_a?(container) }&.last
      return widget unless field

      children = widget.public_send(field)
      widget.with(field => children.is_a?(Array) ? children.map { |child| safe(child) } : safe(children))
    end

    # On bounds in reverse order ratatui draws no line either, but its clipping
    # loop never ends on a NaN coordinate.
    def safe_plot(widget, field, *bounds)
      return widget if bounds.all? { |low, high| ClippedFrame.plottable?(low) && ClippedFrame.plottable?(high) && low <= high }

      widget.with(field => [])
    end

    def clamp_ratio(widget)
      ratio = widget.ratio
      return widget.with(ratio: 0.0) if ratio.nan? # before between?, which raises on NaN
      return widget if ratio.between?(0.0, 1.0)

      widget.with(ratio: ratio.clamp(0.0, 1.0))
    end
  end
end
