# frozen_string_literal: true

module Ratacharm
  module Components
    # Free drawing on ratatui's Canvas. `shapes:` are RatatuiRuby shapes
    # (Widgets::Shape::Line, Rectangle, Circle, Map, Label) in canvas
    # coordinates (x grows rightward over x_bounds, y upward over y_bounds),
    # or a callable returning them, called on every draw for live drawing.
    # Replace them with shapes=. RatatuiRuby 1.5's canvas skips Shape::Point:
    # draw a point as a Line from (x, y) to (x, y).
    #
    # handle_mouse: a click → Result.selected([x, y]), a drag →
    # Result.changed([x, y]) (no handler needed: Charming repaints), where
    # [x, y] is the center of the cell under the pointer in canvas
    # coordinates. No keys (handle_key → nil), so no Tab stop either.
    #
    #   slot(:board) { Ratacharm::Components::Canvas.new(shapes: -> { dots }) }
    #   on_select :board, :place
    #
    #   def dots = (@dots ||= [])
    #
    #   def place((x, y)) = dots << RatatuiRuby::Widgets::Shape::Circle.new(x: x, y: y, radius: 2, color: :red) && show
    #
    # The background keeps the theme's unless background_color: is given.
    # With a bound that is NaN, infinite or 1e300 or more in size, the canvas
    # draws only the background and takes no mouse (handle_mouse → nil).
    class Canvas < Component
      def initialize(shapes: [], x_bounds: [0.0, 100.0], y_bounds: [0.0, 100.0], marker: :braille,
        background_color: nil, **assigns)
        super(**assigns)
        @shapes = shapes
        @x_bounds = x_bounds
        @y_bounds = y_bounds
        @marker = marker
        @background_color = background_color
      end

      attr_writer :shapes

      def shapes
        @shapes.respond_to?(:call) ? @shapes.call : @shapes
      end

      # Mouse only: the clicks still arrive.
      def focusable? = false

      def handle_mouse(event)
        point = point_at(event.x, event.y)
        return nil unless point
        return Result.selected(point) if event.click?

        Result.changed(point) if event.drag?
      end

      def draw(frame, area)
        @area = RatatuiRuby::Layout::Rect.new(width: area.width, height: area.height) # pane-local, like mouse events
        frame.render_widget(
          RatatuiRuby::Widgets::Canvas.new(
            shapes: paintable_bounds? ? shapes : [], x_bounds: @x_bounds, y_bounds: @y_bounds, marker: @marker,
            # ratatui repaints the canvas background (Reset by default): keep the theme's
            background_color: @background_color || theme_style(:text)&.bg
          ),
          area
        )
      end

      private

      # Chart's threshold (the abs test is false for NaN and infinities too):
      # on bounds of 1e300 or more ratatui's canvas math can overflow to
      # Infinity and the draw never returns. The bounds are read as the widget
      # reads them, Float() of [0] and [1], so whatever it accepts still paints.
      def paintable_bounds? = [@x_bounds[0], @x_bounds[1], @y_bounds[0], @y_bounds[1]].all? { |value| Float(value).abs < 1e300 }

      # The cell's center mapped onto the bounds; rows count downward, y upward.
      def point_at(x, y)
        return nil unless @area&.contains?(x, y) && paintable_bounds?

        left, right = @x_bounds
        bottom, top = @y_bounds
        [left + (x + 0.5) * (right - left) / @area.width, top - (y + 0.5) * (top - bottom) / @area.height]
      end
    end
  end
end
