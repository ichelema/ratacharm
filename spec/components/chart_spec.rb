# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/chart"

# A Chart under a log line; on_select logs the picked point.
module ChartSpecApp
  Rect = RatatuiRuby::Layout::Rect

  class ShowView < Ratacharm::View
    def panes(area) = {trend: Rect.new(x: 0, y: 1, width: area.width, height: area.height - 1)}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      trend.draw(frame, panes(area)[:trend])
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    on_select :trend, :picked
    slot(:trend) { Ratacharm::Components::Chart.new(series: [0, 1, 4, 9], kind: :scatter, marker: :block) }

    def show = draw(ShowView.new(trend: trend, log: @log))

    def picked((x, y)) = (@log = "#{x}:#{y}") && show
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::Chart do
  let(:result) { Charming::Components::Result }
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }
  let(:squares) { (0..9).map { |index| index * index } }

  def rows(text) = text.lines.map(&:chomp)

  def key(name) = Charming::Events::KeyEvent.new(key: name)

  def pane_click(x, y, **flags) = Charming::Events::MouseEvent.new(button: 0, x: x, y: y, **flags)

  # Draws *component* and yields RatatuiRuby.get_cell_at for inspection.
  def cells(component, width:, height:)
    headless(width, height) do
      Ratacharm::Renderer.new.render(component)
      yield ->(x, y) { RatatuiRuby.get_cell_at(x, y) }
    end
  end

  describe "data" do
    it "plots a series against its indices with the cursor on the first point" do
      chart = described_class.new(series: [5, 7])

      expect(chart.datasets).to eq([{data: [[0, 5], [1, 7]]}])
      expect([chart.cursor, chart.cursor_point]).to eq([0, [0, 5]])
    end

    it "keeps the cursor on an existing point of the first dataset when the data changes" do
      chart = described_class.new(datasets: [{data: [[1, 2], [3, 4], [5, 6]]}, {data: [[0, 0]]}])
      chart.handle_key(key(:end))
      expect(chart.cursor_point).to eq([5, 6])

      chart.series = [8, 9]
      expect(chart.cursor_point).to eq([1, 9])

      chart.datasets = []
      expect([chart.cursor, chart.cursor_point]).to eq([nil, nil])

      chart.series = [3]
      expect(chart.cursor_point).to eq([0, 3])
      expect(described_class.new.datasets).to eq([])
    end

    # They broke the bounds and the cursor (raising in draw), and ratatui
    # plotted NaN in the top row.
    it "leaves NaN and infinite samples out, keeping the indices of the others" do
      chart = described_class.new(series: [1, Float::NAN, 3, Float::INFINITY, 2], kind: :scatter, marker: :dot)

      expect(chart.datasets).to eq([{data: [[0, 1], [2, 3], [4, 2]]}])
      expect(chart.handle_key(key(:right))).to eq(result.changed([2, 3]))
      expect(rows(screen_text(chart, width: 12, height: 5))).to eq(["        2, 3", "3│     •    ", "1│•        •", " └──────────", " 0         4"])
    end

    # ratatui's canvas math overflows on them and its draw never returns (the
    # data check comes first so the old behavior fails instead of hanging).
    it "leaves out samples of 1e300 or more, which ratatui cannot plot" do
      chart = described_class.new(series: [1, 1e307, 3, -1e307])
      far = described_class.new(datasets: [{data: [[1e307, 1], [0, 2]]}])

      expect([chart.datasets, far.datasets]).to eq([[{data: [[0, 1], [2, 3]]}], [{data: [[0, 2]]}]])
      expect(rows(screen_text(chart, width: 30, height: 8)).first).to eq("                          0, 1")
    end

    # 10**300 is under 1e300 as an Integer, not as the Float ratatui gets.
    it "reads the samples as Floats at the threshold" do
      expect(described_class.new(series: [9.9e299, 1e300, 10**300, -1e300, 2]).datasets).to eq([{data: [[0, 9.9e299], [4, 2]]}])
    end
  end

  describe "keys" do
    let(:chart) { described_class.new(series: [3, 1, 4]) }

    it "moves the cursor with left/right and h/l, clamped at both ends" do
      expect(chart.handle_key(key(:right))).to eq(result.changed([1, 1]))
      expect(chart.handle_key(key(:l))).to eq(result.changed([2, 4]))
      expect(chart.handle_key(key(:l))).to eq(result.changed([2, 4]))
      expect(chart.handle_key(key(:h))).to eq(result.changed([1, 1]))
      expect(chart.handle_key(key(:left))).to eq(result.changed([0, 3]))
      expect(chart.handle_key(key(:left))).to eq(result.changed([0, 3]))
    end

    it "jumps to the ends with home/end and selects the point under the cursor with enter" do
      expect(chart.handle_key(key(:end))).to eq(result.changed([2, 4]))
      expect(chart.handle_key(key(:enter))).to eq(result.selected([2, 4]))
      expect(chart.handle_key(key(:home))).to eq(result.changed([0, 3]))
    end

    it "leaves unused keys and every key without points unhandled" do
      expect(chart.handle_key(key(:up))).to be_nil
      expect(chart.handle_key(key(:space))).to be_nil

      empty = described_class.new(series: [])
      expect(%i[left right h l home end enter].map { |name| empty.handle_key(key(name)) }).to all(be_nil)
    end
  end

  describe "drawing" do
    it "draws the readout row, the y labels and axis, the plot, the x axis and labels" do
      expect(rows(screen_text(described_class.new(series: [0, 1, 4, 9]), width: 12, height: 6))).to eq([
        "        0, 0",
        "9│        ⡠⠊",
        " │     ⢀⡠⠊  ",
        "0│⣀⣀⠤⠔⠊⠁    ",
        " └──────────",
        " 0         3"
      ])
    end

    it "stands bars on the axis, with a zero line when the data goes negative" do
      expect(rows(screen_text(described_class.new(series: [3, 1, 4], kind: :bar, marker: :block), width: 12, height: 6))).to eq([
        "        0, 3",
        "4│         █",
        " │█        █",
        "0│█    █   █",
        " └──────────",
        " 0         2"
      ])
      expect(rows(screen_text(described_class.new(series: [2, -1, 2], kind: :bar), width: 12, height: 6))).to eq([
        "        0, 2",
        "2 │⡇       ⢸",
        "  │⣇⣀⣀⣀⣀⣀⣀⣀⣸",
        "-1│    ⢸    ",
        "  └─────────",
        "  0        2"
      ])
    end

    # The base under the axis was the axis itself as a Float: a line joined the bars.
    it "stands bars alone on an axis that starts past 2**53" do
      chart = described_class.new(series: [3e17, 2e17, 4e17], kind: :bar, marker: :block, y_bounds: [1e17, 4e17])

      expect(rows(screen_text(chart, width: 30, height: 7)).slice(1..4)).to eq([
        "4.0e+17│                     █",
        "       │█                    █",
        "       │█          █         █",
        "1.0e+17│█          █         █"
      ])
    end

    it "stands bars on 0 beside a line too, whichever dataset comes first, and leaves the x axis alone" do
      bars = {data: [[2, 3], [3, 4]], kind: :bar}
      line = {data: [[2, 4], [3, 3]]}

      [[bars, line], [line, bars]].each do |datasets|
        drawn = rows(screen_text(described_class.new(datasets: datasets), width: 12, height: 6))

        expect(drawn.values_at(1, 3).map { |row| row[0, 2] }).to eq(["4│", "0│"])
        expect(drawn.last).to eq(" 2         3")
      end
    end

    it "draws scatter points with the given marker" do
      expect(rows(screen_text(described_class.new(series: [1, 4, 2], kind: :scatter, marker: :dot), width: 12, height: 6))).to eq([
        "        0, 1",
        "4│     •    ",
        " │         •",
        "1│•         ",
        " └──────────",
        " 0         2"
      ])
    end

    it "widens a single value and draws the axes alone without data" do
      expect(rows(screen_text(described_class.new(series: [7]), width: 12, height: 5)))
        .to eq(["        0, 7", "8│          ", "6│     ⠁    ", " └──────────", "-1         1"])
      expect(rows(screen_text(described_class.new(series: []), width: 12, height: 5)))
        .to eq(["            ", "1│          ", "0│          ", " └──────────", " 0         1"])
    end

    # From 2**53 on, value - 1 and value + 1 can be the same Float: with equal
    # bounds ratatui drew nothing and the cursor stayed out.
    [1_730_000_000_000_000_000, 2**53, -(2**53), 1e17, -1e17].each do |value|
      it "draws a lone point at x = #{value} in the middle, under the cursor" do
        chart = described_class.new(datasets: [{data: [[value, 5]]}], kind: :scatter, marker: :dot, x_labels: [])

        expect(rows(screen_text(chart, width: 13, height: 4)).drop(1)).to eq(["6│           ", " │     •     ", "4│           "])
        cells(chart, width: 13, height: 4) { |cell| expect(cell.call(7, 2)).to have_attributes(symbol: "•", modifiers: include(:reversed)) }
      end
    end

    it "draws a constant series past 2**53 between two different labels" do
      drawn = [1e17, -1e17].map { |value| rows(screen_text(described_class.new(series: [value, value]), width: 30, height: 6)) }

      expect(drawn.map { |lines| lines[1..3] }).to eq([
        ["1.01e+17│                     ", "        │⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤", "9.9e+16 │                     "],
        ["-9.9e+16 │                    ", "         │⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤", "-1.01e+17│                    "]
      ])
    end

    # With all the digits of the value the labels were cut, and read as other numbers.
    it "keeps the labels around a long value past 2**53 short" do
      nanoseconds = [1_734_567_890_123_456_789, -1_734_567_890_123_456_789].map do |x|
        rows(screen_text(described_class.new(datasets: [{data: [[x, 5]]}]), width: 30, height: 5)).last.split
      end
      constant = rows(screen_text(described_class.new(series: [123_456_789_012_345_678] * 2), width: 30, height: 6))

      expect(nanoseconds).to eq([%w[1.717e+18 1.752e+18], %w[-1.752e+18 -1.717e+18]])
      expect(constant.values_at(1, 3).map { |row| row[/\A[^│ ]+/] }).to eq(%w[1.247e+17 1.222e+17])
    end

    it "widens two Integers that are the same Float like a single value" do
      chart = described_class.new(datasets: [{data: [[2**53, 1], [2**53 + 1, 2]]}], kind: :scatter, marker: :dot, x_labels: [])

      expect(rows(screen_text(chart, width: 13, height: 4)).drop(1)).to eq(["2│     •     ", " │           ", "1│     •     "])
    end

    it "widens by 1 on each side up to 2**53" do
      last_rows = [1_730_000_000, 2**53 - 1].map do |x|
        rows(screen_text(described_class.new(datasets: [{data: [[x, 5]]}]), width: 60, height: 5)).last.split
      end

      expect(last_rows).to eq([%w[1729999999 1730000001], %w[9007199254740990 9007199254740992]])
    end

    # The cursor cell came out as Infinity or NaN: FloatDomainError, or
    # ArgumentError on a NaN bound.
    describe "with a bound that is NaN, infinite or 1e300 or more in size" do
      def drawn(**bounds) = screen_text(described_class.new(series: [1, 2, 3], **bounds), width: 30, height: 8)

      [[0, 1e307], [0, 1e300], [0, 10**300], [0, Float::INFINITY], [0, Float::NAN]].each do |bounds|
        it "ends the y axis at the data and keeps its start for y_bounds #{bounds.map(&:to_f)}" do
          expect(drawn(y_bounds: bounds)).to eq(drawn(y_bounds: [0, 3]))
        end
      end

      [[-1e307, 1e307], [-1.7e308, 1.7e308], [Float::NAN, -Float::INFINITY]].each do |bounds|
        it "spans the data for x_bounds #{bounds}" do
          expect(drawn(x_bounds: bounds)).to eq(drawn)
        end
      end

      # The axis came out in reverse order, or empty with a point on its only value.
      {[5, Float::INFINITY] => [5, 6], [3, 1e307] => [3, 4], [Float::NAN, 0] => [-1, 0], [-1e307, 1] => [0, 1],
       [1e17, Float::INFINITY] => [1e17, 1.01e17], [Float::NAN, -1e17] => [-1.01e17, -1e17]}.each do |given, axis|
        it "keeps the other bound and an axis in order for #{given}, with no data past it" do
          expect([drawn(x_bounds: given), drawn(y_bounds: given)]).to eq([drawn(x_bounds: axis), drawn(y_bounds: axis)])
        end
      end

      it "takes the default bound of a constant series, widened already" do
        constant = ->(bounds) { screen_text(described_class.new(series: [5, 5], y_bounds: bounds), width: 30, height: 8) }

        expect(constant.call([5.5, Float::INFINITY])).to eq(constant.call([5.5, 6]))
      end

      it "highlights the cursor and takes clicks" do
        chart = described_class.new(series: [1, 2, 3], kind: :scatter, marker: :dot, x_bounds: [-1e307, 1e307], y_bounds: [0, 1e307])

        cells(chart, width: 12, height: 6) { |cell| expect(cell.call(2, 2)).to have_attributes(symbol: "•", modifiers: include(:reversed)) }
        expect(chart.handle_mouse(pane_click(11, 1))).to eq(result.selected([2, 3]))
      end

      it "keeps bounds under 1e300" do
        expect(drawn(y_bounds: [-9.9e299, 9.9e299]).lines.values_at(1, 5).map { |row| row[/\A[^│ ]+/] }).to eq(["9.9e+299", "-9.9e+299"])
      end
    end

    it "takes bounds, labels and titles, formatting numbers compactly" do
      chart = described_class.new(series: [1, 2], x_bounds: [0, 4], y_bounds: [0, 10], x_labels: %w[a b c],
        y_labels: %w[lo hi], x_title: "t", y_title: "v")

      expect(rows(screen_text(chart, width: 16, height: 7))).to eq([
        "            0, 1",
        "hi│v            ",
        "  │             ",
        "  │             ",
        "lo│⠤⠒⠊⠁        t",
        "  └─────────────",
        "  a      b     c"
      ])
      expect(rows(screen_text(described_class.new(series: [0.5, 2.25]), width: 16, height: 5)).values_at(0, 1, 2))
        .to eq(["          0, 0.5", "2.25│     ⢀⣀⠤⠔⠒⠉", "0.5 │⣀⠤⠔⠒⠉⠁     "])
    end

    it "formats whole floats without decimals, on the axis and in the readout" do
      drawn = rows(screen_text(described_class.new(series: [2.0, 3.0]), width: 12, height: 6))

      expect(drawn.first).to eq("        0, 2")
      expect(drawn.values_at(1, 3).map { |row| row[0, 2] }).to eq(["3│", "2│"])
    end

    # Rounded to two decimals they read "0", or "-0".
    it "shows values under 1 with four significant digits, on the axis and in the readout" do
      chart = described_class.new(series: [0.0012, 0.0034, 0.0021])
      chart.handle_key(key(:right))
      drawn = rows(screen_text(chart, width: 30, height: 6))

      expect(drawn.first).to end_with(" 1, 0.0034")
      expect(drawn.values_at(1, 3).map { |row| row[/\A[^│]+/] }).to eq(["0.0034", "0.0012"])
    end

    it "never shows a negative zero" do
      drawn = [[-0.004, 0.003], [-0.0, 1]].map { |series| rows(screen_text(described_class.new(series: series), width: 30, height: 6)) }

      expect(drawn.map(&:first)).to match([end_with(" 0, -0.004"), end_with(" 0, 0")])
      expect(drawn.map { |lines| lines.values_at(1, 3).map { |row| row[/\A[^│ ]+/] } }).to eq([["0.003", "-0.004"], ["1", "0"]])
    end

    it "keeps two decimals from 1 on" do
      readouts = [0.9995, 0.12346, 1.23456, -1.23456, -0.9995, 0.00001234].map do |value|
        rows(screen_text(described_class.new(series: [value]), width: 30, height: 6)).first[/0, (.*)/, 1]
      end

      expect(readouts).to eq(%w[0.9995 0.1235 1.23 -1.23 -0.9995 1.234e-05])
    end

    # The cursor cell divided by the width of the range: FloatDomainError.
    it "draws with equal bounds on either axis, the [min, max] of a constant series" do
      flat = described_class.new(series: [2, 2], y_bounds: [2, 2])
      narrow = described_class.new(series: [2, 3], x_bounds: [0, 0])

      expect([flat, narrow].map { |chart| rows(screen_text(chart, width: 12, height: 6)).first }).to eq(["        0, 2"] * 2)
    end

    # ratatui raised EncodingError on such titles, labels and dataset names.
    it "draws titles, labels and dataset names read in a C locale or as bytes as UTF-8" do
      read = String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII) # File.read in a C locale
      bytes = "caf\xC3\xA9".b # ENV, File.binread

      [read, bytes].each do |text|
        chart = described_class.new(datasets: [{name: text, data: [[0, 1], [1, 2]]}], x_bounds: [0, 1], y_bounds: [0, 2],
          x_title: text, y_title: text, x_labels: [text, text], y_labels: [text, text])

        expect(rows(screen_text(chart, width: 16, height: 6))).to eq([
          "            0, 1",
          "café│café⢀⣀⡠⠤⠒⠒⠉",
          "    │⠤⠒⠒⠉⠁      ",
          "café│       café",
          "    └───────────",
          " café       café"
        ])
      end
    end

    # ratatui cuts the end of a line that does not fit: "1700000060, 12" read as y = 12.
    it "cuts a readout wider than the pane at its start, behind an ellipsis" do
      chart = described_class.new(datasets: [{data: [[1700000000, 98.25], [1700000060, 1234.5]]}])
      chart.handle_key(key(:end))

      expect(rows(screen_text(chart, width: 20, height: 6)).first).to eq("  1700000060, 1234.5")
      expect(rows(screen_text(chart, width: 14, height: 6)).first).to eq("…00060, 1234.5")
    end

    it "hides the axes with empty labels and survives a single y label" do
      expect(rows(screen_text(described_class.new(series: [1, 2], x_labels: [], y_labels: []), width: 12, height: 4)))
        .to eq(["        0, 1", "        ⣀⠤⠒⠉", "    ⣀⠤⠒⠉    ", "⣀⠤⠒⠉        "])
      # RatatuiRuby 1.5.2 kills the process (a Rust panic) on one y label.
      expect(rows(screen_text(described_class.new(series: [1, 2], y_labels: ["ms"]), width: 12, height: 5))[2])
        .to eq("ms│⣀⠤⠒⠊⠁    ")
    end

    it "names datasets in ratatui's legend when it fits" do
      chart = described_class.new(datasets: [{name: "up", data: [[0, 0], [1, 1]]}, {name: "down", data: [[0, 1], [1, 0]], kind: :scatter}])

      expect(screen_text(chart, width: 30, height: 22)).to include("│up").and include("│down│")
    end

    it "draws on tiny areas without raising, hit-testing what is left of the plot" do
      chart = described_class.new(series: [0, 1, 4, 9])

      expect(screen_text(chart, width: 0, height: 0)).to eq("")
      expect(screen_text(chart, width: 1, height: 1)).to eq("…\n")
      expect(chart.handle_mouse(pane_click(0, 0))).to be_nil
      expect(screen_text(chart, width: 2, height: 2)).to eq("…0\n│⡸\n")
      expect([chart.handle_mouse(pane_click(0, 1)), chart.handle_mouse(pane_click(1, 1))]).to eq([nil, result.selected([1, 1])])
    end
  end

  describe "mouse" do
    let(:chart) { described_class.new(series: squares, kind: :scatter, marker: :block) }

    # One block per point, each in its own column: clicking a drawn block
    # must pick the point ratatui plotted there.
    it "selects the point drawn in the clicked cell" do
      screen = rows(screen_text(chart, width: 30, height: 11))
      blocks = screen.each_with_index.flat_map { |row, y| row.chars.each_index.select { |x| row[x] == "█" }.map { |x| [x, y] } }

      expect(blocks.size).to eq(10)
      picks = blocks.sort.map { |x, y| chart.handle_mouse(pane_click(x, y)) }
      expect(picks).to eq(squares.each_with_index.map { |square, index| result.selected([index, square]) })
      expect(chart.cursor_point).to eq([9, 81])
    end

    # ratatui rounds x * (columns - 1) / span to a column, so plain cell
    # centers drift from the columns it plots in: the click picked [2, 3].
    it "selects the point drawn in the clicked cell when the x values are uneven" do
      uneven = described_class.new(datasets: [{data: [[0, 2], [2, 3], [14, 2]], kind: :scatter, marker: :block}])

      expect(rows(screen_text(uneven, width: 8, height: 6)))
        .to eq(["    0, 2", "3│ █    ", " │      ", "2│█    █", " └──────", " 0    14"])
      expect([[2, 3], [3, 1], [7, 3]].map { |x, y| uneven.handle_mouse(pane_click(x, y)).value }).to eq([[0, 2], [2, 3], [14, 2]])
    end

    {right: 2, middle: 1}.each do |name, button|
      it "ignores a #{name} click" do
        screen_text(chart, width: 30, height: 11)
        before = chart.cursor_point

        expect(chart.handle_mouse(pane_click(10, 5).with(button: button))).to be_nil
        expect(chart.handle_mouse(pane_click(28, 5).with(button: button))).to be_nil
        expect(chart.cursor_point).to eq(before)
      end
    end

    it "takes clicks inside the axes only, by the nearest x" do
      screen = rows(screen_text(chart, width: 30, height: 11))
      axis_x = screen[1].index("│")
      axis_y = screen.index { |row| row.include?("└") }

      expect(chart.handle_mouse(pane_click(axis_x + 1, 1))).to eq(result.selected([0, 0]))
      expect(chart.handle_mouse(pane_click(29, axis_y - 1))).to eq(result.selected([9, 81]))
      expect(chart.handle_mouse(pane_click(17, 1))).to eq(result.selected([5, 25]))
      outside = [[axis_x, 1], [0, 1], [10, axis_y], [10, axis_y + 1], [10, 0], [30, 1]]
      expect(outside.map { |x, y| chart.handle_mouse(pane_click(x, y)) }).to all(be_nil)
      expect(chart.cursor_point).to eq([5, 25])
    end

    it "starts the plot after the widest y label, at most a third of the width" do
      wide = described_class.new(series: [1, 2], y_labels: ["0", "1000000"])
      expect(rows(screen_text(wide, width: 30, height: 5))[1].index("│")).to eq(7)
      expect([wide.handle_mouse(pane_click(7, 1)), wide.handle_mouse(pane_click(8, 1))]).to eq([nil, result.selected([0, 1])])

      clamped = described_class.new(series: [1, 2], y_labels: ["0", "x" * 20])
      expect(rows(screen_text(clamped, width: 30, height: 5))[1].index("│")).to eq(10)
      expect([clamped.handle_mouse(pane_click(10, 1)), clamped.handle_mouse(pane_click(11, 1))]).to eq([nil, result.selected([0, 1])])
    end

    it "ignores the wheel, drags and clicks without points" do
      screen_text(chart, width: 30, height: 11)

      expect(chart.handle_mouse(Charming::Events::MouseEvent.new(button: 65, x: 10, y: 3))).to be_nil
      expect(chart.handle_mouse(pane_click(10, 3, motion: true))).to be_nil

      empty = described_class.new(series: [])
      screen_text(empty, width: 30, height: 11)
      expect(empty.handle_mouse(pane_click(10, 3))).to be_nil
    end
  end

  describe "cursor and styling" do
    let(:chart) { described_class.new(series: squares, kind: :scatter, marker: :block) }

    # A block point paints its background in its color too: the cursor cell
    # resets it, or reversed would swap cyan for cyan.
    it "restyles the cell plotting the cursor point and the readout, reversed while unfocused" do
      chart.handle_key(key(:end))

      cells(chart, width: 30, height: 11) do |cell|
        expect(cell.call(29, 1)).to have_attributes(symbol: "█", fg: :cyan, bg: nil, modifiers: include(:reversed))
        expect(cell.call(3, 8)).to have_attributes(symbol: "█", fg: :cyan, bg: :cyan, modifiers: not_include(:reversed))
        expect((25..29).map { |x| cell.call(x, 0).modifiers }).to all(include(:reversed))
        expect(cell.call(24, 0).modifiers).not_to include(:reversed)
      end
      expect(rows(screen_text(chart, width: 30, height: 11)).first).to end_with("9, 81")
    end

    it "uses the focus style for the cursor while focused, :selected otherwise with a theme" do
      chart.focused = true
      cells(chart, width: 30, height: 11) do |cell|
        expect(cell.call(3, 8)).to have_attributes(fg: :yellow, modifiers: include(:bold))
        expect(cell.call(29, 0).fg).to eq(:yellow)
      end

      themed = described_class.new(series: squares, theme: nord)
      cells(themed, width: 30, height: 11) { |cell| expect(cell.call(3, 8).bg).to eq(Ratacharm::Theme.style(nord, :selected).bg) }
      themed.focused = true
      cells(themed, width: 30, height: 11) { |cell| expect(cell.call(3, 8).fg).to eq(Ratacharm::Theme.style(nord, :title).fg) }
    end

    it "paints data with :info unless the dataset brings a style, keeping the theme background" do
      cells(chart, width: 30, height: 11) { |cell| expect(cell.call(6, 8).fg).to eq(:cyan) }

      red = described_class.new(datasets: [{data: [[0, 0], [1, 1]], style: {fg: :red}, marker: :block, kind: :scatter}])
      cells(red, width: 12, height: 6) { |cell| expect(cell.call(11, 1).fg).to eq(:red) }

      themed = described_class.new(series: squares, theme: nord)
      cells(themed, width: 30, height: 11) do |cell|
        expect(cell.call(20, 1).bg).to eq(Ratacharm::Theme.style(nord, :text).bg)
        expect(cell.call(9, 8).fg).to eq(Ratacharm::Theme.style(nord, :info).fg)
        expect(cell.call(2, 1)).to have_attributes(symbol: "│", fg: Ratacharm::Theme.style(nord, :border).fg)
      end
    end
  end

  describe "end to end" do
    let(:app) { ChartSpecApp::Application.new }

    it "moves the cursor (repainting the readout) and selects with enter" do
      frames = run_app(app, keystroke("right"), keystroke("enter"), width: 20, height: 8)

      expect(frames[1].lines[1]).to include("1, 1")
      expect(frames.last).to include("log: 1:1")
    end

    it "selects the clicked point" do
      frames = run_app(app, click(13, 4), release(13, 4), width: 20, height: 8)

      expect(frames.last).to include("log: 2:4")
    end
  end
end
