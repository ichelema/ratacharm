# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/calendar"

# A date picker pane under a line that logs the last pick.
module CalendarSpecApp
  Rect = RatatuiRuby::Layout::Rect

  class ShowView < Ratacharm::View
    def panes(_area) = {calendar: Rect.new(x: 2, y: 1, width: calendar.width, height: calendar.height)}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "picked=#{picked}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      calendar.draw(frame, panes(area)[:calendar])
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    on_select :calendar, :pick
    slot(:calendar) { Ratacharm::Components::Calendar.new(date: Date.new(2026, 6, 15)) }

    def show = draw(ShowView.new(calendar: calendar, picked: @picked || "-"))

    def pick(date) = (@picked = date.iso8601) && show
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::Calendar do
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }
  let(:result) { Charming::Components::Result }
  let(:june) { described_class.new(date: Date.new(2026, 6, 15)) }

  def click_at(x, y) = Charming::Events::MouseEvent.new(button: 0, x: x, y: y)

  # Every drawn cell as [x, y, cell], the calendar on a pane of its own size.
  def cells(calendar)
    headless(calendar.width, calendar.height) do
      Ratacharm::Renderer.new.render(calendar)
      (0...calendar.height).flat_map { |y| (0...calendar.width).map { |x| [x, y, RatatuiRuby.get_cell_at(x, y)] } }
    end
  end

  def cell_at(calendar, x, y) = cells(calendar).find { |cx, cy, _| [cx, cy] == [x, y] }.last

  # The [x, y] cells the drawn grid marks as the chosen day (reversed without a theme).
  def marked_cells(calendar)
    cells(calendar).select { |_, _, cell| cell.modifiers.include?(:reversed) }.map { |x, y, _| [x, y] }
  end

  it "draws the month of its date: title, weekdays, Sunday-first weeks with the surrounding days" do
    expect(screen_text(june, width: 21, height: 7).lines).to eq([
      "      June 2026      \n",
      " Su Mo Tu We Th Fr Sa\n",
      " 31  1  2  3  4  5  6\n",
      "  7  8  9 10 11 12 13\n",
      " 14 15 16 17 18 19 20\n",
      " 21 22 23 24 25 26 27\n",
      " 28 29 30  1  2  3  4\n"
    ])
  end

  it "leaves out the headers and the surrounding days on request" do
    calendar = described_class.new(date: Date.new(2026, 8, 9), show_month_header: false, show_weekdays_header: false,
      show_surrounding: false)

    expect(screen_text(calendar, width: 21, height: 6).lines).to eq([
      "                    1\n",
      "  2  3  4  5  6  7  8\n",
      "  9 10 11 12 13 14 15\n",
      " 16 17 18 19 20 21 22\n",
      " 23 24 25 26 27 28 29\n",
      " 30 31               \n"
    ])
  end

  it "is 21 columns wide and as tall as its headers plus the month's 4 to 6 weeks" do
    heights = [Date.new(2026, 2, 10), Date.new(2026, 6, 10), Date.new(2026, 8, 10)].map { |date| described_class.new(date: date).height }

    expect(heights).to eq([6, 7, 8])
    expect(described_class.new(date: Date.new(2026, 8, 10), show_month_header: false).height).to eq(7)
    expect(described_class.new(date: Date.new(2026, 2, 10), show_month_header: false, show_weekdays_header: false).height).to eq(4)
    expect(june.width).to eq(21)
    expect(screen_text(june, width: 30, height: 7).lines[1].rstrip.length).to eq(21)
  end

  it "uses ratatui's proleptic Gregorian weekdays before 1582 too" do
    calendar = described_class.new(date: Date.new(1500, 3, 10), show_surrounding: false)

    expect(screen_text(calendar, width: 21, height: calendar.height).lines[2]).to eq("              1  2  3\n")
    expect(calendar.handle_mouse(click_at(13, 2))).to eq(result.selected(Date.new(1500, 3, 1, Date::GREGORIAN)))
  end

  it "moves Julian dates and events onto the grid's calendar, where 1500 has no February 29" do
    calendar = described_class.new(date: Date.new(1500, 2, 15), events: {Date.new(1500, 2, 29) => {fg: :red}})
    2.times { calendar.handle_key(key_event("down")) }

    expect(calendar.date).to eq(Date.new(1500, 2, 29)).and eq(Date.new(1500, 3, 10, Date::GREGORIAN))
    x, y = marked_cells(calendar).first
    expect(screen_text(calendar, width: 21, height: calendar.height).lines[y][x, 2]).to eq("10")
    expect(cell_at(calendar, x, y).fg).to eq(:red)
  end

  it "stays within February -9999 to November 9999: ratatui's grid panics beyond" do
    last = described_class.new(date: Date.new(9999, 11, 30))
    first = described_class.new(date: Date.new(-9999, 2, 1, Date::GREGORIAN))

    expect(described_class.new(date: Date.new(9999, 12, 25)).date).to eq(Date.new(9999, 11, 30))
    expect(%w[right down page_down end].map { |key| last.handle_key(key_event(key)) }).to all(eq(result.handled))
    expect(%w[left up page_up home].map { |key| first.handle_key(key_event(key)) }).to all(eq(result.handled))
    expect(screen_text(last, width: 21, height: last.height).lines[6]).to eq(" 28 29 30  1  2  3  4\n")
    expect(last.handle_mouse(click_at(11, 6))).to be_nil # December 1, 9999
    expect(screen_text(first, width: 21, height: first.height)).to include("February -9999")
  end

  describe "keys" do
    it "moves a day with left/right and h/l, a week with up/down and k/j → changed(date)" do
      expect(june.handle_key(key_event("right"))).to eq(result.changed(Date.new(2026, 6, 16)))
      expect(june.handle_key(key_event("l"))).to eq(result.changed(Date.new(2026, 6, 17)))
      expect(june.handle_key(key_event("left"))).to eq(result.changed(Date.new(2026, 6, 16)))
      expect(june.handle_key(key_event("h"))).to eq(result.changed(Date.new(2026, 6, 15)))
      expect(june.handle_key(key_event("down"))).to eq(result.changed(Date.new(2026, 6, 22)))
      expect(june.handle_key(key_event("j"))).to eq(result.changed(Date.new(2026, 6, 29)))
      expect(june.handle_key(key_event("j"))).to eq(result.changed(Date.new(2026, 7, 6)))
      expect(june.handle_key(key_event("up"))).to eq(result.changed(Date.new(2026, 6, 29)))
      expect(june.handle_key(key_event("k"))).to eq(result.changed(Date.new(2026, 6, 22)))
      expect(june.date).to eq(Date.new(2026, 6, 22))
    end

    it "pages by month, clamping the day to the month's length" do
      calendar = described_class.new(date: Date.new(2026, 1, 31))

      expect(calendar.handle_key(key_event("page_down"))).to eq(result.changed(Date.new(2026, 2, 28)))
      expect(calendar.handle_key(key_event("page_up"))).to eq(result.changed(Date.new(2026, 1, 28)))
      expect(calendar.handle_key(key_event("page_up"))).to eq(result.changed(Date.new(2025, 12, 28)))

      leap = described_class.new(date: Date.new(2024, 3, 31))
      expect(leap.handle_key(key_event("page_up"))).to eq(result.changed(Date.new(2024, 2, 29)))
    end

    it "goes to the first and last day of the month with home/end, handled when already there" do
      expect(june.handle_key(key_event("end"))).to eq(result.changed(Date.new(2026, 6, 30)))
      expect(june.handle_key(key_event("end"))).to eq(result.handled)
      expect(june.handle_key(key_event("home"))).to eq(result.changed(Date.new(2026, 6, 1)))
      expect(june.handle_key(key_event("home"))).to eq(result.handled)
    end

    it "jumps to today with t" do
      calendar = described_class.new(date: Date.new(2000, 1, 1))

      expect(calendar.handle_key(key_event("t"))).to eq(result.changed(Date.today))
      expect(calendar.handle_key(key_event("t"))).to eq(result.handled)
      expect(described_class.new.date).to eq(Date.today)
    end

    it "selects the date with enter or space and leaves other keys alone" do
      expect(june.handle_key(key_event("enter"))).to eq(result.selected(Date.new(2026, 6, 15)))
      expect(june.handle_key(key_event("space"))).to eq(result.selected(Date.new(2026, 6, 15)))
      expect(%w[x T tab escape].map { |key| june.handle_key(key_event(key)) }).to all(be_nil)
      expect(june.date).to eq(Date.new(2026, 6, 15))
    end
  end

  describe "mouse" do
    # June 2026 starts on a Monday, February and March 2026 on a Sunday,
    # August 2026 on a Saturday (six week rows).
    [[2026, 6, [1, 17, 30]], [2026, 2, [1, 14, 28]], [2026, 3, [1, 18, 31]], [2026, 8, [1, 31]]].each do |year, month, days|
      days.each do |day|
        date = Date.new(year, month, day)

        it "picks #{date} by clicking either cell the grid draws it on, and nothing on the gutter before it" do
          drawn = marked_cells(described_class.new(date: date))
          x, y = drawn.first
          other_day = Date.new(year, month, (day == 15) ? 16 : 15)

          expect(drawn).to eq([[x, y], [x + 1, y]])
          expect(screen_text(described_class.new(date: other_day), width: 21, height: 8).lines[y][x, 2]).to eq(format("%2d", day))
          expect(described_class.new(date: other_day).handle_mouse(click_at(x - 1, y))).to be_nil
          drawn.each do |cx, cy|
            calendar = described_class.new(date: other_day)

            expect(calendar.handle_mouse(click_at(cx, cy))).to eq(result.selected(date))
            expect(calendar.date).to eq(date)
          end
        end
      end
    end

    it "picks a surrounding day in its own month" do
      rows = screen_text(june, width: 21, height: 7).lines
      may = described_class.new(date: Date.new(2026, 6, 15))
      july = described_class.new(date: Date.new(2026, 6, 15))

      expect(may.handle_mouse(click_at(rows[2].index("31"), 2))).to eq(result.selected(Date.new(2026, 5, 31)))
      expect(july.handle_mouse(click_at(rows[6].rindex("4"), 6))).to eq(result.selected(Date.new(2026, 7, 4)))
      expect(screen_text(july, width: 21, height: july.height)).to include("July 2026")
    end

    {right: 2, middle: 1}.each do |name, button|
      it "ignores a #{name} click" do
        expect(june.handle_mouse(click_at(1, 4).with(button: button))).to be_nil # Sunday 14
        expect(june.date).to eq(Date.new(2026, 6, 15))
      end
    end

    it "ignores headers, blanks, gutters, cells past the grid and non-clicks" do
      hidden = described_class.new(date: Date.new(2026, 6, 15), show_surrounding: false)
      press = ->(x, y) { june.handle_mouse(click_at(x, y)) }

      expect([press.call(10, 0), press.call(1, 1), press.call(4, 1)]).to all(be_nil) # month and weekday headers
      expect([press.call(0, 2), press.call(3, 4), press.call(21, 3), press.call(4, 7)]).to all(be_nil)
      expect([press.call(22, 4), press.call(23, 4)]).to all(be_nil) # right of Saturday 20, not Sunday 21
      expect(hidden.handle_mouse(click_at(1, 2))).to be_nil # May 31, not drawn
      expect(hidden.handle_mouse(click_at(13, 6))).to be_nil # July 2, not drawn
      expect(june.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 4, y: 4, motion: true))).to be_nil
      expect(june.handle_mouse(Charming::Events::MouseEvent.new(button: 3, x: 4, y: 4, release: true))).to be_nil
      expect(june.handle_mouse(Charming::Events::MouseEvent.new(button: 65, x: 4, y: 4))).to be_nil
      expect(june.date).to eq(Date.new(2026, 6, 15))
    end

    it "hits the first week on the top row without headers" do
      calendar = described_class.new(date: Date.new(2026, 6, 10), show_month_header: false, show_weekdays_header: false)
      expect(marked_cells(calendar).map(&:last)).to eq([1, 1])
      expect(calendar.handle_mouse(click_at(4, 0))).to eq(result.selected(Date.new(2026, 6, 1)))
    end
  end

  it "draws nothing in a pane shorter than its month, where ratatui would paint weeks below the pane" do
    text = draw_text(width: 21, height: 10) { |frame, _| june.draw(frame, RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 21, height: 6)) }

    expect(text.strip).to be_empty
    expect(june.handle_mouse(click_at(4, 4))).to be_nil

    screen_text(june, width: 21, height: 7)
    expect(june.handle_mouse(click_at(4, 4))).to eq(result.selected(Date.new(2026, 6, 15)))
  end

  it "draws on tiny areas without raising" do
    expect(screen_text(june, width: 0, height: 0)).to eq("")
    expect(screen_text(june, width: 1, height: 1)).to eq(" \n")
    expect(screen_text(june, width: 1, height: 7).lines.first).to eq(" \n")
  end

  it "refreshes with date= and events=" do
    june.date = Date.new(2026, 2, 10)
    expect(screen_text(june, width: 21, height: june.height)).to include("February 2026")
    expect(june.height).to eq(6)

    june.events = {Date.new(2026, 2, 3) => {fg: :red}}
    expect(cell_at(june, 7, 2).fg).to eq(:red)
  end

  describe "styling" do
    it "marks the chosen day reversed, with the focus style while focused" do
      expect(marked_cells(june)).to eq([[4, 4], [5, 4]])
      expect(cell_at(june, 7, 4).modifiers).not_to include(:reversed)

      june.focused = true
      expect(cell_at(june, 4, 4)).to have_attributes(fg: :yellow, modifiers: include(:bold))
      expect(marked_cells(june)).to be_empty
    end

    it "keeps event styles and lays the mark over the chosen day's event" do
      june.events = {Date.new(2026, 6, 15) => {fg: :red}, Date.new(2026, 6, 3) => RatatuiRuby::Style::Style.new(fg: :green, modifiers: [:underlined])}

      expect(cell_at(june, 4, 4)).to have_attributes(fg: :red, modifiers: include(:reversed))
      expect(cell_at(june, 11, 2)).to have_attributes(symbol: "3", fg: :green, modifiers: [:underlined])

      june.focused = true
      expect(cell_at(june, 4, 4)).to have_attributes(fg: :yellow, modifiers: include(:bold))
    end

    it "leaves the month header unstyled and mutes weekdays and surrounding days without a theme" do
      expect(cell_at(june, 6, 0)).to have_attributes(symbol: "J", fg: nil)
      expect(cell_at(june, 1, 1)).to have_attributes(symbol: "S", fg: :dark_gray)
      expect(cell_at(june, 2, 2)).to have_attributes(symbol: "1", fg: :dark_gray) # May 31
      expect(cell_at(june, 5, 2)).to have_attributes(symbol: "1", fg: nil) # June 1
    end

    it "paints title, muted, selected and focus from the theme" do
      themed = described_class.new(date: Date.new(2026, 6, 15), theme: nord)
      title = Ratacharm::Theme.style(nord, :title)
      selected = Ratacharm::Theme.style(nord, :selected)

      expect(cell_at(themed, 6, 0)).to have_attributes(symbol: "J", fg: title.fg, modifiers: include(:bold))
      expect(cell_at(themed, 0, 0).fg).to eq(title.fg) # the header row is styled edge to edge, as ratatui does
      expect(cell_at(themed, 1, 1).fg).to eq(Ratacharm::Theme.style(nord, :muted).fg)
      expect(cell_at(themed, 4, 4)).to have_attributes(fg: selected.fg, bg: selected.bg)

      themed.focused = true
      expect(cell_at(themed, 4, 4).fg).to eq(title.fg)
    end
  end

  describe "end to end" do
    let(:app) { CalendarSpecApp::Application.new }

    it "moves with keys and picks with enter" do
      frames = run_app(app, keystroke("right"), keystroke("down"), keystroke("enter"), width: 30, height: 9)

      expect(frames.last).to include("picked=2026-06-23")
    end

    it "picks the day under a click" do
      rows = run_app(app, width: 30, height: 9).first.lines
      y = rows.index { |row| row.include?("25") }
      frames = run_app(app, click(rows[y].index("25"), y), release(rows[y].index("25"), y), width: 30, height: 9)

      expect(frames.last).to include("picked=2026-06-25")
    end
  end
end
