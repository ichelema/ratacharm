# frozen_string_literal: true

module Ratacharm
  module Components
    # Interactive scrollbar on ratatui's Scrollbar: an arrow at each end and a
    # thumb on the track between them. With `viewport_length:` the position is
    # a scroll offset, 0..content_length - viewport_length (the last page
    # shows in full), and the thumb is viewport / content long; without one it
    # is an index, 0..content_length - 1, and ratatui sizes the thumb with the
    # bar's own length. position=, content_length= and viewport_length=
    # clamp, so the position never leaves that range.
    #
    # Keys (vertical: up/down, k/j; horizontal: left/right, h/l) step by 1,
    # page up/down by a viewport (10 without one), home/end jump to the ends:
    # Result.changed(position) when it moves, Result.handled at an edge (like
    # List), nil for other keys.
    # Mouse, on the drawn bar: a click on an arrow steps by 1; a click on the
    # track jumps so the thumb centers on it; a drag follows the pointer (onto
    # an arrow: all the way to that end). The wheel steps by 1 anywhere in the
    # pane. Same Results as the keys; releases and plain moves → nil.
    # The thumb takes the focus style while focused.
    #
    # It draws along one edge of its area: the last column (:vertical_right),
    # the first (:vertical_left), the last row (:horizontal / :horizontal_bottom)
    # or the first (:horizontal_top). Give it a pane of its own, 1 column wide
    # beside a list, so clicks reach it. The bar and the content it scrolls
    # each move on their own: the controller syncs them on every show, and
    # whichever moved since the last draw leads:
    #
    #   slot(:files) { Ratacharm::Components::List.new(items: Dir.children(".")) }
    #   slot(:bar) { Ratacharm::Components::Scrollbar.new(content_length: 0) }
    #
    #   def show
    #     bar.content_length = files.items.length
    #     if bar.position == @synced
    #       bar.position = files.selected_index.to_i # the list moved
    #     else
    #       files.state.select(bar.position) # the bar moved
    #     end
    #     @synced = bar.position
    #     draw ShowView.new(files: files, bar: bar) # panes: files, and bar 1 column wide
    #   end
    #
    # A view drawing plain text needs no sync: it reads the offset itself and
    # passes only the rows in view (ratatui's Paragraph scroll is a u16, which
    # a long log outgrows),
    # RatatuiRuby::Widgets::Paragraph.new(text: log_lines[bar.position, area.height].join("\n")).
    class Scrollbar < Component
      PAGE = 10
      KEYS = {vertical: [%i[up k], %i[down j]], horizontal: [%i[left h], %i[right l]]}.freeze

      def initialize(content_length:, position: 0, viewport_length: nil, orientation: :vertical_right, **assigns)
        super(**assigns)
        @orientation = orientation
        @position = position
        self.content_length = content_length
        self.viewport_length = viewport_length
      end

      attr_reader :position, :content_length, :viewport_length, :orientation

      def position=(position)
        @position = position.clamp(0, max_position)
      end

      def content_length=(length)
        @content_length = length.clamp(0..)
        self.position = position
      end

      def viewport_length=(length)
        @viewport_length = length&.clamp(1..)
        self.position = position
      end

      def max_position = [content_length - (viewport_length || 1), 0].max

      def handle_key(event)
        back, forward = KEYS.fetch(horizontal? ? :horizontal : :vertical)
        page = viewport_length || PAGE
        case Charming.key_of(event)
        when *back then scroll_to(position - 1)
        when *forward then scroll_to(position + 1)
        when :page_up then scroll_to(position - page)
        when :page_down then scroll_to(position + page)
        when :home then scroll_to(0)
        when :end then scroll_to(max_position)
        end
      end

      def handle_mouse(event)
        return scroll_to(position + ((event.button_name == :scroll_up) ? -1 : 1)) if event.scroll?

        cell = (event.click? || event.drag?) && bar_cell(event)
        return nil unless cell

        case cell
        when 0 then scroll_to(event.click? ? position - 1 : 0)
        when bar_length - 1 then scroll_to(event.click? ? position + 1 : max_position)
        else scroll_to(position_at(cell - 1, bar_length))
        end
      end

      def draw(frame, area)
        @area = area.intersection(frame.area) # ratatui draws the bar on the visible part only
        # ratatui counts positions, not lines: 0..max_position, none without content (no bar).
        state = RatatuiRuby::ScrollbarState.new(content_length.zero? ? 0 : max_position + 1)
        state.position = position
        state.viewport_content_length = viewport_length || 0 # 0: the bar's own length
        frame.render_stateful_widget(
          RatatuiRuby::Widgets::Scrollbar.new(
            content_length: state.content_length, position: position, orientation: orientation,
            **focus_kwargs(:thumb_style)
          ),
          area, state
        )
      end

      private

      def horizontal? = %i[horizontal horizontal_bottom horizontal_top].include?(orientation)

      def scroll_to(target)
        before = position
        self.position = target
        (position == before) ? Result.handled : Result.changed(position)
      end

      def bar_length = horizontal? ? @area.width : @area.height

      # The cell index along the bar under a pane-local event, or nil off the
      # bar — and always nil when ratatui drew none (no content, or no room
      # for a track between the arrows). Unknown orientations draw like
      # :vertical_right, as in ratatui.
      def bar_cell(event)
        return nil unless @area && content_length.positive? && bar_length >= 3

        along, across, depth = horizontal? ? [event.x, event.y, @area.height] : [event.y, event.x, @area.width]
        line = %i[vertical_left horizontal_top].include?(orientation) ? 0 : depth - 1
        along if across == line && along < bar_length
      end

      # The position for a click on track *cell*: ratatui then draws the thumb
      # centered on the cell as closely as any position can, and of the
      # positions drawing it that close, the click takes the proportional one.
      # Thumb centers never decrease as the position grows, so bisect.
      def position_at(cell, length)
        middle = cell + 0.5
        after = first_position { |at| thumb_center(at, length) >= middle } || max_position
        reach = [[after - 1, 0].max, after].map { |at| (thumb_center(at, length) - middle).abs }.min
        low = first_position { |at| thumb_center(at, length) >= middle - reach }
        high = (first_position { |at| thumb_center(at, length) > middle + reach } || max_position + 1) - 1
        viewport = viewport_length || length
        (middle * (max_position + viewport) / (length - 2) - viewport / 2.0).round.clamp(low, high)
      end

      def first_position(&) = (0..max_position).bsearch(&)

      # The middle of the thumb ratatui draws at position *at* on a *length*
      # cell bar, in track cells. RatatuiRuby 1.5.2 ships ratatui 0.30.0,
      # whose part_lengths rounds both thumb ends in floating point (later
      # ratatui-widgets releases switched to integer rounding).
      def thumb_center(at, length)
        track = length - 2
        viewport = viewport_length || length
        span = (max_position + viewport).to_f
        first = (at * track / span).round.clamp(0, track - 1)
        last = ((at + viewport) * track / span).round.clamp(0, track)
        (first + [last, first + 1].max) / 2.0
      end
    end
  end
end
