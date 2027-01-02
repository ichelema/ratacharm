# frozen_string_literal: true

module Ratacharm
  module Components
    # Plots data on ratatui's Chart (axes, labels, braille lines) with a
    # cursor on the points of the first dataset. Charming's form is `series:`,
    # one numeric array plotted against its indices, drawn as `kind:` :line or
    # :bar; ratatui adds :scatter. For full control pass `datasets:`, an array
    # of hashes {name:, data: [[x, y], ...], kind:, style:, marker:} where only
    # data is required. series= and datasets= refresh the data and keep the
    # cursor on a point that exists.
    #
    # Bounds default to the data's range (bars include 0, a single value is
    # widened by 1 on each side, by about 1% from 2**53 on, no data gives 0..1)
    # and labels to the two bounds, so the axes always show; `x_labels: []`
    # hides the x axis. A given bound that is NaN, infinite or 1e300 or more in
    # size gives way to the default one on that side, or, when that is not past
    # the other bound, to the other bound widened like a single value.
    #
    # handle_key: left/right or h/l move the cursor, home/end jump to the
    # first/last point → Result.changed([x, y]), which needs no handler
    # (Charming repaints); enter → Result.selected([x, y]).
    # handle_mouse: a click inside the axes moves the cursor to the point
    # nearest by x, one drawn in the clicked column when there is one →
    # Result.selected([x, y]); clicks on the labels, the axes or the readout
    # row, and the wheel → nil. Without points → nil.
    #
    #   slot(:latency) { Ratacharm::Components::Chart.new(series: samples, y_title: "ms") }
    #   on_select :latency, :sample_picked
    #
    #   def sample_picked((index, ms)) = (@status = "##{index}: #{ms} ms") && show
    #
    # The pane's top row reads out the cursor's "x, y" (cut at its start,
    # behind "…", when the pane is narrower); the x axis and its labels take
    # the last two, so give it 4 rows or more. The readout and the cell
    # plotting the cursor point use the focus style while focused, else
    # :selected (reversed without a theme). Datasets without a style paint
    # with :info (cyan without a theme).
    class Chart < Component
      # Canvas dots per cell of the chart markers RatatuiRuby maps; the others plot one.
      DOTS = {braille: [2, 4], half_block: [1, 2]}.freeze

      def initialize(series: nil, datasets: nil, kind: :line, x_bounds: nil, y_bounds: nil, x_title: nil,
        y_title: nil, x_labels: nil, y_labels: nil, marker: :braille, **assigns)
        super(**assigns)
        @kind = kind
        @x_bounds = x_bounds
        @y_bounds = y_bounds
        @x_title = x_title
        @y_title = y_title
        @x_labels = x_labels
        @y_labels = y_labels
        @marker = marker
        if series
          self.series = series
        else
          self.datasets = datasets || []
        end
      end

      attr_reader :datasets, :cursor

      # One dataset: the values against their indices.
      def series=(values)
        self.datasets = [{data: values.each_with_index.map { |value, index| [index, value] }}]
      end

      # The cursor starts on the first point when points arrive. NaN, infinite
      # and huge (1e300 or more) samples are left out: ratatui cannot place them.
      def datasets=(datasets)
        @datasets = datasets.map { |set| set.merge(data: set[:data].select { |point| point.all? { |value| ClippedFrame.plottable?(value) } }) }
        @cursor = points.empty? ? nil : (@cursor || 0).clamp(0, points.size - 1)
      end

      # [x, y] under the cursor, or nil without points.
      def cursor_point
        cursor && points[cursor]
      end

      def handle_key(event)
        return nil unless cursor

        case Charming.key_of(event)
        when :left, :h then move(cursor - 1)
        when :right, :l then move(cursor + 1)
        when :home then move(0)
        when :end then move(points.size - 1)
        when :enter then Result.selected(cursor_point)
        end
      end

      def handle_mouse(event)
        return nil unless cursor && left_click?(event) && @graph&.contains?(event.x, event.y)

        @cursor = nearest(event.x - @graph.x)
        Result.selected(cursor_point)
      end

      def draw(frame, area)
        x_range = range(@x_bounds, 0)
        y_range = range(@y_bounds, 1)
        x_labels = @x_labels&.map { |label| Ansi.utf8(label) } || x_range.map { |value| format_number(value) }
        y_labels = @y_labels&.map { |label| Ansi.utf8(label) } || y_range.map { |value| format_number(value) }
        # ponytail: RatatuiRuby 1.5.2's ratatui divides by zero (a fatal) on one
        # y label; an empty top label avoids it until the gem ships the fix.
        y_labels += [""] if y_labels.size == 1
        plot = area.with(y: area.y + 1, height: [area.height - 1, 0].max) # below the readout row
        frame.render_widget(readout(area.width), area.with(height: [area.height, 1].min))
        frame.render_widget(
          RatatuiRuby::Widgets::Chart.new(
            datasets: widget_datasets(y_range),
            x_axis: RatatuiRuby::Widgets::Axis.new(title: Ansi.utf8(@x_title), bounds: x_range, labels: x_labels, style: theme_style(:border)),
            y_axis: RatatuiRuby::Widgets::Axis.new(title: Ansi.utf8(@y_title), bounds: y_range, labels: y_labels, style: theme_style(:border)),
            style: theme_style(:text) # the plot's canvas resets the background to this style's
          ),
          plot
        )
        graph = graph_rect(plot, x_labels, y_labels)
        highlight_cursor(frame, graph, x_range, y_range) if graph && cursor_point
        @x_range = x_range
        @graph = graph&.offset(-area.x, -area.y) # pane-local, like mouse events
      end

      private

      def points = datasets.dig(0, :data) || []

      def kind(set) = set[:kind] || @kind

      def move(index)
        @cursor = index.clamp(0, points.size - 1)
        Result.changed(cursor_point)
      end

      # The :block marker paints a point's background in its color too, so
      # reversed alone would leave the cursor cell unchanged.
      def cursor_style
        focused ? focus_style : theme_style(:selected, {bg: :reset, modifiers: [:reversed]})
      end

      # ratatui would cut the end, showing a wrong y: cut the (ASCII) start instead.
      def readout(width)
        text = cursor_point ? cursor_point.map { |value| format_number(value) }.join(", ") : ""
        text = "…#{text[(text.length - width + 1)..]}" if text.length > width
        RatatuiRuby::Widgets::Paragraph.new(text: RatatuiRuby::Text::Span.new(content: text, style: cursor_style), alignment: :right)
      end

      # Two decimals from 1 on (3 → "3", 2.0 → "2", 1.234 → "1.23"), four
      # significant digits under it (0.00123 → "0.00123"); + 0.0 turns -0.0 into 0.0.
      def format_number(value)
        (value.abs < 1) ? format("%.4g", value + 0.0) : value.round(2).to_s.delete_suffix(".0")
      end

      # ponytail: RatatuiRuby 1.5 maps only :scatter and :line onto ratatui's
      # graph types, so :bar is a line zigzagging through its base: under the
      # plot (clipped away) when the y range starts at 0 or above, else y = 0,
      # which then shows as a zero line; pass graph_type :bar once it maps.
      def widget_datasets(y_range)
        base = (y_range[0] >= 0) ? -1 : 0
        datasets.map do |set|
          data = (kind(set) == :bar) ? set[:data].flat_map { |x, y| [[x, base], [x, y], [x, base]] } : set[:data]
          RatatuiRuby::Widgets::Dataset.new(
            name: Ansi.utf8(set[:name]), data: data, style: set[:style] || theme_style(:info, {fg: :cyan}),
            marker: set[:marker] || @marker, graph_type: (kind(set) == :scatter) ? :scatter : :line
          )
        end
      end

      # Restyles the cell ratatui plots the cursor point in (canvas
      # Painter#get_point with the first dataset's marker), keeping its glyph.
      def highlight_cursor(frame, graph, x_range, y_range)
        x, y = cursor_point.map(&:to_f)
        left, right = x_range.map(&:to_f)
        bottom, top = y_range.map(&:to_f)
        return unless x.between?(left, right) && y.between?(bottom, top) && left < right && bottom < top

        dots_x, dots_y = dots
        column = ((x - left) * (graph.width * dots_x - 1) / (right - left)).round / dots_x
        row = ((top - y) * (graph.height * dots_y - 1) / (top - bottom)).round / dots_y
        cell = RatatuiRuby::Layout::Rect.new(x: graph.x + column, y: graph.y + row, width: 1, height: 1)
        frame.render_widget(RatatuiRuby::Widgets::Block.new(borders: [], style: cursor_style), cell)
      end

      # Explicit bounds where ratatui can draw them, else the data's range (see
      # the class comment).
      def range(bounds, axis)
        return data_range(axis) unless bounds
        return bounds if bounds.all? { |bound| ClippedFrame.plottable?(bound) }

        low, high = bounds.zip(data_range(axis)).map { |bound, own| ClippedFrame.plottable?(bound) ? bound : own }
        return [low, high] if low.to_f < high.to_f

        # The default bound is not past the good one: the axis starts, or ends, there.
        ClippedFrame.plottable?(bounds[0]) ? [low, widen(low, low)[1]] : [widen(high, high)[0], high]
      end

      # Compared as the Floats ratatui gets: from 2**53 on two Integers can be
      # the same one, and a margin of 1 can vanish.
      def data_range(axis)
        values = datasets.flat_map { |set| set[:data].map { |point| point[axis] } }
        values << 0 if axis == 1 && datasets.any? { |set| kind(set) == :bar }
        low, high = values.minmax
        return [0, 1] unless low

        (low.to_f < high.to_f) ? [low, high] : widen(low, high)
      end

      # By 1 on each side, or from 2**53 on by 1%, cut to four digits: with all
      # those of the value ratatui would cut the labels.
      def widen(low, high)
        return [low - 1, high + 1] if low.abs < 2**53

        margin = low.abs * 0.01
        [low - margin, high + margin].map { |bound| format("%.4g", bound).to_f }
      end

      # ratatui's Chart#layout: the x labels and the x axis take a row each off
      # the bottom (while rows remain); the widest y label (or the first x
      # label's overhang, at most a third of the width) and the y axis take
      # columns off the left.
      def graph_rect(area, x_labels, y_labels)
        return nil if area.empty?

        bottom = area.bottom - 1
        bottom -= 1 if !x_labels.empty? && bottom > area.y
        left = area.x + left_width(area.width, x_labels, y_labels)
        bottom -= 1 if !x_labels.empty? && bottom > area.y
        left += 1 if !y_labels.empty? && left + 1 < area.right
        RatatuiRuby::Layout::Rect.new(x: left, y: area.y, width: area.right - left, height: bottom - area.y + 1)
      end

      def left_width(width, x_labels, y_labels)
        widths = y_labels.map { |label| label_width(label) }
        widths << [label_width(x_labels.first) - (y_labels.empty? ? 0 : 1), 0].max unless x_labels.empty?
        [widths.max || 0, width / 3].min
      end

      def label_width(label)
        label.respond_to?(:width) ? label.width : RatatuiRuby::Text.width(label.to_s)
      end

      def dots = DOTS.fetch(datasets.dig(0, :marker) || @marker, [1, 1])

      # The middle of the x values ratatui plots in the clicked column (its grid
      # rounds x * (columns * dots - 1) / span to a dot), over the last draw's x
      # range: the points drawn in that column are the nearest.
      def nearest(column)
        low, high = @x_range
        resolution = @graph.width * dots[0] - 1
        x = resolution.positive? ? low + ((column + 0.5) * dots[0] - 0.5) * (high - low) / resolution : low
        points.each_index.min_by { |index| (points[index][0] - x).abs }
      end
    end
  end
end
