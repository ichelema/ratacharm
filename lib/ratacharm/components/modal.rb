# frozen_string_literal: true

module Ratacharm
  module Components
    # Centered confirm dialog. While open it swallows every key that reaches
    # it: y/Y/enter → Result.submitted(true), n/N/escape → Result.cancelled
    # (chords like ctrl+y do neither), up/down/page_up/page_down/home/end
    # scroll a message taller than the box, anything else → Result.handled.
    # captures_text? is true, so printable keys reach it before any key
    # binding (a global "q" can't quit under the dialog); Charming still runs
    # global bindings on the other keys (ctrl chords, escape, enter, arrows)
    # first. Pair it with Charming's modal focus scope so keys reach it at all:
    #
    #   focus.push_scope([:confirm], origin: :modal)   # open
    #   focus.pop_scope                                # close (in on_submit/on_cancel)
    #
    # Draw it LAST in the view (over everything) with the full screen area —
    # it centers itself and clears its backdrop. The message (any object, via
    # to_s, or a callable returning one for live values) wraps within `width:`
    # and the box grows to fit it, never past the area; `height:` fixes the
    # box height instead. While its scope is open the modal receives every
    # click in screen coordinates: it swallows them (no buttons, like
    # Charming's Modal) and scrolls with the wheel. Theme tokens: :modal (box),
    # :border, :title, :muted (help).
    class Modal < Component
      # Box rows around the message: borders, blank rows above and below, the gap and the help line.
      CHROME = 6
      MAX_SCROLL = 65_535 # u16::MAX, ratatui's Paragraph scroll

      def initialize(message:, title: "Confirm", help: "y confirms · n/esc cancels",
        width: 44, height: nil, **assigns)
        super(**assigns)
        @message = message
        @title = title
        @help = help
        @width = width
        @height = height
        @scroll = @max_scroll = 0
        @page = 1
      end

      # Reached through its pushed focus scope only.
      def focusable?
        false
      end

      def captures_text?
        true
      end

      def handle_key(event)
        case Charming.key_signature(event)
        when :y, :Y, :enter then close(Result.submitted(true))
        when :n, :N, :escape then close(Result.cancelled)
        when :up then scroll(-1)
        when :down then scroll(+1)
        when :page_up then scroll(-@page)
        when :page_down then scroll(+@page)
        when :home then scroll(-@max_scroll)
        when :end then scroll(+@max_scroll)
        else Result.handled # modal: swallow everything else while open
        end
      end

      def handle_mouse(event)
        return scroll((event.button_name == :scroll_up) ? -1 : 1) if event.scroll?

        Result.handled if event.click?
      end

      def draw(frame, area)
        width = [@width, area.width].min
        text = RatatuiRuby::Widgets::Paragraph.new(text: Ansi.expand_rows(message.to_s), wrap: true, alignment: :center)
        # ponytail: RatatuiRuby's internal line counter (Paragraph#line_count wraps it but prints
        # an experimental-feature warning at exit); switch to line_count once it is stable.
        lines = RatatuiRuby._paragraph_line_count(text, [width - 2, 0].max)
        rect = centered(area, width, [@height || lines + CHROME, area.height].min)
        pad = (rect.height > CHROME) ? 1 : 0 # blank rows above and below, when there is room
        block = RatatuiRuby::Widgets::Block.new(
          title: Ansi.expand_row(@title), borders: [:all], border_type: :rounded, padding: [0, 0, pad, pad],
          style: theme_style(:modal), border_style: theme_style(:border), title_style: theme_style(:title)
        )
        inner = block.inner(rect)
        reserved = (inner.height - 1).clamp(0, 2) # the help line, then the gap above it
        body = RatatuiRuby::Layout::Rect.new(x: inner.x, y: inner.y, width: inner.width, height: inner.height - reserved)
        @page = [body.height, 1].max
        # ponytail: ratatui takes the scroll as a u16, so the rows past 65_535 plus the body's
        # height are out of reach; showing them means cutting the visible rows in Ruby, redoing
        # ratatui's centered word wrap line by line.
        @max_scroll = (lines - body.height).clamp(0, MAX_SCROLL)
        @scroll = @scroll.clamp(0, @max_scroll)

        frame.render_widget(RatatuiRuby::Widgets::Clear.new, rect)
        frame.render_widget(block, rect)
        frame.render_widget(text.with(scroll: [@scroll, 0]), body)
        draw_help(frame, inner) if reserved.positive?
      end

      def message
        @message.respond_to?(:call) ? @message.call : @message
      end

      private

      # Leaving the dialog: the next opening starts at the top of the message.
      def close(result)
        @scroll = 0
        result
      end

      def scroll(delta)
        @scroll = (@scroll + delta).clamp(0, @max_scroll)
        Result.handled
      end

      def draw_help(frame, inner)
        frame.render_widget(
          RatatuiRuby::Widgets::Paragraph.new(text: Ansi.paragraph_text(@help), alignment: :center, style: theme_style(:muted, {fg: :dark_gray})),
          RatatuiRuby::Layout::Rect.new(x: inner.x, y: inner.y + inner.height - 1, width: inner.width, height: 1)
        )
      end

      def centered(area, width, height)
        RatatuiRuby::Layout::Rect.new(
          x: area.x + (area.width - width) / 2,
          y: area.y + (area.height - height) / 2,
          width: width, height: height
        )
      end
    end
  end
end
