# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/paginator"

module PaginatorSpec
  Rect = RatatuiRuby::Layout::Rect

  # The current page's items above the dots. No handler at all: Result.changed
  # re-renders through the default action.
  class ShowView < Ratacharm::View
    def panes(area) = {pager: Rect.new(x: 0, y: 1, width: area.width, height: 1)}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: rows.join(",")), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      pager.draw(frame, panes(area)[:pager])
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    ITEMS = %w[a b c d e].freeze
    slot(:pager) { Ratacharm::Components::Paginator.new(total: ITEMS.size, per_page: 2) }

    def show = draw(ShowView.new(pager: pager, rows: pager.page_items(ITEMS)))
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::Paginator do
  let(:result) { Charming::Components::Result }
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }
  let(:pager) { described_class.new(total: 25, per_page: 10) }

  def key(name) = Charming::Events::KeyEvent.new(key: name)

  def pane_click(x, y = 0) = Charming::Events::MouseEvent.new(button: 0, x: x, y: y)

  def row(component, width: 5) = screen_text(component, width: width, height: 1).chomp

  describe "pages" do
    it "counts at least one page, also for an empty collection or a bad page size" do
      expect([pager.page_count, pager.pages]).to eq([3, 3])
      expect(described_class.new(total: 20, per_page: 10).pages).to eq(2)
      expect(described_class.new(total: 0, per_page: 10).pages).to eq(1)
      expect(described_class.new(total: 3, per_page: 0)).to have_attributes(per_page: 1, pages: 3)
      expect(described_class.new(total: -4, per_page: 10)).to have_attributes(total: 0, pages: 1)
    end

    it "clamps the starting page and page=" do
      expect(described_class.new(total: 25, per_page: 10, page: 9).page).to eq(2)
      expect(described_class.new(total: 25, per_page: 10, page: -1).page).to eq(0)

      pager.page = 1
      expect(pager.page).to eq(1)
      pager.page = 7
      expect(pager.page).to eq(2)
    end

    it "reclamps the page when total= shrinks the collection" do
      pager.page = 2
      pager.total = 15
      expect([pager.page, pager.pages]).to eq([1, 2])

      pager.total = 0
      expect([pager.page, pager.pages]).to eq([0, 1])
    end

    it "slices the current page's items" do
      items = (1..25).to_a

      expect(pager.page_items(items)).to eq((1..10).to_a)
      pager.page = 2
      expect(pager.page_items(items)).to eq((21..25).to_a)
      expect(pager.page_items([])).to eq([])
    end

    it "steps with next_page/prev_page, clamped, returning self" do
      expect(pager.next_page.next_page.next_page).to equal(pager)
      expect(pager.page).to eq(2)
      expect(pager.prev_page.prev_page.prev_page.page).to eq(0)
    end
  end

  describe "keys" do
    it "turn the page with right/l and left/h → changed, handled at the edges" do
      expect([key(:right), key(:l), key(:l)].map { |event| pager.handle_key(event) }).to eq(
        [result.changed(1), result.changed(2), result.handled]
      )
      expect([key(:left), key(:h), key(:h)].map { |event| pager.handle_key(event) }).to eq(
        [result.changed(1), result.changed(0), result.handled]
      )
    end

    it "leave other keys alone" do
      expect(pager.handle_key(key(:enter))).to be_nil
      expect(pager.handle_key(key(:j))).to be_nil
    end
  end

  describe "drawing" do
    it "draws dots with the current page filled, or arabic page/pages" do
      expect(row(pager)).to eq("● ○ ○")
      pager.next_page
      expect(row(pager)).to eq("○ ● ○")
      expect(row(described_class.new(total: 25, per_page: 10, page: 1, format: :arabic))).to eq("2/3  ")
    end

    it "takes the focus style while focused" do
      pager.focused = true
      headless(5, 1) do
        Ratacharm::Renderer.new.render(pager)
        expect([RatatuiRuby.get_cell_at(0, 0).fg, RatatuiRuby.get_cell_at(0, 0).modifiers]).to eq([:yellow, [:bold]])
      end

      pager.app_theme = nord
      headless(5, 1) do
        Ratacharm::Renderer.new.render(pager)
        expect(RatatuiRuby.get_cell_at(2, 0).fg).to eq(Ratacharm::Theme.style(nord, :title).fg)
      end
    end
  end

  describe "clicks" do
    it "turn to the clicked dot, where the drawing puts it" do
      expect(pager.handle_mouse(pane_click(4))).to eq(result.changed(2))
      expect(row(pager).index("●")).to eq(4)

      expect(pager.handle_mouse(pane_click(2))).to eq(result.changed(1))
      expect(row(pager).index("●")).to eq(2)
      expect(pager.handle_mouse(pane_click(2))).to eq(result.handled)
    end

    it "ignore gaps, the space past the dots, other rows and the arabic format" do
      expect([1, 3, 5, 6].map { |x| pager.handle_mouse(pane_click(x)) }).to all(be_nil)
      expect(pager.handle_mouse(pane_click(0, 1))).to be_nil
      expect(described_class.new(total: 25, per_page: 10, format: :arabic).handle_mouse(pane_click(0))).to be_nil
      expect(pager.page).to eq(0)
    end

    {right: 2, middle: 1}.each do |name, button|
      it "ignore a #{name} button" do
        expect(pager.handle_mouse(pane_click(4).with(button: button))).to be_nil
        expect(pager.page).to eq(0)
      end
    end

    it "ignore drags, releases and the wheel" do
      expect(pager.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 4, y: 0, motion: true))).to be_nil
      expect(pager.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 4, y: 0, release: true))).to be_nil
      expect(pager.handle_mouse(Charming::Events::MouseEvent.new(button: 65, x: 4, y: 0))).to be_nil
    end
  end

  it "never raises on tiny areas" do
    [[0, 0], [1, 1]].each do |width, height|
      expect {
        draw_text(width: 2, height: 2) { |frame, _| pager.draw(frame, RatatuiRuby::Layout::Rect.new(width: width, height: height)) }
      }.not_to raise_error
    end
    expect(row(pager, width: 1)).to eq("●")
  end

  it "re-renders the page through the default action end to end" do
    frames = run_app(PaginatorSpec::Application.new, keystroke("l"), keystroke("l"), keystroke("l"), click(0, 1), keystroke("right"),
      width: 8, height: 2)

    expect(frames.map { |frame| frame.lines.map(&:rstrip) }).to eq([
      ["a,b", "● ○ ○"], ["c,d", "○ ● ○"], ["e", "○ ○ ●"], ["e", "○ ○ ●"], ["a,b", "● ○ ○"], ["c,d", "○ ● ○"]
    ])
  end
end
