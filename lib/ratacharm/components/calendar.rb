# frozen_string_literal: true

require "date"

module Ratacharm
  module Components
    # Date picker on ratatui's monthly Calendar: the month of `date` as a
    # Sunday-first grid with the chosen day marked. `events:` (Date => style)
    # paints extra days; refresh it with `events=`, move the pick with `date=`.
    #
    # Keys: left/right (h/l) move a day, up/down (k/j) a week, page up/down a
    # month (the day clamps to the month's length: Jan 31 → Feb 28), home/end
    # go to the month's first/last day, t to today — each → Result.changed(date),
    # or Result.handled when the date stays put. enter/space →
    # Result.selected(date); other keys → nil.
    # Mouse: a click on a day picks it → Result.selected(date); a day of the
    # surrounding months picks that date in its own month. Clicks on the
    # headers, the gutters between days and blank cells → nil.
    #
    # The chosen day paints with the focus style while focused, else with the
    # theme's :selected token (reversed without a theme), over its event style.
    # The month header uses :title; weekdays and surrounding days use :muted
    # (dark gray without a theme).
    #
    # The grid is `width` x `height`, and `height` changes with the month (4
    # to 6 week rows plus the headers): size the pane with it. A shorter pane
    # shows nothing, since ratatui would paint the remaining weeks below it.
    #
    # Dates follow the grid's proleptic Gregorian calendar, before 1582 too
    # (Ruby's default turns Julian there; `date` stays the same day), and
    # date= keeps them from February -9999 to November 9999, the months
    # ratatui can draw.
    #
    #   slot(:due) { Ratacharm::Components::Calendar.new(events: {release_day => {fg: :red}}) }
    #   on_select :due, :schedule
    #
    #   def schedule(date) = (@deadline = date) && show
    #   # view: due.draw(frame, panes(area)[:due]) on a due.width x due.height pane
    class Calendar < Component
      WIDTH = 21 # 7 days, each a 1-column gutter and 2 digit columns
      MUTED = {fg: :dark_gray}.freeze
      # ratatui's dates end at years ±9999 and its grid reaches into the
      # neighbouring months: December 9999 or January -9999 panic, a fatal
      # error that kills the app.
      DATES = Date.new(-9999, 2, 1, Date::GREGORIAN)..Date.new(9999, 11, 30, Date::GREGORIAN)

      def initialize(date: Date.today, events: {}, show_month_header: true, show_weekdays_header: true,
        show_surrounding: true, **assigns)
        super(**assigns)
        self.date = date
        @events = events
        @show_month_header = show_month_header
        @show_weekdays_header = show_weekdays_header
        @show_surrounding = show_surrounding
      end

      attr_reader :date
      attr_writer :events

      def date=(date)
        @date = date.gregorian.clamp(DATES)
      end

      def width = WIDTH

      def height = header_rows + weeks

      def handle_key(event)
        case Charming.key_of(event)
        when :left, :h then move_to(date - 1)
        when :right, :l then move_to(date + 1)
        when :up, :k then move_to(date - 7)
        when :down, :j then move_to(date + 7)
        when :page_up then move_to(date << 1)
        when :page_down then move_to(date >> 1)
        when :home then move_to(first_day)
        when :end then move_to(last_day)
        when :t then move_to(Date.today)
        when :enter, :space then Result.selected(date)
        end
      end

      def handle_mouse(event)
        picked = left_click?(event) && date_at(event.x, event.y)
        return nil unless picked

        self.date = picked
        Result.selected(picked)
      end

      def draw(frame, area)
        @hidden = area.height < height
        return if @hidden

        if @show_month_header
          frame.render_widget(month_header, RatatuiRuby::Layout::Rect.new(x: area.x, y: area.y, width: area.width, height: 1))
          area = RatatuiRuby::Layout::Rect.new(x: area.x, y: area.y + 1, width: area.width, height: area.height - 1)
        end
        muted = theme_style(:muted, MUTED)
        frame.render_widget(
          RatatuiRuby::Widgets::Calendar.new(
            year: date.year, month: date.month, events: day_styles, header_style: muted,
            show_weekdays_header: @show_weekdays_header, show_surrounding: (muted if @show_surrounding)
          ),
          area
        )
      end

      private

      def move_to(day)
        before = date
        self.date = day
        (date == before) ? Result.handled : Result.changed(date)
      end

      def first_day = Date.new(date.year, date.month, 1, Date::GREGORIAN)

      def last_day = (first_day >> 1) - 1

      def weeks = (first_day.wday + last_day.day + 6) / 7

      def header_rows = [@show_month_header, @show_weekdays_header].count(&:itself)

      # The day drawn at pane-local (x, y), or nil off the day cells.
      def date_at(x, y)
        weekday, column = x.divmod(3)
        week = y - header_rows
        return nil if @hidden || column.zero? || weekday > 6 || !week.between?(0, weeks - 1)

        day = first_day - first_day.wday + week * 7 + weekday
        day if (@show_surrounding || day.month == date.month) && DATES.cover?(day)
      end

      # RatatuiRuby styles both headers with one header_style: the month
      # header is drawn here, as ratatui does (a centered line styled
      # edge to edge), so it can take :title while the weekdays stay :muted.
      def month_header
        RatatuiRuby::Text::Line.new(
          spans: [RatatuiRuby::Text::Span.new(content: "#{Date::MONTHNAMES[date.month]} #{date.year}")],
          alignment: :center, style: theme_style(:title)
        )
      end

      # The mark goes over the day's event style like ratatui's Style#patch:
      # the mark's colors win, modifiers add up. ratatui places days by
      # year/month/day, so the event days move to the grid's calendar too.
      def day_styles
        mark = focused ? focus_style : theme_style(:selected, {modifiers: [:reversed]})
        events = @events.transform_keys(&:gregorian)
        style = events[date].to_h.compact.merge(mark.to_h.compact) { |key, old, new| (key == :modifiers) ? old | new : new }
        events.merge(date => style)
      end
    end
  end
end
