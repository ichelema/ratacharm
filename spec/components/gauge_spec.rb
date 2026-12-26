# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/gauge"

# A screen whose background task reports progress into a Gauge.
module GaugeSpecApp
  class ShowView < Ratacharm::View
    def draw(frame, area) = gauge.draw(frame, area)
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    timer :poll, every: 0.01, action: :poll
    on_task_progress :copy, action: :copying
    on_task :copy, action: :copied
    slot(:gauge) { Ratacharm::Components::Gauge.new }

    def show = draw(ShowView.new(gauge: gauge))

    def screen_entered
      run_task(:copy) do |ctx|
        ctx.report(1, of: 4)
        ctx.report(3, of: 4)
      end
    end

    def copying = gauge.progress(event) && show

    def copied = (@done = true) && show

    # The completion event paints the final state (it ends the task-event
    # burst); the next tick quits.
    def poll = (quit if @done)
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::Gauge do
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }

  def progress_event(current, total = nil, message = nil)
    Charming::Events::TaskProgressEvent.new(name: :copy, current: current, total: total, message: message)
  end

  def cell_at(component, x, y, width: 10, height: 1)
    headless(width, height) do
      Ratacharm::Renderer.new.render(component)
      RatatuiRuby.get_cell_at(x, y)
    end
  end

  it "derives ratio and percent from value over total" do
    gauge = described_class.new(value: 3, total: 4)

    expect([gauge.value, gauge.total, gauge.ratio, gauge.percent]).to eq([3, 4, 0.75, 75])
    expect([described_class.new.ratio, described_class.new.percent]).to eq([0.0, 0])
    expect(described_class.new(value: 2, total: 3).percent).to eq(67)
  end

  it "rounds percent from value * 100 / total, like Charming, and draws that number" do
    gauge = described_class.new(value: 23, total: 40) # ratio * 100 is 57.49…

    expect(gauge.percent).to eq(58)
    expect(screen_text(gauge, width: 10, height: 1)).to eq("███58%    \n")
  end

  it "clamps the value to 0..total and reclamps it when the total changes" do
    gauge = described_class.new(value: 9, total: 4)
    expect(gauge.value).to eq(4)

    gauge.value = -1
    expect(gauge.value).to eq(0)

    gauge.value = 3
    gauge.total = 2
    expect([gauge.value, gauge.ratio]).to eq([2, 1.0])

    gauge.total = -5
    expect([gauge.value, gauge.ratio]).to eq([0, 0.0])
  end

  it "keeps the ratio a number for an infinite value and total (ratatui would kill the app on NaN)" do
    gauge = described_class.new(value: Float::INFINITY, total: Float::INFINITY, label: "x")

    expect([gauge.ratio, gauge.percent]).to eq([0.0, 0])
    expect(screen_text(gauge, width: 4, height: 1)).to eq(" x  \n")
  end

  it "clamps a NaN value or total to 0 instead of raising (0.fdiv(0) for an empty job)" do
    gauge = described_class.new(value: 0.fdiv(0), total: 10)
    expect([gauge.value, gauge.ratio, gauge.percent]).to eq([0, 0.0, 0])

    gauge.value = 5
    expect(gauge.advance(Float::NAN).value).to eq(0)

    gauge.value = 5
    gauge.total = Float::NAN
    expect([gauge.value, gauge.ratio, gauge.percent]).to eq([0, 0.0, 0])
    expect(Ratacharm::Components::LineGauge.new.advance(Float::NAN).value).to eq(0)
  end

  it "advances by one or by a step, clamped at both ends, returning itself" do
    gauge = described_class.new(total: 3)

    expect(gauge.advance).to equal(gauge)
    expect(gauge.value).to eq(1)
    expect(gauge.advance(5).value).to eq(3)
    expect(gauge.advance(-10).value).to eq(0)
  end

  it "applies task progress: current/total, the message as label, the previous total when indeterminate" do
    gauge = described_class.new(label: "waiting")

    expect(gauge.progress(progress_event(1, 4))).to equal(gauge)
    expect([gauge.value, gauge.total, gauge.label]).to eq([1, 4, "waiting"])

    gauge.progress(progress_event(2, nil, "copying a.txt"))
    expect([gauge.value, gauge.total, gauge.label]).to eq([2, 4, "copying a.txt"])
  end

  it "draws the filled share with ratatui's percentage label centered" do
    expect(screen_text(described_class.new(value: 0.5), width: 10, height: 1)).to eq("███50%    \n")
    expect(screen_text(described_class.new(value: 1, total: 4), width: 8, height: 3)).to eq("██      \n██25%   \n██      \n")
  end

  it "shows a given label, calling a callable one on every draw" do
    step = 1
    gauge = described_class.new(label: -> { "step #{step}" })
    expect(screen_text(gauge, width: 10, height: 1)).to include("step 1")

    step = 2
    expect(screen_text(gauge, width: 10, height: 1)).to include("step 2")

    gauge.label = "done"
    expect(screen_text(gauge, width: 10, height: 1)).to include("done")
  end

  it "ends on a partial block with use_unicode, on whole cells without" do
    expect(screen_text(described_class.new(value: 0.25, label: ""), width: 10, height: 1)).to eq("██▌       \n")
    expect(screen_text(described_class.new(value: 0.25, label: "", use_unicode: false), width: 10, height: 1)).to eq("███       \n")
  end

  it "draws on tiny areas without raising" do
    gauge = described_class.new(value: 0.5)

    expect(screen_text(gauge, width: 0, height: 0)).to eq("")
    expect(screen_text(gauge, width: 1, height: 1)).to eq("5\n")
  end

  it "is display only" do
    gauge = described_class.new

    expect(gauge.handle_key(key_event("enter"))).to be_nil
    expect(gauge.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0))).to be_nil
  end

  describe "ANSI labels" do
    let(:red) { Charming::UI::Style.new(foreground: "#ff0000") }

    # ratatui read the SGR codes as text: "   [38;2;255;0;0mtea[0m    ".
    it "draws a Charming-styled label in its color, without escape codes" do
      gauge = described_class.new(value: 0, label: red.render("tea"))

      expect(screen_text(gauge, width: 10, height: 1)).to eq("   tea    \n")
      expect((3..5).map { |x| cell_at(gauge, x, 0).fg }).to eq(["#ff0000"] * 3)
      expect([cell_at(gauge, 0, 0).fg, cell_at(gauge, 9, 0).fg]).to eq([:cyan, :cyan])
    end

    it "keeps the color of a single style split across runs, a trailing newline or reset" do
      ["\e[31mte\e[31ma\e[0m", "\e[31mtea\e[0m\n", "\e[31mtea\e[m\x0f"].each do |label|
        gauge = described_class.new(value: 0, label: label)

        expect(screen_text(gauge, width: 10, height: 1)).to eq("   tea    \n"), label.inspect
        expect(cell_at(gauge, 3, 0).fg).to eq(:red), label.inspect
      end
    end

    # A byte order mark or a zero-width space takes no cell: it counted as a second style.
    it "keeps the color next to characters without a width, alone or among spaces" do
      ["\uFEFF\e[31mtea", "\e[31mtea\e[0m\u200B", "\e[31mtea\e[0m \u200B"].each do |label|
        expect(cell_at(described_class.new(value: 0, label: label), 3, 0).fg).to eq(:red), label.inspect
      end
    end

    it "centers the label without the control characters the draw drops" do
      expect(screen_text(described_class.new(value: 0, label: "\e[31mok\e[0m\n"), width: 10, height: 1)).to eq("    ok    \n")
    end

    it "takes the same modifiers in another order for the same style" do
      gauge = described_class.new(value: 0, label: "\e[31;1;3mte\e[0;3;1;31ma")

      expect((3..5).map { |x| cell_at(gauge, x, 0) }.map { |cell| [cell.fg, cell.modifiers] }).to eq([[:red, %i[bold italic]]] * 3)
    end

    it "keeps the style of a label of spaces only, a colored block, unless it has more than one" do
      backgrounds = ["\e[42m  \e[0m", "\e[42m  \e[0m\n", "\e[42m \e[41m \e[0m", "\e[42m \e[0m ", "\e[42m \e[0mx"].map do |label|
        gauge = described_class.new(value: 0, label: label)
        [cell_at(gauge, 4, 0).bg, cell_at(gauge, 5, 0).bg]
      end

      expect(backgrounds).to eq([%i[green green], %i[green green], [nil, nil], [nil, nil], [nil, nil]])
    end

    it "ignores a leading unstyled space when counting the visible styles" do
      gauge = described_class.new(value: 0, label: " \e[31mtea\e[0m")

      expect(screen_text(gauge, width: 10, height: 1)).to eq("    tea   \n")
      expect((3..6).map { |x| cell_at(gauge, x, 0).fg }).to eq([:red] * 4)
    end

    it "keeps the color when one style spans words separated by an unstyled space" do
      gauge = described_class.new(value: 0, label: "\e[31m3\e[0m \e[31merrors\e[0m")

      expect(screen_text(gauge, width: 10, height: 1)).to eq(" 3 errors \n")
      expect((0..9).map { |x| cell_at(gauge, x, 0).fg }).to eq([:cyan] + [:red] * 8 + [:cyan])
    end

    it "draws the text without style when the label has more than one visible style" do
      ["\e[32mok\e[0m \e[31mko\e[0m", "ok \e[31mko\e[0m", "\e[31mok\e[0m ko", "\e[31mok \e[1mko\e[0m"].each do |label|
        gauge = described_class.new(value: 0, label: label)

        expect(screen_text(gauge, width: 10, height: 1)).to eq("  ok ko   \n"), label.inspect
        expect((0..9).map { |x| cell_at(gauge, x, 0).fg }).to all(eq(:cyan)), label.inspect
      end
    end

    it "keeps the style of a callable label on every draw" do
      step = 1
      gauge = described_class.new(value: 0, label: -> { red.render("step #{step}") })

      expect(screen_text(gauge, width: 10, height: 1)).to eq("  step 1  \n")
      expect(cell_at(gauge, 2, 0).fg).to eq("#ff0000")

      step = 2
      expect(screen_text(gauge, width: 10, height: 1)).to eq("  step 2  \n")
      expect(cell_at(gauge, 2, 0).fg).to eq("#ff0000")
    end

    it "draws an empty label for one that is empty or only escapes, not the percentage" do
      ["", "\e[31m\e[0m"].each do |label|
        gauge = described_class.new(value: 0.5, label: label)

        expect(screen_text(gauge, width: 10, height: 1)).to eq("█████     \n"), label.inspect
      end
    end

    it "draws an ANSI message of a TaskProgressEvent in its color" do
      gauge = described_class.new.progress(progress_event(0, 4, red.render("copying")))

      expect(screen_text(gauge, width: 10, height: 1)).to eq(" copying  \n")
      expect((0..9).map { |x| cell_at(gauge, x, 0).fg }).to eq([:cyan] + ["#ff0000"] * 7 + [:cyan, :cyan])
    end

    # The bar's color is the background of the label's cells where the bar is full, and their
    # foreground beside it: a label with that color alone vanished on one of the two.
    describe "in the color of the bar" do
      let(:info) { Ratacharm::Theme.style(nord, :info) }

      # [fg, bg] of the three cells of "tea", the bar ending on the second.
      def label_cells(label, focused: false, **options)
        gauge = described_class.new(value: 0.5, label: label, **options)
        gauge.focused = focused
        (3..5).map { |x| cell_at(gauge, x, 0) }.map { |cell| [cell.fg, cell.bg] }
      end

      it "draws like a label without colors, readable on the bar and beside it" do
        plain = [[nil, :cyan], [nil, :cyan], [:cyan, nil]]

        ["tea", "\e[36mtea\e[0m", "\e[46mtea\e[0m"].each { |label| expect(label_cells(label)).to eq(plain), label.inspect }
        expect(cell_at(described_class.new(value: 1.0, label: "\e[1;36mtea"), 3, 0).modifiers).to eq([:bold])
      end

      it "does so with the two colors of a theme's :info" do
        plain = [[info.bg, info.fg], [info.bg, info.fg], [info.fg, info.bg]]

        [{foreground: info.fg}, {foreground: info.bg}, {background: info.fg}, {background: info.bg}].each do |color|
          expect(label_cells(Charming::UI::Style.new(**color).render("tea"), theme: nord)).to eq(plain), color.inspect
        end
      end

      it "compares the label with the bar as it is drawn, in the focus style while focused" do
        expect(label_cells("\e[33mtea", focused: true)).to eq([[nil, :yellow], [nil, :yellow], [:yellow, nil]])
        expect(label_cells("\e[36mtea", focused: true)).to eq([[:cyan, :yellow], [:cyan, :yellow], [:cyan, nil]])
      end

      it "keeps another color, and the bar's one next to a color of the label's own" do
        expect(label_cells("\e[31mtea")).to eq([[:red, :cyan], [:red, :cyan], [:red, nil]])
        expect(label_cells("\e[36;41mtea")).to eq([[:cyan, :red]] * 3)
        expect(label_cells("\e[31;46mtea")).to eq([[:red, :cyan]] * 3)
      end
    end
  end

  describe "styling" do
    let(:gauge) { described_class.new(value: 1.0, label: "") }

    it "paints the filled part with :info — cyan without a theme" do
      expect(cell_at(gauge, 0, 0).fg).to eq(:cyan)

      themed = described_class.new(value: 1.0, label: "", theme: nord)
      expect(cell_at(themed, 0, 0).fg).to eq(Ratacharm::Theme.style(nord, :info).fg)
    end

    it "paints the filled part with the focus style while focused" do
      gauge.focused = true
      expect(cell_at(gauge, 0, 0)).to have_attributes(fg: :yellow, modifiers: include(:bold))

      themed = described_class.new(value: 1.0, label: "", theme: nord)
      themed.focused = true
      expect(cell_at(themed, 0, 0).fg).to eq(Ratacharm::Theme.style(nord, :title).fg)
    end
  end

  it "follows a background task's progress reports end to end" do
    frames = run_app(GaugeSpecApp::Application.new, quit: false, width: 12, height: 1)

    expect(frames.first).to include("0%")
    expect(frames.last).to include("75%")
  end
end
