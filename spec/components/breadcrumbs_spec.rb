# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/breadcrumbs"

module BreadcrumbsSpec
  Rect = RatatuiRuby::Layout::Rect

  # A log line above the trail; selecting a crumb truncates the trail there.
  class ShowView < Ratacharm::View
    def panes(area) = {crumbs: Rect.new(x: 0, y: 1, width: area.width, height: 1)}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      crumbs.draw(frame, panes(area)[:crumbs])
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    on_select :crumbs, :go_to
    slot(:crumbs) { Ratacharm::Components::Breadcrumbs.new(items: %w[Home Projects App]) }

    def show = draw(ShowView.new(crumbs: crumbs, log: @log))

    def go_to(item)
      crumbs.items = crumbs.items.take(crumbs.items.index(item) + 1)
      @log = "went to #{item}"
      show
    end
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::Breadcrumbs do
  let(:result) { Charming::Components::Result }
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }
  let(:crumbs) { described_class.new(items: %w[Home Projects App]) }

  def pane_click(x, y = 0) = Charming::Events::MouseEvent.new(button: 0, x: x, y: y)

  def cell(component, x, width: 24)
    headless(width, 1) do
      Ratacharm::Renderer.new.render(component)
      RatatuiRuby.get_cell_at(x, 0)
    end
  end

  it "draws the trail joined by the separator" do
    expect(screen_text(crumbs, width: 24, height: 1)).to eq("Home › Projects › App   \n")
    expect(screen_text(described_class.new(items: %w[a b], separator: " / "), width: 6, height: 1)).to eq("a / b \n")
  end

  # expand_tabs raised ArgumentError (invalid byte sequence in US-ASCII) on such a label.
  it "draws items read in a C locale or as bytes as UTF-8, and selects the original item" do
    read = String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII) # File.read in a C locale
    bytes = "\xC3\xA9t\xC3\xA9".b # ENV, File.binread
    trail = described_class.new(items: [read, bytes])

    expect(screen_text(trail, width: 12, height: 1)).to eq("café › été  \n")
    expect(trail.handle_mouse(pane_click(1))).to eq(result.selected(read))
    expect(trail.handle_mouse(pane_click(1)).value).to equal(read)
    expect(trail.handle_mouse(pane_click(8)).value).to equal(bytes)
  end

  it "mutes ancestors and separators and highlights the current item" do
    expect([cell(crumbs, 0).fg, cell(crumbs, 5).fg, cell(crumbs, 18).modifiers]).to eq([:dark_gray, :dark_gray, [:bold]])
    expect(cell(crumbs, 18).fg).to be_nil

    crumbs.app_theme = nord
    expect(cell(crumbs, 0).fg).to eq(Ratacharm::Theme.style(nord, :muted).fg)
    expect([cell(crumbs, 18).fg, cell(crumbs, 18).modifiers]).to eq([Ratacharm::Theme.style(nord, :title).fg, [:bold]])
  end

  # ratatui drew "[31mHome[0m › [34m › [0m": a Charming-styled item's codes become cell styles over the trail's.
  it "draws ANSI-styled items and separator in their colors over the trail's styles" do
    trail = described_class.new(items: ["\e[31mHome\e[0m", "Projects", "App"], separator: "\e[34m › \e[0m")

    expect(screen_text(trail, width: 24, height: 1)).to eq("Home › Projects › App   \n")
    expect((0..3).map { |x| cell(trail, x).fg }).to eq([:red] * 4)
    expect((4..6).map { |x| cell(trail, x).fg }).to eq([:blue] * 3)
    expect((7..14).map { |x| cell(trail, x).fg }).to eq([:dark_gray] * 8)
    expect([cell(trail, 18).fg, cell(trail, 18).modifiers]).to eq([nil, [:bold]])

    trail.app_theme = nord
    muted = Ratacharm::Theme.style(nord, :muted)
    title = Ratacharm::Theme.style(nord, :title)
    expect([cell(trail, 0).fg, cell(trail, 7).fg, cell(trail, 18).fg]).to eq([:red, muted.fg, title.fg])
    expect([cell(trail, 0).bg, cell(trail, 7).bg, cell(trail, 18).bg]).to eq([muted.bg, muted.bg, title.bg])
  end

  it "adds a label's modifiers to the trail's style" do
    trail = described_class.new(items: ["Home", "\e[1mProjects", "App"])

    expect([cell(trail, 7).fg, cell(trail, 7).modifiers]).to eq([:dark_gray, [:bold]])
    trail.app_theme = nord
    expect([cell(trail, 7).fg, cell(trail, 7).modifiers]).to eq([Ratacharm::Theme.style(nord, :muted).fg, [:bold]])
  end

  it "paints a label's background and underline color, the trail's color staying on its text" do
    first = cell(described_class.new(items: ["\e[44;4;58;5;31mHome", "App"]), 0)

    expect([first.fg, first.bg, first.underline_color, first.modifiers]).to eq([:dark_gray, :blue, :indexed_31, [:underlined]])
  end

  it "keeps the current item's bold under its own color" do
    trail = described_class.new(items: ["Home", "\e[31mApp\e[0m"])

    expect([cell(trail, 7).fg, cell(trail, 7).modifiers]).to eq([:red, [:bold]])
  end

  it "ends a color a label leaves open before the separator and the next item" do
    trail = described_class.new(items: ["\e[31mHome", "App"])

    expect((0..3).map { |x| cell(trail, x).fg }).to eq([:red] * 4)
    expect((4..6).map { |x| cell(trail, x).fg }).to eq([:dark_gray] * 3)
    expect((7..9).map { |x| cell(trail, x).fg }).to eq([nil] * 3)
  end

  # No Tab stop, but an explicit focus_ring can focus it: focus must show even with no keys to press.
  it "paints the whole trail with the focus style while focused" do
    crumbs.focused = true
    expect([0, 5, 18].map { |x| [cell(crumbs, x).fg, cell(crumbs, x).modifiers] }).to all(eq([:yellow, [:bold]]))

    crumbs.app_theme = nord
    expect([cell(crumbs, 0).fg, cell(crumbs, 5).fg]).to all(eq(Ratacharm::Theme.style(nord, :title).fg))
  end

  it "takes only the focus style while focused, dropping the items' colors" do
    colored = described_class.new(items: ["\e[31mHome\e[0m", "\e[1;32mProjects\e[0m", "\e[34mApp\e[0m"])
    colored.focused = true

    expect([0, 4, 7, 14, 18].map { |x| [cell(colored, x).fg, cell(colored, x).modifiers] }).to all(eq([:yellow, [:bold]]))
  end

  describe "clicks" do
    # "Home › Projects › App": Home 0..3, separator 4..6, Projects 7..14, separator 15..17, App 18..20
    it "select the item under the pointer, edges included" do
      expect([0, 3, 7, 14, 18, 20].map { |x| crumbs.handle_mouse(pane_click(x)) }).to eq(
        [result.selected("Home")] * 2 + [result.selected("Projects")] * 2 + [result.selected("App")] * 2
      )
    end

    it "ignore separators, the space past the trail and other rows" do
      expect([4, 6, 15, 17, 21, 40].map { |x| crumbs.handle_mouse(pane_click(x)) }).to all(be_nil)
      expect(crumbs.handle_mouse(pane_click(0, 1))).to be_nil
    end

    {right: 2, middle: 1}.each do |name, button|
      it "ignore a #{name} button" do
        expect(crumbs.handle_mouse(pane_click(0).with(button: button))).to be_nil
      end
    end

    it "select the item itself, labelled by to_s" do
      trail = described_class.new(items: %i[home docs])

      expect(screen_text(trail, width: 11, height: 1)).to eq("home › docs\n")
      expect(trail.handle_mouse(pane_click(8))).to eq(result.selected(:docs))
    end

    it "measure labels in display columns" do
      wide = described_class.new(items: %w[日本 x])

      expect([3, 4, 6, 7].map { |x| wide.handle_mouse(pane_click(x)) }).to eq([result.selected("日本"), nil, nil, result.selected("x")])
    end

    it "measure ANSI-styled items and separator by their visible text, carrying the item's own codes" do
      home = "\e[31mHome\e[0m"
      trail = described_class.new(items: [home, "\e[32mProjects\e[0m", "\e[34mApp\e[0m"], separator: "\e[1m › \e[0m")

      expect([0, 3, 7, 14, 18, 20].map { |x| trail.handle_mouse(pane_click(x)) }).to eq(
        [result.selected(home)] * 2 + [result.selected("\e[32mProjects\e[0m")] * 2 + [result.selected("\e[34mApp\e[0m")] * 2
      )
      expect(trail.handle_mouse(pane_click(3)).value).to equal(home)
      expect([4, 6, 15, 17, 21, 24].map { |x| trail.handle_mouse(pane_click(x)) }).to all(be_nil)
    end

    # ratatui drops "\t" while Text.width counts it: clicks landed one column off.
    it "draw a tab in a label or the separator as spaces to the next 8-column stop, and hit-test it as drawn" do
      tabbed = described_class.new(items: ["Home\t", "App"])

      expect(screen_text(tabbed, width: 14, height: 1)).to eq("Home     › App\n")
      expect([7, 8, 11].map { |x| tabbed.handle_mouse(pane_click(x)) }).to eq([result.selected("Home\t"), nil, result.selected("App")])

      spaced = described_class.new(items: %w[a b], separator: "\t>\t")
      expect(screen_text(spaced, width: 18, height: 1)).to eq("a        >       b\n")
      expect([0, 9, 17].map { |x| spaced.handle_mouse(pane_click(x)) }).to eq([result.selected("a"), nil, result.selected("b")])
    end

    it "ignore drags, releases and the wheel" do
      expect(crumbs.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0, motion: true))).to be_nil
      expect(crumbs.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0, release: true))).to be_nil
      expect(crumbs.handle_mouse(Charming::Events::MouseEvent.new(button: 64, x: 0, y: 0))).to be_nil
    end
  end

  it "refreshes the trail with items=" do
    crumbs.items = %w[Root]

    expect(screen_text(crumbs, width: 6, height: 1)).to eq("Root  \n")
    expect(cell(crumbs, 0).modifiers).to eq([:bold])
    expect(crumbs.handle_mouse(pane_click(5))).to be_nil
  end

  it "draws nothing and selects nothing without items" do
    empty = described_class.new(items: [])

    expect(screen_text(empty, width: 4, height: 1)).to eq("    \n")
    expect(empty.handle_mouse(pane_click(0))).to be_nil
  end

  it "handles no keys" do
    expect(crumbs.handle_key(key_event("enter"))).to be_nil
  end

  it "never raises on tiny areas" do
    [[0, 0], [1, 1]].each do |width, height|
      expect {
        draw_text(width: 2, height: 2) { |frame, _| crumbs.draw(frame, RatatuiRuby::Layout::Rect.new(width: width, height: height)) }
      }.not_to raise_error
    end
    expect(screen_text(crumbs, width: 1, height: 1)).to eq("H\n")
  end

  it "routes a click to on_select end to end" do
    frames = run_app(BreadcrumbsSpec::Application.new, click(9, 1), release(9, 1), width: 24, height: 2)

    expect(frames.last.lines.map(&:rstrip)).to eq(["log: went to Projects", "Home › Projects"])
  end
end
