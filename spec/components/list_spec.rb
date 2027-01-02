# frozen_string_literal: true

require "spec_helper"

RSpec.describe Ratacharm::Components::List do
  let(:result) { Charming::Components::Result }
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }
  let(:list) { described_class.new(items: %w[a b c]) }

  def key(name)
    Charming::Events::KeyEvent.new(key: name)
  end

  def click_at(y) = Charming::Events::MouseEvent.new(button: 0, x: 0, y: y)

  def numbered(count, prefix = "item ") = (1..count).map { |n| "#{prefix}#{n}" }

  def rows(component, width: 14, height: 3) = screen_text(component, width: width, height: height).lines.map(&:rstrip)

  def cell(component, x, y, width: 14, height: 3)
    headless(width, height) do
      Ratacharm::Renderer.new.render(component)
      RatatuiRuby.get_cell_at(x, y)
    end
  end

  it "starts on the first item and moves with clamping" do
    expect(list.selected_index).to eq(0)

    list.handle_key(key(:down))
    expect(list.selected_index).to eq(1)

    3.times { list.handle_key(key(:down)) }
    expect(list.selected_index).to eq(2) # clamped at the end

    list.handle_key(key(:up))
    expect(list.selected_index).to eq(1)
  end

  it "selects on enter" do
    list.handle_key(key(:down))

    expect(list.handle_key(key(:enter))).to eq(Charming::Components::Result.selected("b"))
  end

  it "selects the clicked row from pane-local coordinates" do
    click = Charming::Events::MouseEvent.new(button: 0, x: 0, y: 2)

    expect(list.handle_mouse(click)).to eq(Charming::Components::Result.handled)
    expect(list.selected_item).to eq("c")
  end

  it "ignores clicks past the last row and reclamps when items shrink" do
    expect(list.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 9))).to be_nil

    list.handle_key(key(:down))
    list.items = %w[only]
    expect(list.selected_index).to eq(0)
  end

  it "ignores clicks above its rows, scrolled or not" do
    expect(list.handle_mouse(click_at(-1))).to be_nil

    long = described_class.new(items: numbered(9))
    8.times { long.handle_key(key(:down)) }
    rows(long) # scrolled to items 7-9
    expect(long.handle_mouse(click_at(-1))).to be_nil
    expect(long.selected_item).to eq("item 9")
  end

  it "selects the clicked row through the scroll offset" do
    long = described_class.new(items: numbered(30))
    long.handle_key(key(:end))
    rows(long, height: 6) # scrolled to items 25-30

    expect(long.handle_mouse(click_at(0))).to eq(result.handled)
    expect(long.selected_item).to eq("item 25")
  end

  {right: 2, middle: 1}.each do |name, button|
    it "ignores a #{name} click" do
      expect(list.handle_mouse(click_at(2).with(button: button))).to be_nil
      expect(list.selected_item).to eq("a")
    end
  end

  it "activates the clicked item when activate_on_click is set" do
    activating = described_class.new(items: %w[a b c], activate_on_click: true)

    expect(activating.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 1)))
      .to eq(Charming::Components::Result.selected("b"))
  end

  it "moves the selection with the wheel" do
    wheel_down = Charming::Events::MouseEvent.new(button: 65, x: 0, y: 0)

    expect(list.handle_mouse(wheel_down)).to eq(Charming::Components::Result.handled)
    expect(list.selected_item).to eq("b")
  end

  it "jumps to the last and first item with end and home" do
    expect(list.handle_key(key(:end))).to eq(result.handled)
    expect(list.selected_item).to eq("c")

    expect(list.handle_key(key(:home))).to eq(result.handled)
    expect(list.selected_item).to eq("a")
  end

  it "pages by the drawn height less one row, by PAGE before the first draw" do
    long = described_class.new(items: numbered(40))
    long.handle_key(key(:page_down))
    expect(long.selected_index).to eq(described_class::PAGE)

    long.handle_key(key(:home))
    rows(long, height: 4)
    long.handle_key(key(:page_down))
    expect(rows(long, height: 4)).to eq(["  item 1", "  item 2", "  item 3", "> item 4"])
    long.handle_key(key(:page_down))
    expect(rows(long, height: 4)).to eq(["  item 4", "  item 5", "  item 6", "> item 7"]) # nothing skipped

    rows(long, height: 1)
    long.handle_key(key(:page_up))
    expect(long.selected_item).to eq("item 6")
  end

  it "scrolls back instead of leaving blank rows once the items shrink" do
    long = described_class.new(items: numbered(30))
    29.times { long.handle_key(key(:down)) }
    rows(long, height: 6) # scrolled to items 25-30

    long.items = numbered(8, "n")
    expect(rows(long, height: 6)).to eq(["  n3", "  n4", "  n5", "  n6", "  n7", "> n8"])

    long.items = %w[x y z]
    expect(rows(long, height: 6)).to eq(["  x", "  y", "> z", "", "", ""])
  end

  it "keeps the window when the items exactly fill the pane and the cursor moves up" do
    long = described_class.new(items: numbered(30))
    long.handle_key(key(:end))
    rows(long, height: 6) # scrolled to items 25-30

    long.handle_key(key(:up))
    expect(rows(long, height: 6)).to eq(["  item 25", "  item 26", "  item 27", "  item 28", "> item 29", "  item 30"])
  end

  it "scrolls back by the one row the pane grew, the highlight not on the last row, clicks following" do
    long = described_class.new(items: numbered(30))
    long.handle_key(key(:end))
    rows(long, height: 6) # scrolled to items 25-30
    3.times { long.handle_key(key(:up)) }

    # On a taller screen, which does not cut what the list draws below its pane.
    drawn = draw_text(width: 14, height: 9) { |frame, area| long.draw(frame, area.with(height: 7)) }
    expect(drawn.lines.map(&:rstrip)).to eq(["  item 24", "  item 25", "  item 26", "> item 27", "  item 28", "  item 29", "  item 30", "", ""])
    long.handle_mouse(click_at(0))
    expect(long.selected_item).to eq("item 24")
  end

  it "scrolls back at the next draw when the pane has no width as it grows" do
    long = described_class.new(items: numbered(30))
    long.handle_key(key(:end))
    rows(long, height: 6) # scrolled to items 25-30
    3.times { long.handle_key(key(:up)) }

    draw_text(width: 14, height: 7) { |frame, area| long.draw(frame, area.with(width: 0)) }
    expect(rows(long, height: 7)).to eq(["  item 24", "  item 25", "  item 26", "> item 27", "  item 28", "  item 29", "  item 30"])
  end

  it "draws once per frame, and once more only when it scrolls back" do
    draws = lambda do |component, times|
      count = 0
      draw_text(width: 14, height: 7) do |frame, area|
        allow(frame).to receive(:render_stateful_widget).and_wrap_original { |draw, *args| (count += 1) && draw.call(*args) }
        times.times { component.draw(frame, area) }
      end
      count
    end
    expect(draws.call(list, 3)).to eq(3)

    long = described_class.new(items: numbered(30))
    long.handle_key(key(:end))
    rows(long, height: 6) # scrolled to items 25-30
    expect(draws.call(long, 3)).to eq(4)
  end

  it "leaves the cells of the pane as they are when it scrolls back" do
    state = RatatuiRuby::ListState.new(29)
    drawn = draw_text(width: 6, height: 3) do |frame, area|
      frame.render_stateful_widget(RatatuiRuby::Widgets::List.new(items: numbered(30, "")), area.with(height: 2), state)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "behind\nbehind\nbehind"), area)
      described_class.rewind(frame, area, state, 30)
    end

    expect([state.offset, state.selected]).to eq([27, 29])
    expect(drawn).to eq("behind\n" * 3)
  end

  it "pages, ends and rewinds in a pane taller than the screen as in a pane the screen's height" do
    walk = lambda do |pane_height|
      long = described_class.new(items: numbered(30))
      pane = RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 14, height: pane_height)
      drawn = -> { draw_text(width: 14, height: 6) { |frame, _| long.draw(frame, pane) } }
      drawn.call
      %i[page_down page_down end up up up up up up page_up].map { |name| long.handle_key(key(name)) && [long.selected_index, drawn.call] }
    end

    expect(walk.call(10)).to eq(walk.call(6))
  end

  it "expands hard tabs in labels to 8-column stops" do
    columns = described_class.new(items: ["name\tsize", "a.txt\t12"])

    expect(rows(columns, width: 20, height: 2)).to eq(["> name    size", "  a.txt   12"])
  end

  # ratatui raised TypeError on such a row (expected String, Text::Span ..., got "caf\xC3\xA9").
  it "draws items read in a C locale or as bytes as UTF-8, filters them and selects the original item" do
    read = String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII) # File.read in a C locale
    bytes = "\xC3\xA9t\xC3\xA9".b # ENV, File.binread
    mixed = described_class.new(items: [read, bytes])

    expect(rows(mixed, height: 2)).to eq(["> café", "  été"])
    mixed.handle_key(key(:down))
    expect(mixed.selected_item).to equal(bytes)

    filtered = described_class.new(items: [read, bytes, "tea"], filter: "é")
    expect(rows(filtered, height: 3)).to eq(["> été", "  café", ""]) # best match first
    expect(filtered.selected_item).to equal(bytes)
  end

  it "draws styled ListItem, Line and Span items as they are" do
    styled = described_class.new(items: [
      RatatuiRuby::Widgets::ListItem.new(content: "error.log", style: {fg: :red}),
      RatatuiRuby::Text::Line.new(spans: [RatatuiRuby::Text::Span.new(content: "warn.log")]),
      RatatuiRuby::Text::Span.new(content: "info.log", style: {fg: :blue})
    ])

    expect(rows(styled)).to eq(["> error.log", "  warn.log", "  info.log"])
    expect([cell(styled, 2, 0).fg, cell(styled, 2, 2).fg]).to eq(%i[red blue])
  end

  describe "Charming's options" do
    it "starts on selected_index:, clamped into the items" do
      expect(described_class.new(items: %w[a b c], selected_index: 2).selected_item).to eq("c")
      expect(described_class.new(items: %w[a b c], selected_index: 9).selected_item).to eq("c")
      expect(described_class.new(items: %w[a b c], selected_index: -1).selected_item).to eq("a")
      expect(described_class.new(items: [], selected_index: 2).selected_index).to be_nil
    end

    it "reads label: nil as to_s" do
      expect(rows(described_class.new(items: [:sym, 42], label: nil))).to eq(["> sym", "  42", ""])
    end

    it "turns the j/k keys off with keymap: nil" do
      arrows = described_class.new(items: %w[a b c], keymap: nil)

      expect([arrows.handle_key(key(:j)), arrows.handle_key(key(:k))]).to eq([nil, nil])
      expect(arrows.handle_key(key(:down))).to eq(result.handled)
      expect(arrows.selected_item).to eq("b")
      expect(list.handle_key(key(:j))).to eq(result.handled) # :vim by default
    end

    it "narrows the items with filter:, best match first; keys, clicks and enter follow the filtered view" do
      fruits = described_class.new(items: %w[apple banana grape pineapple cherry], selected_index: 4, filter: "ap")

      expect([fruits.items, fruits.selected_item]).to eq([%w[apple grape pineapple], "pineapple"])
      expect(rows(fruits)).to eq(["  apple", "  grape", "> pineapple"])
      fruits.handle_mouse(click_at(1))
      expect(fruits.handle_key(key(:enter))).to eq(result.selected("grape"))

      fruits.filter = "an"
      expect([fruits.filter, fruits.items, fruits.selected_item]).to eq(["an", %w[banana], "banana"])
      fruits.items = %w[mango melon]
      expect(fruits.items).to eq(%w[mango])
      fruits.filter = nil
      expect(fruits.items).to eq(%w[mango melon])
    end
  end

  it "filters styled labels by the text they show, not by their class or style" do
    span = ->(content) { RatatuiRuby::Text::Span.new(content: content, style: {fg: :red}) }
    logs = [
      RatatuiRuby::Widgets::ListItem.new(content: "error.log", style: {fg: :red}),
      RatatuiRuby::Text::Line.new(spans: [span["warn"], ".log"]),
      span["info.log"],
      RatatuiRuby::Widgets::ListItem.new(content: span["life span"])
    ]
    found = ->(query) { described_class.new(items: logs, filter: query).items }

    expect([found["style"], found["content"], found["Text"]]).to eq([[], [], []])
    expect(found["Span"]).to eq([logs[3]])
    expect(found["nl"]).to eq([logs[1], logs[2]]) # across the spans of the Line
    expect(found["error"].first).to equal(logs[0])
  end

  describe "styling" do
    it "paints the highlight with the focus style while focused, else highlight_style or the theme's :selected" do
      expect(cell(list, 2, 0).fg).to be_nil # ratatui's plain highlight without a theme
      list.focused = true
      expect(cell(list, 2, 0)).to have_attributes(fg: :yellow, modifiers: include(:bold))

      themed = described_class.new(items: %w[a b], theme: nord)
      expect(cell(themed, 2, 0).bg).to eq(Ratacharm::Theme.style(nord, :selected).bg)
      themed.focused = true
      expect(cell(themed, 2, 0).fg).to eq(Ratacharm::Theme.style(nord, :title).fg)

      expect(cell(described_class.new(items: %w[a b], highlight_style: {fg: :green}, theme: nord), 2, 0).fg).to eq(:green)
    end
  end

  it "draws on tiny areas without raising" do
    expect(screen_text(list, width: 0, height: 0)).to eq("")
    expect(screen_text(list, width: 1, height: 1)).to eq(">\n")
  end
end
