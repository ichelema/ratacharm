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

  it "moves the selection with the wheel" do
    expect(table.handle_mouse(wheel(65))).to eq(result.handled)
    expect(table.selected_row).to eq(["b", 2])

    table.handle_mouse(wheel(64))
    expect(table.selected_row).to eq(["a", 1])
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
    # so the blank cells are the gaps between columns. A click redraws the header
    # (▲) and the order: a new table for each x.
    it "sorts the column drawn under the click, on every cell of the header" do
      rows = [%w[2 1 3], %w[3 2 1], %w[1 3 2]]
      [8, 10, 13].each do |width|
        (0...width).each do |x|
          grid = described_class.new(rows: rows, header: %w[AAAAA BBBBB CCCCC])
          letter = lines(grid, width: width, height: 4).first.ljust(width)[x]
          column = "ABC".index(letter)
          expected = column ? [result.handled, rows.sort_by { |row| row[column] }] : [nil, rows]

          expect([grid.handle_mouse(click_at(0, x: x)), grid.rows]).to eq(expected), "x #{x} of #{width}, on #{letter.inspect}"
        end
      end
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
