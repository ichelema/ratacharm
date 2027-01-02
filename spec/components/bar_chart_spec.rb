# frozen_string_literal: true

require "spec_helper"
require "open3"
require "ratacharm/components/bar_chart"

# A BarChart under a log line; on_select logs the picked bar.
module BarChartSpecApp
  Rect = RatatuiRuby::Layout::Rect

  class ShowView < Ratacharm::View
    def panes(area) = {sales: Rect.new(x: 0, y: 1, width: area.width, height: area.height - 1)}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      sales.draw(frame, panes(area)[:sales])
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    on_select :sales, :picked
    slot(:sales) { Ratacharm::Components::BarChart.new(data: {"a" => 3, "b" => 5, "c" => 8}) }

    def show = draw(ShowView.new(sales: sales, log: @log))

    def picked((label, value)) = (@log = "#{label}=#{value}") && show
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::BarChart do
  let(:result) { Charming::Components::Result }
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }
  let(:data) { {"a" => 3, "b" => 5, "c" => 8, "d" => 4, "e" => 6} }
  let(:chart) { described_class.new(data: data) }

  def rows(text) = text.lines.map(&:chomp)

  def key(name) = Charming::Events::KeyEvent.new(key: name)

  def pane_click(x, y, **flags) = Charming::Events::MouseEvent.new(button: 0, x: x, y: y, **flags)

  def cell_at(component, x, y, width: 20, height: 6)
    headless(width, height) do
      Ratacharm::Renderer.new.render(component)
      RatatuiRuby.get_cell_at(x, y)
    end
  end

  describe "data" do
    it "takes a Hash or [label, value] pairs and highlights the first bar" do
      expect(chart.data).to eq([["a", 3], ["b", 5], ["c", 8], ["d", 4], ["e", 6]])
      expect([chart.highlighted, chart.highlighted_bar]).to eq([0, ["a", 3]])

      pairs = described_class.new(data: [["x", 1], ["y", 2]])
      expect([pairs.data, pairs.highlighted_bar]).to eq([[["x", 1], ["y", 2]], ["x", 1]])
    end

    it "keeps the highlight on an existing bar when the data changes" do
      chart.handle_key(key(:end))
      chart.data = {"a" => 1, "b" => 2}
      expect(chart.highlighted_bar).to eq(["b", 2])

      chart.data = {}
      expect([chart.highlighted, chart.highlighted_bar]).to eq([nil, nil])

      chart.data = [["z", 9]]
      expect(chart.highlighted_bar).to eq(["z", 9])
    end
  end

  describe "keys" do
    it "moves the highlight with left/right and h/l, clamped at both ends" do
      expect(chart.handle_key(key(:right))).to eq(result.changed(1))
      expect(chart.handle_key(key(:l))).to eq(result.changed(2))
      expect(chart.handle_key(key(:h))).to eq(result.changed(1))
      expect(chart.handle_key(key(:left))).to eq(result.changed(0))
      expect(chart.handle_key(key(:left))).to eq(result.changed(0))
      5.times { chart.handle_key(key(:l)) }
      expect(chart.highlighted).to eq(4)
    end

    it "jumps to the ends with home/end" do
      expect(chart.handle_key(key(:end))).to eq(result.changed(4))
      expect(chart.handle_key(key(:home))).to eq(result.changed(0))
    end

    it "selects the highlighted [label, value] with enter or space" do
      chart.handle_key(key(:right))

      expect(chart.handle_key(key(:enter))).to eq(result.selected(["b", 5]))
      expect(chart.handle_key(key(:space))).to eq(result.selected(["b", 5]))
    end

    it "moves with up/down and k/j when horizontal, ignoring left/right" do
      horizontal = described_class.new(data: data, direction: :horizontal)

      expect(horizontal.handle_key(key(:down))).to eq(result.changed(1))
      expect(horizontal.handle_key(key(:j))).to eq(result.changed(2))
      expect(horizontal.handle_key(key(:k))).to eq(result.changed(1))
      expect(horizontal.handle_key(key(:up))).to eq(result.changed(0))
      expect(horizontal.handle_key(key(:right))).to be_nil
      expect(chart.handle_key(key(:down))).to be_nil
    end

    it "leaves unused keys and every key without data unhandled" do
      expect(chart.handle_key(key(:x))).to be_nil

      empty = described_class.new(data: {})
      expect(%i[left right home end enter space].map { |name| empty.handle_key(key(name)) }).to all(be_nil)
    end
  end

  describe "drawing" do
    it "draws one bar per value, scaled to the largest, values inside and labels under" do
      expect(rows(screen_text(chart, width: 20, height: 6))).to eq([
        "        ███         ",
        "    ▁▁▁ ███     ▆▆▆ ",
        "    ███ ███ ▄▄▄ ███ ",
        "▇▇▇ ███ ███ ███ ███ ",
        "█3█ █5█ █8█ █4█ █6█ ",
        " a   b   c   d   e  "
      ])
    end

    # ratatui raised EncodingError on such a label.
    it "draws labels read in a C locale or as bytes as UTF-8, and selects the original label" do
      read = String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII) # File.read in a C locale
      bytes = "\xC3\xA9t\xC3\xA9".b # ENV, File.binread
      labelled = described_class.new(data: [[read, 3], [bytes, 5]], bar_width: 4)

      expect(rows(screen_text(labelled, width: 10, height: 3)).last).to eq("café été  ")
      expect(labelled.handle_key(key(:enter)).value.first).to equal(read)
      expect(labelled.handle_key(key(:right)) && labelled.handle_key(key(:enter)).value.first).to equal(bytes)
    end

    it "draws only the bars that fit whole" do
      expect(rows(screen_text(chart, width: 10, height: 6)).last).to eq(" a   b    ")
    end

    it "draws horizontal bars with the labels on the left" do
      horizontal = described_class.new(data: data.first(3), direction: :horizontal, bar_width: 1)

      expect(rows(screen_text(horizontal, width: 12, height: 5))).to eq([
        "a 3██       ",
        "            ",
        "b 5█████    ",
        "            ",
        "c 8█████████"
      ])
    end

    it "scales to max:, truncates floats, and draws negatives as empty bars" do
      expect(rows(screen_text(described_class.new(data: [["a", 8], ["b", 4]], max: 16, bar_width: 1), width: 4, height: 5)))
        .to eq(["    ", "    ", "█   ", "8 4 ", "a b "])
      expect(rows(screen_text(described_class.new(data: [["neg", -3], ["f", 2.7]]), width: 8, height: 4)))
        .to eq(["    ███ ", "    ███ ", "    █2█ ", "neg  f  "])
    end

    it "draws NaN and infinite values as empty bars" do
      odd = described_class.new(data: [["n", Float::NAN], ["i", Float::INFINITY], ["x", 3]])

      expect(rows(screen_text(odd, width: 12, height: 3))).to eq(["        ███ ", "        █3█ ", " n   i   x  "])
    end

    it "clamps values and max: to ratatui's u64 instead of raising" do
      huge = described_class.new(data: {"a" => 5, "b" => 1e20, "c" => 10**20})

      expect(rows(screen_text(huge, width: 12, height: 2)).last).to eq(" a   b   c  ")
      expect(rows(screen_text(described_class.new(data: {"a" => 5}, max: 2**64), width: 4, height: 2)).last).to eq(" a  ")
      expect(rows(screen_text(described_class.new(data: {"a" => 5}, max: -1), width: 4, height: 2)).last).to eq(" a  ")
      expect(screen_text(described_class.new(data: {"a" => 4, "b" => 8}, max: Float::NAN), width: 8, height: 4))
        .to eq(screen_text(described_class.new(data: {"a" => 4, "b" => 8}), width: 8, height: 4)) # NaN: the largest value
    end

    it "draws on tiny areas and without data without raising" do
      expect(screen_text(chart, width: 0, height: 0)).to eq("")
      expect(screen_text(chart, width: 1, height: 1)).to eq(" \n")
      expect(screen_text(described_class.new(data: {}), width: 4, height: 2)).to eq("    \n    \n")
      expect(chart.handle_mouse(pane_click(0, 0))).to be_nil
    end
  end

  describe "mouse" do
    # The bottom bar row has a glyph (bar or value) in every bar column: the
    # clickable columns must be exactly those, each selecting the bar whose
    # label ratatui centers below it.
    it "hit-tests exactly the columns ratatui draws each bar in, label row included" do
      screen = rows(screen_text(chart, width: 20, height: 6))
      picks = (0...20).map { |x| chart.handle_mouse(pane_click(x, 0))&.value }

      expect(picks.map { |pick| !pick.nil? }).to eq(screen[4].chars.map { |char| char != " " })
      expect(picks.compact.uniq.map(&:first)).to eq(screen[5].split)
      expect(chart.handle_mouse(pane_click(9, 5))).to eq(result.selected(["c", 8]))
    end

    it "selects the first, a middle and the last bar; gaps and the space past the last bar are nil" do
      screen_text(chart, width: 20, height: 6)

      expect(chart.handle_mouse(pane_click(0, 2))).to eq(result.selected(["a", 3]))
      expect(chart.handle_mouse(pane_click(10, 2))).to eq(result.selected(["c", 8]))
      expect(chart.highlighted).to eq(2)
      expect(chart.handle_mouse(pane_click(18, 2))).to eq(result.selected(["e", 6]))
      expect([3, 7, 19].map { |x| chart.handle_mouse(pane_click(x, 2)) }).to all(be_nil)
      expect(chart.highlighted).to eq(4)
    end

    it "ignores the bar that does not fit" do
      screen_text(chart, width: 10, height: 6)

      expect(chart.handle_mouse(pane_click(5, 0))).to eq(result.selected(["b", 5]))
      expect(chart.handle_mouse(pane_click(8, 0))).to be_nil
    end

    it "hit-tests the rows of horizontal bars, label column included" do
      horizontal = described_class.new(data: data, direction: :horizontal, bar_width: 2, bar_gap: 1)
      screen = rows(screen_text(horizontal, width: 12, height: 9))
      picks = (0...9).map { |y| horizontal.handle_mouse(pane_click(0, y))&.value }

      expect(picks.map { |pick| !pick.nil? }).to eq(screen.map { |row| row.strip != "" })
      expect(picks.compact.uniq.map(&:first)).to eq(%w[a b c])
      expect(horizontal.handle_mouse(pane_click(11, 7))).to eq(result.selected(["c", 8]))
    end

    {right: 2, middle: 1}.each do |name, button|
      it "ignores a #{name} click" do
        screen_text(chart, width: 20, height: 6)
        before = chart.highlighted

        expect(chart.handle_mouse(pane_click(10, 2).with(button: button))).to be_nil
        expect(chart.highlighted).to eq(before)
      end
    end

    it "ignores the wheel, drags and releases" do
      screen_text(chart, width: 20, height: 6)
      wheel = Charming::Events::MouseEvent.new(button: 65, x: 4, y: 2)

      expect(chart.handle_mouse(wheel)).to be_nil
      expect(chart.handle_mouse(pane_click(4, 2, motion: true))).to be_nil
      expect(chart.handle_mouse(pane_click(4, 2, release: true))).to be_nil
      expect(chart.highlighted).to eq(0)
    end
  end

  describe "scrolling" do
    let(:eight) { described_class.new(data: (1..8).map { |n| ["b#{n}", n] }) }

    def labels(component, width: 12) = rows(screen_text(component, width: width, height: 5)).last.split

    it "scrolls the bars to keep the highlighted one drawn, only past the window's edges" do
      expect(labels(eight)).to eq(%w[b1 b2 b3])

      eight.handle_key(key(:end))
      expect(labels(eight)).to eq(%w[b6 b7 b8])
      expect(cell_at(eight, 8, 2, width: 12, height: 5).modifiers).to include(:reversed)

      2.times { eight.handle_key(key(:left)) }
      expect(labels(eight)).to eq(%w[b6 b7 b8])
      eight.handle_key(key(:left))
      expect(labels(eight)).to eq(%w[b5 b6 b7])
      expect(eight.handle_key(key(:enter))).to eq(result.selected(["b5", 5]))
    end

    it "hit-tests the scrolled bars" do
      eight.handle_key(key(:end))
      screen_text(eight, width: 12, height: 5)

      expect(eight.handle_mouse(pane_click(0, 0))).to eq(result.selected(["b6", 6]))
      expect(eight.handle_mouse(pane_click(10, 4))).to eq(result.selected(["b8", 8]))
      expect(eight.handle_mouse(pane_click(11, 0))).to be_nil
    end

    it "keeps the scale of every bar, and refills the window when the pane widens or the data shrinks" do
      scaled = described_class.new(data: {"a" => 8, "b" => 4, "c" => 2, "d" => 1}, bar_width: 1)
      scaled.handle_key(key(:end))
      expect(rows(screen_text(scaled, width: 3, height: 5))).to eq(["   ", "   ", "   ", "2 ▄", "c d"])

      eight.handle_key(key(:end))
      expect(labels(eight)).to eq(%w[b6 b7 b8])
      expect(labels(eight, width: 40)).to eq(%w[b1 b2 b3 b4 b5 b6 b7 b8])

      expect(labels(eight)).to eq(%w[b6 b7 b8])
      eight.data = eight.data.first(4)
      expect(labels(eight)).to eq(%w[b2 b3 b4])
    end

    # ratatui adds up the width of the bars it gets in a u16: past 65_535 the
    # sum wraps, seems to fit the pane, and ratatui panics drawing outside the
    # buffer. A panic is a fatal that kills Ruby, so the bars draw in a child.
    # Each case panics on its own without the fix: 16_390 bars at offsets 0
    # and 1 (not 16, whose 16_374 bars fit a u16), 1873 wide bars, and 32_770
    # horizontal bars.
    it "hands ratatui only the bars that fit, so thousands of bars draw without a panic" do
      script = <<~'RUBY'
        require "ratacharm"
        require "ratacharm/test_helper"
        include Ratacharm::TestHelper
        def chart(count, **sizes) = Ratacharm::Components::BarChart.new(data: (0...count).map { |n| ["b#{n}", 1] }, **sizes)
        def labels(component) = puts(screen_text(component, width: 80, height: 6).lines.last.split.join(" "))
        def right(component, times) = times.times { component.handle_key(Charming::Events::KeyEvent.new(key: :right)) }
        many = chart(16_390)
        labels(many)
        right(many, 20)
        labels(many)
        right(many, 15)
        labels(many)
        labels(chart(1873, bar_width: 30, bar_gap: 5))
        puts screen_text(chart(32_770, direction: :horizontal, bar_width: 1), width: 20, height: 6).lines.values_at(0, 2, 4).map { |row| row[0, 4] }.join(" ")
      RUBY
      output, status = Open3.popen2e(RbConfig.ruby, "-I", File.expand_path("../../lib", __dir__), "-e", script) do |_, out, child|
        Process.kill(:KILL, child.pid) unless child.join(30)
        [out.read, child.value]
      end

      expect([output, status.exitstatus]).to eq([<<~TEXT, 0])
        #{(0..19).map { |n| "b#{n}" }.join(" ")}
        #{(1..20).map { |n| "b#{n}" }.join(" ")}
        #{(16..35).map { |n| "b#{n}" }.join(" ")}
        b0 b1
        b0 1 b1 1 b2 1
      TEXT
    end

    it "sizes the label column of horizontal bars on the drawn bars only" do
      hidden = described_class.new(data: [["a", 1], ["b", 2], ["long", 3]], direction: :horizontal, bar_width: 1)

      expect(rows(screen_text(hidden, width: 12, height: 3)).values_at(0, 2).map { |row| row[0, 3] }).to eq(["a 1", "b 2"])
    end

    it "scrolls horizontal bars down" do
      rows_chart = described_class.new(data: (1..6).map { |n| ["r#{n}", n] }, direction: :horizontal, bar_width: 1)
      rows_chart.handle_key(key(:end))

      expect(rows(screen_text(rows_chart, width: 10, height: 3))).to eq(["r5 5████  ", "          ", "r6 6██████"])
      expect(rows_chart.handle_mouse(pane_click(0, 0))).to eq(result.selected(["r5", 5]))
    end
  end

  describe "styling" do
    it "paints bars with :info and the highlighted one with :selected — cyan and reversed without a theme" do
      chart.handle_key(key(:right))

      expect(cell_at(chart, 0, 4).fg).to eq(:cyan)
      expect(cell_at(chart, 4, 0).modifiers).to include(:reversed)

      themed = described_class.new(data: data, theme: nord)
      expect(cell_at(themed, 4, 4).fg).to eq(Ratacharm::Theme.style(nord, :info).fg)
      expect(cell_at(themed, 0, 4).bg).to eq(Ratacharm::Theme.style(nord, :selected).bg)
    end

    it "paints the highlighted bar with the focus style while focused" do
      chart.focused = true
      expect(cell_at(chart, 0, 4)).to have_attributes(fg: :yellow, modifiers: include(:bold))
      expect(cell_at(chart, 4, 4).fg).to eq(:cyan)

      themed = described_class.new(data: data, theme: nord)
      themed.focused = true
      expect(cell_at(themed, 0, 4).fg).to eq(Ratacharm::Theme.style(nord, :title).fg)
    end
  end

  describe "end to end" do
    let(:app) { BarChartSpecApp::Application.new }

    it "selects the highlighted bar with the keyboard" do
      frames = run_app(app, keystroke("right"), keystroke("enter"), width: 20, height: 7)

      expect(frames.last).to include("log: b=5")
    end

    it "selects the clicked bar" do
      frames = run_app(app, click(9, 3), release(9, 3), width: 20, height: 7)

      expect(frames.last).to include("log: c=8")
    end
  end
end
