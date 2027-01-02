# frozen_string_literal: true

require "spec_helper"

# A tab bar over a line that shows the current tab and the last pick.
module TabsSpecApp
  Rect = RatatuiRuby::Layout::Rect

  class ShowView < Ratacharm::View
    def panes(area) = {tabs: Rect.new(x: 0, y: 0, width: area.width, height: 1)}

    def draw(frame, area)
      tabs.draw(frame, panes(area)[:tabs])
      status = "on=#{tabs.selected_title} picked=#{picked}"
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: status), Rect.new(x: 0, y: 1, width: area.width, height: 1))
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    on_select :tabs, :pick
    slot(:tabs) { Ratacharm::Components::Tabs.new(titles: %w[One Two Three]) }

    def show = draw(ShowView.new(tabs: tabs, picked: @picked || "-"))

    def pick(index) = (@picked = index) && show
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::Tabs do
  let(:result) { Charming::Components::Result }
  let(:tabs) { described_class.new(titles: %w[aa bb cc]) }

  def key(name) = Charming::Events::KeyEvent.new(key: name)

  def click_at(x) = Charming::Events::MouseEvent.new(button: 0, x: x, y: 0)

  it "paints the selected tab with the theme's :selected (reversed without a theme), and the focus style while focused" do
    nord = Charming::UI::Theme.load_builtin("nord")
    cell = -> {
      headless(14, 1) {
        Ratacharm::Renderer.new.render(tabs)
        RatatuiRuby.get_cell_at(1, 0)
      }
    }
    expect(cell.call.modifiers).to include(:reversed)

    tabs.app_theme = nord
    expect(cell.call.bg).to eq(Ratacharm::Theme.style(nord, :selected).bg)
    tabs.focused = true
    expect(cell.call.fg).to eq(Ratacharm::Theme.style(nord, :title).fg)
  end

  it "switches with arrows, clamped at both ends" do
    tabs.handle_key(key(:left))
    expect(tabs.selected_index).to eq(0)

    tabs.handle_key(key(:right))
    3.times { tabs.handle_key(key(:l)) }
    expect(tabs.selected_title).to eq("cc")

    expect(tabs.handle_key(key(:left))).to eq(result.handled)
    expect(tabs.selected_index).to eq(1)
    tabs.handle_key(key(:h))
    expect(tabs.selected_index).to eq(0)
  end

  it "selects the clicked title, ignoring dividers and trailing space" do
    # segments: " aa "(0..3) | (4) " bb "(5..8) | (9) " cc "(10..13)
    expect(tabs.handle_mouse(click_at(6))).to eq(result.handled)
    expect(tabs.selected_index).to eq(1)

    expect(tabs.handle_mouse(click_at(4))).to be_nil
    expect(tabs.handle_mouse(click_at(30))).to be_nil
    expect(tabs.selected_index).to eq(1)
  end

  {right: 2, middle: 1}.each do |name, button|
    it "ignores a #{name} click" do
      expect(tabs.handle_mouse(click_at(6).with(button: button))).to be_nil
      expect(tabs.selected_index).to eq(0)
    end
  end

  it "jumps home/end and emits the selected index on enter, as Charming's TabBar" do
    expect(tabs.handle_key(key(:end))).to eq(result.handled)
    expect(tabs.handle_key(key(:enter))).to eq(result.selected(2))
    tabs.handle_key(key(:home))
    expect(tabs.selected_index).to eq(0)

    expect(described_class.new(titles: []).handle_key(key(:enter))).to be_nil
  end

  it "turns the h/l keys off with Charming's keymap: nil" do
    arrows = described_class.new(titles: %w[aa bb], keymap: nil)

    expect([arrows.handle_key(key(:l)), arrows.handle_key(key(:h))]).to eq([nil, nil])
    expect(arrows.handle_key(key(:right))).to eq(result.handled)
    expect(arrows.selected_title).to eq("bb")
  end

  it "draws other titles by their to_s, as Charming's TabBar, and hit-tests them as drawn" do
    sized = Data.define(:name, :width) { def to_s = name.to_s }.new(name: "git", width: 9) # not the drawn width
    named = described_class.new(titles: [sized, :files, 3])

    expect(screen_text(named, width: 17, height: 1)).to eq(" git | files | 3 \n")
    expect(named.handle_mouse(click_at(8))).to eq(result.handled)
    expect(named.selected_title).to eq(:files)
  end

  it "reclamps the selection when the titles change" do
    tabs.handle_key(key(:end))
    tabs.titles = %w[x y]
    expect(tabs.selected_title).to eq("y")

    tabs.titles = []
    expect(tabs.selected_index).to be_nil
    tabs.titles = %w[z]
    expect(tabs.selected_title).to eq("z")
  end

  it "hit-tests wide titles by display width" do
    wide = described_class.new(titles: %w[日本語 設定 Help])
    # drawn: " 日本語 "(0..7) |(8) " 設定 "(9..14) |(15) " Help "(16..21)
    picks = [6, 8, 10, 14, 17].map { |x| wide.handle_mouse(click_at(x)) && wide.selected_title }

    expect(picks).to eq(["日本語", nil, "設定", "設定", "Help"])
  end

  # ratatui drops "\t" while Text.width counts it: clicks landed one column off.
  it "draws a tab in a title as spaces to the next 8-column stop, and hit-tests it as drawn" do
    tabbed = described_class.new(titles: ["a\tb", "next"])

    # drawn: " a       b "(0..10) |(11) " next "(12..17)
    expect(screen_text(tabbed, width: 18, height: 1)).to eq(" a       b | next \n")
    expect(tabbed.handle_mouse(click_at(11))).to be_nil
    expect(tabbed.handle_mouse(click_at(12))).to eq(result.handled)
    expect(tabbed.selected_index).to eq(1)
  end

  it "draws a tab in a Span title as spaces to the next 8-column stop, and hit-tests it as drawn" do
    span = RatatuiRuby::Text::Span.new(content: "a\tb", style: {fg: :red})
    bar = described_class.new(titles: [span, "next"], selected_index: 1)

    # drawn: " a       b "(0..10) |(11) " next "(12..17)
    expect(screen_text(bar, width: 18, height: 1)).to eq(" a       b | next \n")
    expect(bar.handle_mouse(click_at(10))).to eq(result.handled)
    expect(bar.selected_title).to equal(span)
    expect(bar.handle_mouse(click_at(11))).to be_nil
    expect(bar.handle_mouse(click_at(12))).to eq(result.handled)
    expect(bar.selected_title).to eq("next")

    headless(18, 1) do
      Ratacharm::Renderer.new.render(bar)
      expect(RatatuiRuby.get_cell_at(1, 0)).to have_attributes(symbol: "a", fg: :red)
      expect(RatatuiRuby.get_cell_at(9, 0)).to have_attributes(symbol: "b", fg: :red)
    end
  end

  it "draws a tab in the second span of a Line title from the first span's width, and hit-tests it as drawn" do
    line = RatatuiRuby::Text::Line.new(spans: [
      RatatuiRuby::Text::Span.new(content: "ab", style: {fg: :red}),
      RatatuiRuby::Text::Span.new(content: "\tb", style: {fg: :blue})
    ])
    bar = described_class.new(titles: [line, "next"], selected_index: 1)

    # drawn: " ab      b "(0..10) |(11) " next "(12..17)
    expect(screen_text(bar, width: 18, height: 1)).to eq(" ab      b | next \n")
    expect(bar.handle_mouse(click_at(10))).to eq(result.handled)
    expect(bar.selected_title).to equal(line)
    expect(bar.handle_mouse(click_at(11))).to be_nil
    expect(bar.handle_mouse(click_at(12))).to eq(result.handled)
    expect(bar.selected_title).to eq("next")

    headless(18, 1) do
      Ratacharm::Renderer.new.render(bar)
      expect(RatatuiRuby.get_cell_at(1, 0)).to have_attributes(symbol: "a", fg: :red)
      expect(RatatuiRuby.get_cell_at(2, 0)).to have_attributes(symbol: "b", fg: :red)
      expect(RatatuiRuby.get_cell_at(9, 0)).to have_attributes(symbol: "b", fg: :blue)
    end
  end

  # Text.width counts a newline or control character, ratatui draws none: clicks after it fell one column short.
  it "measures a newline or control character in a title as not drawn, and hit-tests it as drawn" do
    span = RatatuiRuby::Text::Span.new(content: "a\nb")
    ["a\nb", "a\0b", span, span.with(content: "a\nb".encode("UTF-16LE"))].each do |title|
      bar = described_class.new(titles: [title, "next"])

      # drawn: " ab "(0..3) |(4) " next "(5..10)
      expect(screen_text(bar, width: 11, height: 1)).to eq(" ab | next \n")
      expect(bar.handle_mouse(click_at(3))).to eq(result.handled)
      expect(bar.selected_title).to equal(title)
      expect(bar.handle_mouse(click_at(4))).to be_nil
      expect(bar.handle_mouse(click_at(5))).to eq(result.handled)
      expect(bar.selected_title).to eq("next")
    end
  end

  it "scrolls a narrow pane to a tabbed title by its drawn width, keeping it whole in the window" do
    span = RatatuiRuby::Text::Span.new(content: "a\tb", style: {fg: :red})
    bar = described_class.new(titles: ["aa", span, "cc"], selected_index: 1)

    # " aa " does not fit before the expanded title: the window starts at it,
    # " a       b "(0..10) |(11), with no separator after "aa".
    expect(screen_text(bar, width: 12, height: 1)).to eq(" a       b |\n")
    expect(bar.handle_mouse(click_at(10))).to eq(result.handled)
    expect(bar.selected_title).to equal(span)
  end

  # The click raised NoMethodError.
  it "draws a Line title with a String among its spans, with its tabs expanded, and hit-tests it as drawn" do
    line = RatatuiRuby::Text::Line.new(spans: ["ab", RatatuiRuby::Text::Span.new(content: "\tc")])
    bar = described_class.new(titles: [line, "next"])

    # drawn: " ab      c "(0..10) |(11) " next "(12..17)
    expect(screen_text(bar, width: 18, height: 1)).to eq(" ab      c | next \n")
    expect(bar.handle_mouse(click_at(11))).to be_nil
    expect(bar.handle_mouse(click_at(12))).to eq(result.handled)
    expect(bar.selected_title).to eq("next")
  end

  # ratatui draws it as an empty title; the click raised NoMethodError, and so did the scroll of a narrow pane.
  it "takes a Line title without spans as an empty one" do
    bar = described_class.new(titles: [RatatuiRuby::Text::Line.new(spans: nil), "next"], selected_index: 1)

    # drawn: "  "(0..1) |(2) " next "(3..8)
    expect(screen_text(bar, width: 9, height: 1)).to eq("  | next \n")
    expect(bar.handle_mouse(click_at(2))).to be_nil
    expect(bar.handle_mouse(click_at(1))).to eq(result.handled)
    expect(bar.selected_index).to eq(0)
  end

  it "draws a title read in a C locale as UTF-8, and hit-tests it as drawn" do
    read = described_class.new(titles: [String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII), "next"]) # File.read in a C locale

    expect(screen_text(read, width: 13, height: 1)).to eq(" café | next \n")
    expect(read.handle_mouse(click_at(7))).to eq(result.handled)
    expect(read.selected_index).to eq(1)
  end

  it "lays out titles without tabs as they are: the bar's window search measures them many times" do
    allow(Ratacharm::Ansi).to receive(:expand_tabs).and_call_original

    screen_text(described_class.new(titles: (1..30).map { |n| "tab #{n}" }, selected_index: 29), width: 20, height: 1)
    expect(Ratacharm::Ansi).not_to have_received(:expand_tabs)
  end

  it "takes styled Line titles" do
    styled = described_class.new(titles: %w[Home Errors].map { |title| RatatuiRuby::Text::Line.from_string(title) })

    expect(screen_text(styled, width: 16, height: 1)).to eq(" Home | Errors  \n")
    expect(styled.handle_mouse(click_at(8))).to eq(result.handled)
    expect(styled.selected_index).to eq(1)
  end

  it "scrolls the bar so the selected tab stays visible, hit-testing the drawn window" do
    bar = described_class.new(titles: %w[Overview Settings Diagnostics Logs])
    2.times { bar.handle_key(key(:right)) }
    expect(screen_text(bar, width: 24, height: 1)).to eq(" Settings | Diagnostics \n")

    expect(bar.handle_mouse(click_at(1))).to eq(result.handled)
    expect(bar.selected_title).to eq("Settings")
    expect(screen_text(bar, width: 24, height: 1)).to eq(" Settings | Diagnostics \n") # still fits: no jump

    bar.handle_key(key(:home))
    expect(screen_text(bar, width: 24, height: 1)).to eq(" Overview | Settings | D\n")
    expect(screen_text(bar, width: 60, height: 1)).to start_with(" Overview | Settings | Diagnostics | Logs ")

    bar.handle_key(key(:end))
    expect(screen_text(bar, width: 24, height: 1)).to eq(" Diagnostics | Logs     \n")
    # a wider pane leaves room for the titles before the window: it scrolls back
    expect(screen_text(bar, width: 60, height: 1)).to start_with(" Overview | Settings | Diagnostics | Logs ")
  end

  it "scrolls back to the first title in a pane exactly as wide as all of them, not one column earlier" do
    bar = described_class.new(titles: %w[aa bb cc dd])
    bar.handle_key(key(:end))
    expect([10, 19, 10].map { |width| screen_text(bar, width: width, height: 1).rstrip }).to eq([" cc | dd", " aa | bb | cc | dd", " cc | dd"])

    bar.handle_key(key(:left)) # on the last title, the selection alone would keep "aa" out
    expect(screen_text(bar, width: 18, height: 1)).to eq(" bb | cc | dd     \n")
  end

  it "draws and hit-tests Charming's separator: option" do
    spaced = described_class.new(titles: %w[aa bb], separator: " · ")
    expect(screen_text(spaced, width: 12, height: 1)).to eq(" aa  ·  bb  \n")

    expect(spaced.handle_mouse(click_at(5))).to be_nil # on the separator
    expect(spaced.handle_mouse(click_at(8))).to eq(result.handled)
    expect(spaced.selected_title).to eq("bb")
  end

  it "never raises on tiny areas" do
    bar = described_class.new(titles: %w[Overview Settings])
    bar.handle_key(key(:right))

    [[0, 0], [1, 1], [3, 1]].each do |width, height|
      area = RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: width, height: height)
      expect { draw_text(width: 4, height: 2) { |frame, _| bar.draw(frame, area) } }.not_to raise_error
    end
  end

  describe "end to end" do
    let(:app) { TabsSpecApp::Application.new }

    it "emits on_select with the index on enter" do
      frames = run_app(app, keystroke("right"), keystroke("enter"), width: 24, height: 2)

      expect(frames.last.lines.last).to start_with("on=Two picked=1")
    end

    it "keeps the pressed tab while the pointer drags across the others" do
      frames = run_app(app, click(1, 0), drag(7, 0), drag(13, 0), release(13, 0), width: 24, height: 2)

      expect(frames.map { |frame| frame.lines.last[/on=\w+/] }.uniq).to eq(["on=One"])
    end
  end
end
