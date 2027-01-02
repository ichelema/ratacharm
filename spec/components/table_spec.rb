# frozen_string_literal: true

require "spec_helper"

# A table pane under a line that logs the last pick.
module TableSpecApp
  Rect = RatatuiRuby::Layout::Rect

  class ShowView < Ratacharm::View
    def panes(area) = {table: Rect.new(x: 0, y: 1, width: area.width, height: area.height - 1)}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "picked=#{picked}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      table.draw(frame, panes(area)[:table])
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    on_select :table, :pick
    slot(:table) { Ratacharm::Components::Table.new(rows: [["b", 2], ["c", 3], ["a", 1]], header: ["name", "n"]) }

    def show = draw(ShowView.new(table: table, picked: @picked || "-"))

    def pick(row) = (@picked = row.first) && show
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::Table do
  let(:result) { Charming::Components::Result }
  let(:table) { described_class.new(rows: [["a", 1], ["b", 2], ["c", 3]], header: ["n", "v"]) }

  def key(name) = Charming::Events::KeyEvent.new(key: name)

  def click_at(y, x: 0) = Charming::Events::MouseEvent.new(button: 0, x: x, y: y)

  def wheel(button) = Charming::Events::MouseEvent.new(button: button, x: 0, y: 0)

  def numbered(count) = (1..count).map { |i| ["row #{i}"] }

  def lines(component, width:, height:) = screen_text(component, width: width, height: height).lines.map(&:rstrip)

  # Rows of these heights, each line of a row with the row's name: r0, r1...
  def stack(*heights, **margins)
    heights.each_with_index.map do |height, i|
      RatatuiRuby::Widgets::Row.new(cells: [(["r#{i}"] * height).join("\n")], height: height, **margins)
    end
  end

  # The names of a stack on the screen, top to bottom.
  def names(component, height:) = lines(component, width: 8, height: height).map { |line| line[/r\d+/] }

  # The indices of a stack's rows on the screen with all their lines.
  def whole(component, height:)
    drawn = names(component, height: height).tally
    component.rows.each_index.select { |i| drawn["r#{i}"] == component.rows[i].height }
  end

  def press(component, *keys, height:)
    keys.map do |name|
      component.handle_key(key(name))
      names(component, height: height)
      component.selected_index
    end
  end

  it "paints the selected row with the theme's :selected, and the focus style while focused" do
    nord = Charming::UI::Theme.load_builtin("nord")
    cell = -> {
      headless(10, 4) {
        Ratacharm::Renderer.new.render(table)
        RatatuiRuby.get_cell_at(4, 1)
      }
    }
    expect(cell.call.bg).to be_nil

    table.app_theme = nord
    expect(cell.call.bg).to eq(Ratacharm::Theme.style(nord, :selected).bg)
    table.focused = true
    expect(cell.call.fg).to eq(Ratacharm::Theme.style(nord, :title).fg)
  end

  it "navigates with clamping and selects on enter" do
    table.handle_key(key(:down))
    5.times { table.handle_key(key(:j)) }
    expect(table.selected_index).to eq(2)

    expect(table.handle_key(key(:enter))).to eq(result.selected(["c", 3]))
    expect(table.handle_key(key(:up))).to eq(result.handled)
    expect(table.selected_index).to eq(1)
    2.times { table.handle_key(key(:k)) }
    expect(table.selected_index).to eq(0)
  end

  it "turns the j/k keys off with Charming's keymap: nil" do
    arrows = described_class.new(rows: [["a"], ["b"]], keymap: nil)

    expect([arrows.handle_key(key(:j)), arrows.handle_key(key(:k))]).to eq([nil, nil])
    expect(arrows.handle_key(key(:down))).to eq(result.handled)
    expect(arrows.selected_row).to eq(["b"])
  end

  it "maps clicks past the header onto rows, not the blank lines under the last one" do
    expect(table.handle_mouse(click_at(2))).to eq(result.handled)
    expect(table.selected_row).to eq(["b", 2])

    expect(table.handle_mouse(click_at(0))).to be_nil # header row
    screen_text(table, width: 10, height: 6)
    expect(table.handle_mouse(click_at(4))).to be_nil
    expect(table.selected_row).to eq(["b", 2])
  end

  it "pages by the rows under the header and jumps home/end" do
    long = described_class.new(rows: numbered(30), header: ["h"])
    screen_text(long, width: 10, height: 6) # the header and 5 rows

    long.handle_key(key(:page_down))
    expect(long.selected_index).to eq(5)
    long.handle_key(key(:end))
    expect(long.selected_index).to eq(29)
    long.handle_key(key(:page_up))
    expect(long.selected_index).to eq(24)
    expect(long.handle_key(key(:home))).to eq(result.handled)
    expect(long.selected_index).to eq(0)
  end

  it "keeps the window when the rows exactly fill the pane and the cursor moves up" do
    long = described_class.new(rows: numbered(30), header: ["h"])
    long.handle_key(key(:end))
    lines(long, width: 10, height: 7) # the header and rows 25-30

    long.handle_key(key(:up))
    expect(lines(long, width: 10, height: 7)).to eq(["  h", "  row 25", "  row 26", "  row 27", "  row 28", "> row 29", "  row 30"])
  end

  it "pages, ends and rewinds in a pane taller than the screen as in a pane the screen's height" do
    walk = lambda do |pane_height|
      long = described_class.new(rows: numbered(30), header: ["h"])
      pane = RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 10, height: pane_height)
      drawn = -> { draw_text(width: 10, height: 6) { |frame, _| long.draw(frame, pane) } }
      drawn.call
      %i[page_down page_down end up up up up up up page_up].map { |name| long.handle_key(key(name)) && [long.selected_index, drawn.call] }
    end

    expect(walk.call(10)).to eq(walk.call(6))
  end

  it "pages by the rows drawn whole when they are taller than one line" do
    tall = described_class.new(
      rows: (0...30).map { |i| RatatuiRuby::Widgets::Row.new(cells: ["r#{i}"], height: 2, bottom_margin: 1) },
      header: ["name"]
    )
    screen_text(tall, width: 8, height: 9) # r0-r2 under the header; r2's margin is cut

    tall.handle_key(key(:page_down))
    expect(tall.selected_index).to eq(3) # the first row not drawn yet
    expect(lines(tall, width: 8, height: 9).grep(/r\d/)).to eq(["  r2", "> r3", "  r4"])
    tall.handle_key(key(:page_down))
    expect(tall.selected_index).to eq(6)
    tall.handle_key(key(:page_up))
    expect(tall.selected_index).to eq(3)
  end

  describe "paging over rows of mixed heights" do
    it "stops on a row the last window did not show, down and up" do
      down = described_class.new(rows: stack(1, 1, 7, 4, 1))
      expect(press(down, :down, :page_down, :page_down, height: 7)).to eq([1, 2, 3]) # r2 fills the pane

      up = described_class.new(rows: stack(4, 1, 4, 1, 1, 1, 1, 1))
      press(up, :end, :up, :up, :up, :up, height: 5) # r3-r7
      expect(press(up, :page_up, :page_up, height: 5)).to eq([1, 0]) # r0 and r1 alone leave out r2
    end

    it "shows every row that fits the pane, down to the last one and back" do
      tables = [[1, 1, 1, 5, 5, 1, 1, 1, 3, 1, 6, 2, 1, 1], [4, 1, 2, 1, 1, 1, 6, 1, 3, 3, 1, 1], [2] * 9, [1, 3, 1, 3, 1, 3, 1, 3, 1, 3]]
      pages = %i[page_down page_up]
      tables.product((3..9).to_a, [nil, 1, 3]).each do |heights, height, margin|
        mixed = described_class.new(rows: stack(*heights, bottom_margin: margin))
        pages.each do |name|
          seen = whole(mixed, height: height)
          heights.length.times do
            mixed.handle_key(key(name))
            seen |= whole(mixed, height: height)
          end

          fitting = heights.each_index.select { |i| heights[i] <= height } # a margin may stay below the pane
          expect(fitting - seen).to eq([]), "#{name} over #{heights} (margin #{margin.inspect}) in #{height} lines"
        end
      end
    end

    # ratatui counts the margin too when it scrolls down: it went past the row, on to the next one.
    it "shows the selected row when only its bottom margin does not fit" do
      rows = { # height, bottom and top margin of r1
        [3, 1, 0] => %w[r1 r1 r1], [2, 5, 0] => ["r1", "r1", nil], [2, 1, 1] => [nil, "r1", "r1"]
      }
      rows.to_a.product([%i[down], %i[page_down], %i[end up], %i[end page_up]]).each do |((height, bottom, top), shown), keys|
        spaced = described_class.new(rows: stack(2, height, 1).tap { |stack| stack[1] = stack[1].with(bottom_margin: bottom, top_margin: top) })
        names(spaced, height: 3)

        expect(press(spaced, *keys, height: 3).last).to eq(1)
        expect(names(spaced, height: 3)).to eq(shown), "#{keys} on a row of #{height} lines, margins #{top} and #{bottom}"
      end
    end

    it "counts the one row ratatui draws after a row taller than the pane" do
      tall = described_class.new(rows: stack(7, 1, 1, 1, 3, 1, 1, 1))
      press(tall, :end, :up, :up, :up, :up, height: 5) # r3-r5

      expect(press(tall, :page_up, height: 5)).to eq([1]) # on r0 the pane shows r1 alone, never r2

      near = described_class.new(rows: stack(7, 1, 1, 1, 1, 1))
      expect(press(near, :end, :up, :up, :up, :page_up, height: 3).last(2)).to eq([2, 0]) # r2-r4, then r1
    end

    it "moves by the rows drawn whole, with their bottom margin or without" do
      spaced = described_class.new(rows: stack(1, 1, 1, 1, 1, 3, 1, bottom_margin: 1))
      names(spaced, height: 5)
      expect(press(spaced, :page_down, :down, :page_up, height: 5)).to eq([3, 4, 1]) # r2-r4, then r1-r3

      full = described_class.new(rows: stack(1, 1, 1, 3, 1).tap { |rows| rows[3] = rows[3].with(bottom_margin: 1) })
      names(full, height: 3)
      expect(press(full, :page_down, height: 3)).to eq([3])
      expect(names(full, height: 3)).to eq(%w[r3 r3 r3])
    end

    it "draws the last row, its bottom margin cut, when the selection is past it" do
      short = described_class.new(rows: stack(1, 3, bottom_margin: 1))
      short.state.select(9)

      expect(names(short, height: 3)).to eq(%w[r1 r1 r1])
    end

    # ratatui adds a single row under one it scrolled down to: the others came with the next draw.
    it "fills the pane below the row it scrolls down to, with whole rows or a cut one" do
      small = described_class.new(rows: stack(4, 1, 2, 1, 1, 1))
      press(small, :down, height: 5)
      small.handle_key(key(:down))
      expect(names(small, height: 5)).to eq(%w[r1 r2 r2 r3 r4])

      cut = described_class.new(rows: stack(6, 1, 1, 7))
      names(cut, height: 6)
      cut.handle_key(key(:down))
      expect(names(cut, height: 6)).to eq(%w[r1 r2 r3 r3 r3 r3])
    end

    # A render walks every row: on a long table a second one doubles the cost of a scroll.
    it "renders twice only when rows that fit were left out" do
      renders = lambda do |heights, downs, height|
        scrolled = described_class.new(rows: stack(*heights))
        press(scrolled, *[:down] * (downs - 1), height: height)
        scrolled.handle_key(key(:down))
        count = 0
        draw_text(width: 8, height: height) do |frame, area|
          allow(frame).to(receive(:render_stateful_widget).and_wrap_original { |render, *args| (count += 1) && render.call(*args) })
          scrolled.draw(frame, area)
        end
        count
      end

      expect(renders.call([4, 1, 2, 1, 1, 1], 2, 5)).to eq(2)
      expect(renders.call([1] * 6, 1, 5)).to eq(1) # no scroll
      expect(renders.call([1] * 6, 3, 3)).to eq(1) # rows of one height
      expect(renders.call([4, 1, 3, 1, 1, 1], 2, 5)).to eq(1) # the row ratatui added fills the pane
      expect(renders.call([4, 1, 2, 1], 2, 5)).to eq(1) # the row ratatui added is the last one
    end

    # Such a row fits without its margin only: ratatui scrolls past it, then back on it.
    it "never draws a row over another when the selected one is too tall with its margin" do
      rows = stack(1, 3, 1, 1)
      rows[1] = rows[1].with(top_margin: 2)
      spaced = described_class.new(rows: rows)
      names(spaced, height: 3)
      spaced.handle_key(key(:down))

      expect(names(spaced, height: 3)).to eq(["r2", nil, nil])
    end
  end

  it "moves the selection with the wheel" do
    expect(table.handle_mouse(wheel(65))).to eq(result.handled)
    expect(table.selected_row).to eq(["b", 2])

    table.handle_mouse(wheel(64))
    expect(table.selected_row).to eq(["a", 1])
  end

  {right: 2, middle: 1}.each do |name, button|
    it "ignores a #{name} click, on a row and on the header" do
      header = lines(table, width: 10, height: 6).first

      expect(table.handle_mouse(click_at(2).with(button: button))).to be_nil
      expect(table.handle_mouse(click_at(0, x: header.index("v")).with(button: button))).to be_nil
      expect(table.selected_row).to eq(["a", 1])
      expect(lines(table, width: 10, height: 6).first).to eq(header) # no sort mark
    end
  end

  it "never selects the hidden row above the window on a header click" do
    long = described_class.new(rows: numbered(20), header: ["name"])
    13.times { long.handle_key(key(:down)) }
    screen_text(long, width: 14, height: 5) # rows 11-14 under the header

    expect(long.handle_mouse(click_at(0))).to be_nil # x 0 is the "> " column
    expect(long.selected_row).to eq(["row 14"])
  end

  it "selects the clicked row through the scroll offset" do
    long = described_class.new(rows: numbered(30), header: ["h"])
    long.handle_key(key(:end))
    screen_text(long, width: 10, height: 6) # the header and rows 26-30

    expect(long.handle_mouse(click_at(1))).to eq(result.handled) # the first row under the header
    expect(long.selected_row).to eq(["row 26"])
  end

  it "maps clicks through taller rows and a header margin" do
    tall = described_class.new(
      rows: %w[a b c].map { |name| RatatuiRuby::Widgets::Row.new(cells: [name], height: 2) },
      header: RatatuiRuby::Widgets::Row.new(cells: ["name"], bottom_margin: 1)
    )
    screen_text(tall, width: 12, height: 8)

    expect([2, 3, 4, 7].map { |y| tall.handle_mouse(click_at(y)) && tall.selected_row.cells.first }).to eq(%w[a a b c])
    expect(tall.handle_mouse(click_at(1))).to be_nil # the header's margin
    expect(tall.selected_row.cells.first).to eq("c")
  end

  describe "rows" do
    it "selects the first row when rows arrive after an empty start" do
      empty = described_class.new(rows: [], header: ["name"])
      empty.rows = [["alpha"], ["beta"]]
      expect(empty.handle_key(key(:enter))).to eq(result.selected(["alpha"]))

      empty.rows = []
      empty.rows = [["gamma"]]
      expect(empty.selected_row).to eq(["gamma"])
    end

    it "pulls a stale scroll offset back when the rows shrink" do
      long = described_class.new(rows: numbered(30), header: ["h"])
      29.times { long.handle_key(key(:down)) }
      screen_text(long, width: 8, height: 6)

      long.rows = [["x"], ["y"], ["z"]]
      expect(lines(long, width: 8, height: 6)).to eq(["  h", "  x", "  y", "> z", "", ""])
    end

    # Between rows= and the next draw the scroll offset is the old table's.
    it "moves by a page right after rows shrink the table, before a draw" do
      moved = lambda do |count, *keys|
        long = described_class.new(rows: numbered(30), header: ["h"])
        long.handle_key(key(:end))
        screen_text(long, width: 10, height: 6) # the header and rows 26-30
        long.rows = numbered(count)
        keys.each { |name| long.handle_key(key(name)) }
        long.selected_index
      end

      expect([moved.call(20, :page_up), moved.call(27, :page_up)]).to eq([14, 21])
      expect(moved.call(20, :home, :page_down)).to eq(5)
    end

    it "pages from the last row when the selection is past it" do
      few = described_class.new(rows: numbered(5))
      screen_text(few, width: 10, height: 3)
      few.state.select(19)

      expect(few.handle_key(key(:page_down))).to eq(result.handled)
      expect(few.selected_index).to eq(4)
    end

    it "draws Hash and String rows as Charming does, selecting the original row" do
      people = described_class.new(rows: [{name: "ada", age: 36}, {name: "bob", age: 7}], header: ["name", "age"])
      expect(screen_text(people, width: 20, height: 3)).to include("ada").and include("36")
      expect(people.handle_key(key(:enter))).to eq(result.selected({name: "ada", age: 36}))

      words = described_class.new(rows: %w[alpha beta])
      expect(lines(words, width: 10, height: 2)).to eq(["> alpha", "  beta"])
      expect(words.handle_key(key(:enter))).to eq(result.selected("alpha"))
    end

    it "takes Charming's selected_index: (clamped) and rows: [] default" do
      expect(described_class.new(rows: [["a"], ["b"], ["c"]], selected_index: 2).selected_row).to eq(["c"])
      expect(described_class.new(rows: [["a"]], selected_index: 9).selected_index).to eq(0)
      expect(described_class.new(header: ["name"]).rows).to eq([])
    end
  end

  # ratatui raised EncodingError (expected utf-8, got ASCII-8BIT) on such a cell.
  it "draws a header and cells read in a C locale or as bytes as UTF-8, sorts on them and selects the original row" do
    read = String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII) # File.read in a C locale
    bytes = "\xC3\xA9t\xC3\xA9".b # ENV, File.binread
    header = ["id", String.new("Caf\xC3\xA9", encoding: Encoding::US_ASCII)]
    rows = [[1, bytes], [2, read]]
    drinks = described_class.new(rows: rows, header: header)

    expect(lines(drinks, width: 20, height: 3)).to eq(["  id         Café", "> 1          été", "  2          café"])
    drinks.sort_by!("Café")
    expect(lines(drinks, width: 20, height: 3)).to eq(["  id         Café ▲", "> 2          café", "  1          été"])
    expect(drinks.selected_row).to equal(rows[1])
    drinks.toggle_sort("Café")
    expect(lines(drinks, width: 20, height: 3)).to eq(["  id         Café ▼", "> 1          été", "  2          café"])
    expect(drinks.handle_key(key(:enter)).value).to equal(rows[0])
  end

  describe "sorting" do
    let(:files) { described_class.new(rows: [["b.txt", "10"], ["a.txt", "9"], ["c.txt", "100"]], header: ["name", "size"]) }

    it "sorts by label or index, numbers numerically, and marks the header" do
      expect(files.sort_by!("size").rows.map(&:first)).to eq(%w[a.txt b.txt c.txt])
      expect(lines(files, width: 30, height: 4).first).to include("size ▲")

      files.sort_by!(0, direction: :desc)
      expect(files.rows.map(&:first)).to eq(%w[c.txt b.txt a.txt])
      expect(lines(files, width: 30, height: 4).first).to include("name ▼").and not_include("▲")
      expect { files.sort_by!("owner") }.to raise_error(ArgumentError, /unknown column/)
    end

    it "toggles the direction on the same column, ascending first" do
      files.toggle_sort("size")
      expect(files.rows.map(&:last)).to eq(%w[9 10 100])
      files.toggle_sort("size")
      expect(files.rows.map(&:last)).to eq(%w[100 10 9])
      files.toggle_sort("size")
      expect(files.rows.map(&:last)).to eq(%w[9 10 100])
      files.toggle_sort(:name)
      expect(files.rows.map(&:first)).to eq(%w[a.txt b.txt c.txt])
    end

    it "sorts decimals and negatives by value" do
      # Two orders of 1.x: cut to integers they tie, and a sort may leave ties in any order.
      [%w[1.9 1.5 1.2 10.5 9.25 -0.5], %w[1.5 1.9 1.2 10.5 9.25 -0.5]].each do |prices|
        expect(described_class.new(rows: prices.zip).sort_by!(0).rows.flatten).to eq(%w[-0.5 1.2 1.5 1.9 9.25 10.5])
      end
    end

    it "sorts styled cells by the text they show, numbers numerically, and keeps the row objects" do
      span = ->(content) { RatatuiRuby::Text::Span.new(content: content, style: {fg: :red}) }
      line = ->(*spans) { RatatuiRuby::Text::Line.new(spans: spans) }
      cell = ->(content) { RatatuiRuby::Widgets::Cell.new(content: content) }
      sizes = [[span["10"]], ["9"], [line[span["1"], "00"]], [cell[span["-1"]]]]
      names = [[span["delta"]], [line["al", span["pha"]]], ["charlie"], [cell["bravo"]], [RatatuiRuby::Widgets::Paragraph.new(text: "echo")]]

      expect(described_class.new(rows: sizes).sort_by!(0).rows).to eq(sizes.values_at(3, 1, 0, 2))
      sorted = described_class.new(rows: names).sort_by!(0, direction: :desc).rows
      expect(sorted).to eq(names.values_at(4, 0, 2, 3, 1))
      expect(sorted.first).to equal(names[4])
    end

    it "sorts a Style, a cell drawn empty in its colors, as empty text" do
      blank = RatatuiRuby::Style::Style.new(bg: :red)

      expect(described_class.new(rows: [["!"], [blank]]).sort_by!(0).rows).to eq([[blank], ["!"]])
    end

    it "finds the column of a styled header label by its text, or by the label itself" do
      name = RatatuiRuby::Text::Span.new(content: "name", style: {fg: :red})
      size = RatatuiRuby::Text::Line.new(spans: ["si", RatatuiRuby::Text::Span.new(content: "ze")])
      styled = described_class.new(rows: [["b", "10"], ["a", "9"]], header: [name, size])

      expect(styled.sort_by!("name").rows.map(&:first)).to eq(%w[a b])
      expect(styled.toggle_sort(name).rows.map(&:first)).to eq(%w[b a])
      expect(styled.sort_by!("size").rows.map(&:last)).to eq(%w[9 10])
      expect { styled.sort_by!("owner") }.to raise_error(ArgumentError, "unknown column: \"owner\" (columns: name, size)")
    end

    it "keeps the active sort when the rows are replaced" do
      files.sort_by!("name", direction: :desc)
      files.rows = [["m"], ["z"]]

      expect(files.rows).to eq([["z"], ["m"]])
    end

    it "toggles the sort of the clicked header column" do
      header = lines(files, width: 30, height: 4).first
      expect(files.handle_mouse(click_at(0, x: header.index("size") + 1))).to eq(result.handled)
      expect(files.rows.map(&:last)).to eq(%w[9 10 100])

      header = lines(files, width: 30, height: 4).first
      files.handle_mouse(click_at(0, x: header.index("size")))
      expect(files.rows.map(&:last)).to eq(%w[100 10 9])
      expect(files.handle_mouse(click_at(0, x: 1))).to be_nil # the "> " column
    end

    # Labels longer than their columns: every cell of a column shows its letter,
    # so the blank cells are the gaps between columns.
    def long_labels(count) = %w[A B C D].first(count).map { |letter| letter * 60 }

    # A click redraws the header (▲) and the order: a new table for each x.
    def expect_clicks_on_drawn_columns(widths, width)
      count = widths.to_a.empty? ? 3 : widths.length
      rows = [%w[2 1 3 2], %w[3 2 1 3], %w[1 3 2 1]].map { |row| row.first(count) }
      (0...width).each do |x|
        grid = described_class.new(rows: rows, header: long_labels(count), widths: widths)
        letter = lines(grid, width: width, height: 4).first.ljust(width)[x]
        column = "ABCD".index(letter)
        expected = column ? [result.handled, rows.sort_by { |row| row[column] }] : [nil, rows]

        expect([grid.handle_mouse(click_at(0, x: x)), grid.rows]).to eq(expected), "x #{x} of #{width}, on #{letter.inspect}, widths #{widths.inspect}"
      end
    end

    it "sorts the column drawn under the click, on every cell of the header" do
      [1, 3, 6, 7, 8, 9, 10, 13].each { |width| expect_clicks_on_drawn_columns(nil, width) }
      [7, 20].each { |width| expect_clicks_on_drawn_columns([], width) }
    end

    it "draws and sorts shares of a pane narrower than the highlight column" do
      constraint = RatatuiRuby::Layout::Constraint
      expect_clicks_on_drawn_columns([constraint.percentage(50)] * 2, 1)
      expect_clicks_on_drawn_columns([constraint.ratio(1, 2)] * 2, 1)
    end

    it "sorts the column drawn under the click with widths that do not fit the pane" do
      constraint = RatatuiRuby::Layout::Constraint
      expect_clicks_on_drawn_columns([constraint.percentage(33)] * 3, 7)
      expect_clicks_on_drawn_columns([constraint.percentage(25)] * 4, 11)
      expect_clicks_on_drawn_columns([12, 14], 6)
      expect_clicks_on_drawn_columns([constraint.max(10), constraint.min(6)], 9)
    end

    # Over these widths ratatui's solver has several answers and picks one per process.
    it "sorts the column drawn under the click where ratatui may split the pane in several ways" do
      percentage, min, max = %i[percentage min max].map { |kind| RatatuiRuby::Layout::Constraint.method(kind) }
      [
        [[percentage[60], percentage[10], 4], 44], [[percentage[40], min[6], percentage[30], min[7]], 39],
        [[percentage[30], 12, percentage[10], 11], 41], [[percentage[50], percentage[40], 12, 5], 52],
        [[min[3], min[3], 8, 4], 46], [[min[6], min[7], min[7], 5], 34], [[min[3], min[7], 4, 8], 37],
        [[max[9], max[10], 5, min[4]], 32], [[percentage[20], percentage[40], 7, 7], 26], [[percentage[10], percentage[40], 9], 15]
      ].each { |widths, width| expect_clicks_on_drawn_columns(widths, width) }
    end

    # The header of a table with a row selected, over these widths: ours and ratatui's own.
    def headers(widths, width)
      labels = long_labels(widths&.length || 3)
      own = RatatuiRuby::Widgets::Table.new(header: labels, rows: [labels], widths: widths || [], highlight_symbol: "> ", selected_row: 0)
      plain = draw_text(width: width, height: 2) { |frame, area| frame.render_widget(own, area) }.lines.first.rstrip

      [lines(described_class.new(header: labels, rows: [labels], widths: widths), width: width, height: 2).first, plain]
    end

    it "draws the columns where ratatui's own Table puts them" do
      constraint = RatatuiRuby::Layout::Constraint
      [
        nil, [constraint.percentage(50), constraint.percentage(25), constraint.percentage(25)], [constraint.percentage(20), constraint.fill(1), 6],
        [8, constraint.fill(1), 4], [constraint.ratio(1, 2), constraint.ratio(1, 4), constraint.ratio(1, 4)], [constraint.min(4), 6, 3],
        [constraint.percentage(80), constraint.length(30), constraint.ratio(1, 3)], [constraint.ratio(1, 3), constraint.percentage(80), 30],
        [constraint.percentage(50), constraint.min(20), 10, constraint.ratio(1, 3)], [constraint.percentage(80), 7, constraint.ratio(1, 3)],
        [constraint.percentage(50), constraint.max(40), constraint.ratio(1, 3)], [constraint.percentage(50), constraint.fill(40), constraint.ratio(1, 3)]
      ].product([12, 25, 40, 58]).each do |widths, width|
        ours, plain = headers(widths, width)

        expect(ours).to eq(plain), "#{widths.inspect} in #{width}"
      end
    end

    # Sizes in bytes, say: ratatui reads terms of 32 bits.
    it "draws a Ratio of large terms as its share, in a pane of any width" do
      large = [[20_000_000, 60_000_000], [40_000_000, 60_000_000]].map { |terms| RatatuiRuby::Layout::Constraint.ratio(*terms) }
      limit = [1_400_000_000, 2_800_000_000].map { |part| RatatuiRuby::Layout::Constraint.ratio(part, 2**32 - 1) }

      [large, limit].product([10, 80, 200]).each do |widths, width|
        ours, plain = headers(widths, width)

        expect(ours).to eq(plain), "#{widths.inspect} in #{width}"
      end
    end

    it "draws a Ratio of terms over 32 bits as its share" do
      header = lambda do |unit|
        widths = [unit, 2 * unit].map { |part| RatatuiRuby::Layout::Constraint.ratio(part, 3 * unit) }
        lines(described_class.new(header: long_labels(2), widths: widths), width: 80, height: 1)
      end

      expect(header.call(2**40)).to eq(header.call(1))
    end

    it "draws a Percentage beside a Ratio within a cell of ratatui's own Table, in a wide pane too" do
      percentage, ratio = %i[percentage ratio].map { |kind| RatatuiRuby::Layout::Constraint.method(kind) }
      [
        *[12, 25, 40, 58].map { |width| [[ratio[1, 3], percentage[50]], width] },
        [[percentage[30], percentage[33], ratio[1, 3]], 152], [[percentage[30], percentage[10], percentage[30], ratio[1, 6]], 247],
        [[ratio[1, 9], percentage[25], percentage[25], percentage[25]], 152]
      ].each do |widths, width|
        ours, plain = headers(widths, width).map { |header| "ABCD"[...widths.length].chars.map { |letter| header.index(letter) } }

        expect(ours.zip(plain).map { |a, b| (a - b).abs }.max).to be <= 1, "#{widths.inspect} in #{width}: #{ours} for #{plain}"
      end
    end

    it "sorts nothing on a click past the last column, where a width has no cells" do
      wide = described_class.new(rows: [["b"], ["a"]], header: ["name"], widths: [6, 6])
      screen_text(wide, width: 15, height: 3) # columns at 2-7 and 9-14

      expect([wide.handle_mouse(click_at(0, x: 9)), wide.rows]).to eq([nil, [["b"], ["a"]]])
      expect(wide.handle_mouse(click_at(0, x: 7))).to eq(result.handled)
    end

    it "sorts a column the header has no label for on a click above it" do
      wide = described_class.new(rows: [%w[a 2], %w[b 1]], header: ["name"])
      screen_text(wide, width: 15, height: 3) # columns at 2-8 and 10-14

      expect(wide.handle_mouse(click_at(0, x: 12))).to eq(result.handled)
      expect(wide.rows).to eq([%w[b 1], %w[a 2]])
    end

    it "raises on a width ratatui cannot read" do
      expect { screen_text(described_class.new(rows: [%w[a b]], widths: [-1, 5]), width: 20, height: 2) }.to raise_error(ArgumentError, /widths.*-1/)
    end

    # In a narrow pane too, where -5% is no cell, and where the others leave no room to a Ratio.
    it "raises on a negative share, in a pane of any width" do
      percentage, ratio = %i[percentage ratio].map { |kind| RatatuiRuby::Layout::Constraint.method(kind) }
      [[percentage[-5], 5], [percentage[-5], ratio[1, 3]], [ratio[-1, 3], 5], [ratio[-1, 3], 90], [ratio[-1, -3], 5]].product([2, 8, 80]).each do |widths, width|
        negative = described_class.new(rows: [%w[a b]], widths: widths)

        expect { screen_text(negative, width: width, height: 1) }.to raise_error(ArgumentError, /invalid widths/), "#{widths.inspect} in #{width}"
      end
    end

    it "sorts the drawn column when the app left a selection on a table without rows" do
      empty = described_class.new(header: %w[AAAAAA BBBBBB])
      empty.state.select(0)
      header = lines(empty, width: 13, height: 2).first

      expect(header).to eq("AAAAAA BBBBBB")
      expect([0, 5, 6, 12].map { |x| empty.handle_mouse(click_at(0, x: x)) }).to eq([result.handled, result.handled, nil, result.handled])
    end

    it "sorts from the first cell of a header without rows, which has no \"> \" column" do
      empty = described_class.new(header: ["name"])

      expect(lines(empty, width: 8, height: 2).first).to eq("name")
      expect(empty.handle_mouse(click_at(0))).to eq(result.handled)
    end

    it "sorts on the header's label line, not on its blank margins" do
      spaced = described_class.new(rows: [["b"], ["a"]], header: RatatuiRuby::Widgets::Row.new(cells: ["name"], top_margin: 1, bottom_margin: 1))
      screen_text(spaced, width: 12, height: 6) # blank, "  name", blank, then the rows

      expect([0, 2].map { |y| spaced.handle_mouse(click_at(y, x: 3)) }).to eq([nil, nil])
      expect(spaced.rows).to eq([["b"], ["a"]])
      expect(spaced.handle_mouse(click_at(1, x: 3))).to eq(result.handled)
      expect(spaced.rows).to eq([["a"], ["b"]])
    end
  end

  it "never raises on tiny areas, scrolled and sorted" do
    long = described_class.new(rows: numbered(30), header: ["h"])
    20.times { long.handle_key(key(:down)) }
    long.sort_by!(0, direction: :desc)

    [[0, 0], [1, 1], [3, 1]].each do |width, height|
      area = RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: width, height: height)
      expect { draw_text(width: 4, height: 2) { |frame, _| long.draw(frame, area) } }.not_to raise_error
      expect { long.handle_mouse(click_at(0)) }.not_to raise_error
    end
  end

  describe "end to end" do
    it "scrolls with the wheel, sorts on a header click and picks with enter" do
      frames = run_app(TableSpecApp::Application.new, scroll(1, 3), click(3, 1), keystroke("enter"), width: 20, height: 6)

      expect(frames.last).to include("picked=b").and include("name ▲")
    end
  end
end
