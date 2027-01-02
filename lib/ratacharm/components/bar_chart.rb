# frozen_string_literal: true

module Ratacharm
  module Components
    # Categorical bars on ratatui's BarChart, one of them highlighted. `data:`
    # is a Hash (label => value) or an array of [label, value] pairs. Labels
    # show centered under the bars, cut to bar_width; with
    # `direction: :horizontal` the bars grow rightward and the labels take a
    # column on their left. Values are what ratatui draws: integers (floats
    # truncate; negatives, NaN and infinities draw as empty bars) scaled to
    # `max:` (default: the largest value). data= refreshes them and keeps the
    # highlight on a bar that exists. Only the bars that fit the pane whole
    # are drawn: they scroll to keep the highlighted one in view.
    #
    # handle_key: left/right or h/l move the highlight (up/down or k/j when
    # horizontal), home/end jump to the first/last bar → Result.changed(index),
    # which needs no handler (Charming repaints); enter/space →
    # Result.selected([label, value]). Empty data → nil.
    # handle_mouse: a click on a bar — anywhere in its columns (rows when
    # horizontal), label and value included — highlights it →
    # Result.selected([label, value]); a click in a gap or past the last
    # drawn bar, and the wheel → nil.
    #
    #   slot(:sales) { Ratacharm::Components::BarChart.new(data: {"Q1" => 50, "Q2" => 80}) }
    #   on_select :sales, :quarter_picked
    #
    #   def quarter_picked((quarter, total)) = (@status = "#{quarter}: #{total}") && show
    #
    # Bars paint with :info (cyan without a theme); the highlighted one with
    # the focus style while focused, else :selected (reversed without a
    # theme). ratatui styles a bar's whole column (row when horizontal), so
    # the highlight spans it end to end.
    class BarChart < Component
      VERTICAL_STEPS = {left: -1, h: -1, right: 1, l: 1}.freeze
      HORIZONTAL_STEPS = {up: -1, k: -1, down: 1, j: 1}.freeze
      U64 = 0..(2**64 - 1)

      def initialize(data:, bar_width: 3, bar_gap: 1, direction: :vertical, max: nil, **assigns)
        super(**assigns)
        @bar_width = bar_width
        @bar_gap = bar_gap
        @direction = direction
        @max = max unless max.to_f.nan? # a NaN scale (0.0 / 0) falls back to the largest value
        @offset = 0 # the first drawn bar
        self.data = data
      end

      attr_reader :data, :highlighted

      # The first bar is highlighted when bars arrive, none without them.
      def data=(data)
        @data = data.to_a
        @highlighted = @data.empty? ? nil : (@highlighted || 0).clamp(0, @data.size - 1)
      end

      # [label, value] of the highlighted bar, or nil without data.
      def highlighted_bar
        highlighted && data[highlighted]
      end

      def handle_key(event)
        return nil if data.empty?

        key = Charming.key_of(event)
        step = (horizontal? ? HORIZONTAL_STEPS : VERTICAL_STEPS)[key]
        return highlight(highlighted + step) if step

        case key
        when :home then highlight(0)
        when :end then highlight(data.size - 1)
        when :enter, :space then Result.selected(highlighted_bar)
        end
      end

      def handle_mouse(event)
        index = left_click?(event) && bar_at(event.x, event.y)
        return nil unless index

        @highlighted = index
        Result.selected(highlighted_bar)
      end

      def draw(frame, area)
        @area = RatatuiRuby::Layout::Rect.new(width: area.width, height: area.height) # pane-local, like mouse events
        scroll
        all = bars
        frame.render_widget(
          RatatuiRuby::Widgets::BarChart.new(
            data: [RatatuiRuby::Widgets::BarChart::BarGroup.new(label: nil, bars: all.drop(@offset).first(fitting))], # ratatui sums their width in a u16
            bar_width: @bar_width, bar_gap: @bar_gap, direction: @direction,
            max: (@max || all.map(&:value).max)&.clamp(U64) # the scale of every bar, not just the drawn ones
          ),
          area
        )
      end

      private

      def horizontal? = @direction == :horizontal

      # How many bars ratatui draws on the last drawn area: those that fit whole.
      def fitting
        extent = horizontal? ? @area.height : @area.width
        @bar_width.positive? ? (extent + @bar_gap) / (@bar_width + @bar_gap) : 0
      end

      # Moves the drawn window just enough to show the highlighted bar,
      # leaving no room unused after the last bar.
      def scroll
        visible = fitting
        return @offset = 0 unless highlighted && visible.positive?

        @offset = @offset.clamp(0, [data.size - visible, 0].max).clamp(highlighted - visible + 1, highlighted)
      end

      def highlight(index)
        @highlighted = index.clamp(0, data.size - 1)
        Result.changed(highlighted)
      end

      # Bar objects in one unlabelled group: RatatuiRuby's [label, value, style]
      # shortcut turns the last tuple's style into the whole chart's style.
      # ratatui takes u64 values: RatatuiRuby raises on the others.
      def bars
        normal = theme_style(:info, {fg: :cyan})
        data.each_with_index.map do |(label, value), index|
          RatatuiRuby::Widgets::BarChart::Bar.new(
            value: value.finite? ? value.clamp(U64) : 0, label: Ansi.utf8(label),
            style: (index == highlighted) ? highlight_style : normal
          )
        end
      end

      def highlight_style
        focused ? focus_style : theme_style(:selected, {modifiers: [:reversed]})
      end

      # ratatui places the n-th drawn bar at n * (bar_width + bar_gap) from the
      # left edge (top edge when horizontal).
      def bar_at(x, y)
        return nil unless @area&.contains?(x, y) && @bar_width.positive?

        slot, within = (horizontal? ? y : x).divmod(@bar_width + @bar_gap)
        index = @offset + slot
        index if within < @bar_width && slot < fitting && index < data.size
      end
    end
  end
end
