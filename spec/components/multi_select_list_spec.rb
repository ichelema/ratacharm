# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/multi_select_list"

# A checklist in a 3-row pane under a log line; on_submit logs the checked items.
module MultiSelectListSpecApp
  Rect = RatatuiRuby::Layout::Rect

  class ShowView < Ratacharm::View
    def panes(area) = {langs: Rect.new(x: 0, y: 1, width: area.width, height: 3)}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      langs.draw(frame, panes(area)[:langs])
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    on_submit :langs, :chosen
    slot(:langs) { Ratacharm::Components::MultiSelectList.new(items: %w[ruby rust go]) }

    def show = draw(ShowView.new(langs: langs, log: @log))

    def chosen(items) = (@log = "chose=#{items.join("+")}") && show
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::MultiSelectList do
  let(:result) { Charming::Components::Result }
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }
  let(:list) { described_class.new(items: %w[ruby rails rspec]) }

  def press_keys(component, *names) = names.map { |name| component.handle_key(key_event(name)) }.last

  def mouse_at(y, button: 0, **flags) = Charming::Events::MouseEvent.new(button: button, x: 1, y: y, **flags)

  def rows(component, width: 14, height: 3) = screen_text(component, width: width, height: height).lines.map(&:rstrip)

  def cell(component, x, y, width: 14, height: 3)
    headless(width, height) do
      Ratacharm::Renderer.new.render(component)
      RatatuiRuby.get_cell_at(x, y)
    end
  end

  describe "keys" do
    it "draws a checkbox per row behind List's highlight" do
      expect(rows(list)).to eq(["> [ ] ruby", "  [ ] rails", "  [ ] rspec"])
    end

    # ratatui raised TypeError on such a row (expected String, Text::Span ..., got "[ ] caf\xC3\xA9").
    it "draws items read in a C locale or as bytes as UTF-8" do
      read = String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII) # File.read in a C locale
      checklist = described_class.new(items: [read, "\xC3\xA9t\xC3\xA9".b]) # ENV, File.binread

      expect(rows(checklist, height: 2)).to eq(["> [ ] café", "  [ ] été"])
    end

    it "toggles the highlighted item with space, and back" do
      expect(press_keys(list, "space")).to eq(result.handled)
      expect(rows(list).first).to eq("> [x] ruby")
      expect(list.selected_items).to eq(%w[ruby])

      press_keys(list, "space")
      expect([list.selected_items, rows(list).first]).to eq([[], "> [ ] ruby"])
    end

    it "keeps List's navigation, toggling item after item" do
      press_keys(list, "space", "down", "j", "space", "k")

      expect(list.selected_index).to eq(1)
      expect(rows(list)).to eq(["  [x] ruby", "> [ ] rails", "  [x] rspec"])
      expect(press_keys(list, "page_down")).to eq(result.handled)
      expect(list.selected_index).to eq(2)
      expect(press_keys(list, "x")).to be_nil
    end

    it "submits the checked items in list order on enter, even none" do
      expect(press_keys(list, "enter")).to eq(result.submitted([]))

      press_keys(list, "down", "down", "space", "up", "up", "space")
      expect(list.selected_indices).to eq([2, 0]) # toggle order
      expect(press_keys(list, "enter")).to eq(result.submitted(%w[ruby rspec]))
    end

    it "caps the checks at max_selections, still unchecking at the cap" do
      capped = described_class.new(items: %w[ruby rails rspec], max_selections: 2)

      press_keys(capped, "space", "down", "space", "down", "space")
      expect(capped.selected_items).to eq(%w[ruby rails])

      press_keys(capped, "up", "space", "down", "space")
      expect(capped.selected_items).to eq(%w[ruby rspec])
    end
  end

  describe "mouse" do
    it "moves the highlight to the clicked row and toggles it" do
      expect(list.handle_mouse(mouse_at(2))).to eq(result.handled)
      expect([list.selected_index, list.selected_items]).to eq([2, %w[rspec]])

      list.handle_mouse(mouse_at(2))
      expect(list.selected_items).to eq([])
    end

    it "toggles the row drawn under the pointer once the list has scrolled" do
      long = described_class.new(items: (1..9).map { |n| "item #{n}" })
      press_keys(long, *Array.new(7, "down"))
      drawn = rows(long, height: 3)

      long.handle_mouse(mouse_at(0))
      expect(drawn.first).to end_with("item 6")
      expect(long.selected_items).to eq(["item 6"])
    end

    it "scrolls back instead of leaving blank rows once the items shrink or the pane grows" do
      long = described_class.new(items: (1..9).map { |n| "item #{n}" })
      press_keys(long, *Array.new(8, "down"))
      rows(long, height: 3) # scrolled to items 7-9

      long.items = (1..7).map { |n| "item #{n}" }
      expect(rows(long, height: 3)).to eq(["  [ ] item 5", "  [ ] item 6", "> [ ] item 7"])
      expect(rows(long, height: 7).first(2)).to eq(["  [ ] item 1", "  [ ] item 2"])
      long.handle_mouse(mouse_at(0))
      expect(long.selected_items).to eq(["item 1"])
    end

    it "ignores clicks past the last row, and moves without toggling on the wheel" do
      expect(list.handle_mouse(mouse_at(5))).to be_nil
      expect(list.handle_mouse(mouse_at(0, button: 65))).to eq(result.handled)
      expect([list.selected_index, list.selected_items]).to eq([1, []])
    end

    {right: 2, middle: 1}.each do |name, button|
      it "neither moves nor toggles on a #{name} click" do
        expect(list.handle_mouse(mouse_at(2, button: button))).to be_nil
        expect([list.selected_index, list.selected_items]).to eq([0, []])
      end
    end

    it "does not toggle on releases or drags" do
      expect(list.handle_mouse(mouse_at(1, button: 3, release: true))).to be_nil
      expect(list.handle_mouse(mouse_at(1, motion: true))).to be_nil
      expect(list.selected_items).to eq([])
    end
  end

  describe "data" do
    it "seeds the checks, dropping duplicates and out-of-range indices" do
      seeded = described_class.new(items: %w[ruby rails rspec], selected_indices: [2, "0", 2, 99, -1])

      expect([seeded.selected_indices, seeded.selected_items]).to eq([[2, 0], %w[ruby rspec]])
      expect(rows(seeded).last).to eq("  [x] rspec")
    end

    it "keeps the checks still inside new items, reclamping the highlight" do
      seeded = described_class.new(items: %w[ruby rails rspec], selected_indices: [0, 2])
      press_keys(seeded, "down", "down")

      seeded.items = %w[alpha beta]
      expect([seeded.selected_items, seeded.selected_index]).to eq([%w[alpha], 1])
    end

    it "handles an empty list: nothing to toggle, an empty submission" do
      empty = described_class.new(items: [])

      expect(press_keys(empty, "space")).to eq(result.handled)
      expect(press_keys(empty, "enter")).to eq(result.submitted([]))
      expect([empty.selected_indices, empty.handle_mouse(mouse_at(0))]).to eq([[], nil])
      expect(rows(empty)).to eq(["", "", ""])

      empty.items = %w[later]
      expect(press_keys(empty, "space", "enter")).to eq(result.submitted(%w[later]))
    end

    it "labels items with label:" do
      people = described_class.new(items: [{name: "Ada"}, {name: "Linus"}], label: ->(person) { person[:name] }, selected_indices: [1])

      expect(rows(people)).to eq(["> [ ] Ada", "  [x] Linus", ""])
      expect(press_keys(people, "enter")).to eq(result.submitted([{name: "Linus"}]))
    end

    it "draws on tiny areas without raising" do
      expect(screen_text(list, width: 0, height: 0)).to eq("")
      expect(screen_text(list, width: 1, height: 1)).to eq(">\n")
    end

    it "draws List's rows: tabs expanded, styled labels behind the checkbox" do
      line = RatatuiRuby::Text::Line.new(spans: [RatatuiRuby::Text::Span.new(content: "bold", style: {modifiers: [:bold]})])
      span = RatatuiRuby::Text::Span.new(content: "span")
      items = ["ruby", "rust", span].map { |content| RatatuiRuby::Widgets::ListItem.new(content: content, style: {fg: :green}) }
      mixed = described_class.new(items: ["a\tb", line, span, *items], selected_indices: [1, 4])

      expect(rows(mixed, width: 20, height: 6))
        .to eq(["> [ ] a       b", "  [x] bold", "  [ ] span", "  [ ] ruby", "  [x] rust", "  [ ] span"])
      expect(cell(mixed, 6, 1, width: 20).modifiers).to include(:bold)
      expect(cell(mixed, 6, 4, width: 20, height: 6).fg).to eq(:green)
    end

    it "pages by the drawn height and jumps home/end, as List does" do
      long = described_class.new(items: (1..9).map { |n| "item #{n}" })
      rows(long) # a 3-row pane: pages move 2 rows

      expect(press_keys(long, "page_down")).to eq(result.handled)
      expect(long.selected_index).to eq(2)
      press_keys(long, "end")
      expect(long.selected_index).to eq(8)
      press_keys(long, "home")
      expect(long.selected_index).to eq(0)
    end

    it "keeps the checks on their items while filter: narrows the rows, matching label:" do
      fruits = described_class.new(items: %w[apple banana cherry], filter: "an")
      expect(rows(fruits)).to eq(["> [ ] banana", "", ""])

      press_keys(fruits, "space")
      fruits.filter = ""
      expect(rows(fruits)).to eq(["> [ ] apple", "  [x] banana", "  [ ] cherry"])
      expect([fruits.selected_indices, fruits.selected_items]).to eq([[1], %w[banana]])

      people = described_class.new(items: [{name: "Ada"}, {name: "Linus"}], label: ->(person) { person[:name] }, filter: "lin")
      expect(press_keys(people, "space", "enter")).to eq(result.submitted([{name: "Linus"}]))
    end
  end

  describe "styling" do
    it "paints the highlighted row with the focus style while focused" do
      expect(cell(list, 4, 0).fg).to be_nil

      list.focused = true
      expect(cell(list, 4, 0)).to have_attributes(fg: :yellow, modifiers: include(:bold))
      expect(cell(list, 4, 1).fg).to be_nil
    end

    it "uses highlight_style, else the theme's :selected, without focus, and the theme's :title with it" do
      styled = described_class.new(items: %w[ruby rails], highlight_style: {fg: :green})
      expect(cell(styled, 4, 0).fg).to eq(:green)

      themed = described_class.new(items: %w[ruby rails], theme: nord)
      expect(cell(themed, 4, 0).bg).to eq(Ratacharm::Theme.style(nord, :selected).bg)
      themed.focused = true
      expect(cell(themed, 4, 0).fg).to eq(Ratacharm::Theme.style(nord, :title).fg)
    end
  end

  it "checks with space and clicks, submitting through on_submit end to end" do
    app = MultiSelectListSpecApp::Application.new
    frames = run_app(app, keystroke("space"), click(2, 3), release(2, 3), keystroke("enter"), width: 20, height: 4)

    expect(frames).to include(a_string_including("> [x] go")) # the click highlighted and checked it
    expect(frames.last).to include("log: chose=ruby+go")
  end
end
