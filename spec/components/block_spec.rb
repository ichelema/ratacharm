# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/block"

module BlockSpec
  Rect = RatatuiRuby::Layout::Rect

  # A TextInput framed by a Block in a 3-row pane under a log line. "q" is a
  # bound key: typing it proves captures_text? reaches through the Block.
  class ShowView < Ratacharm::View
    def panes(area) = {name: Rect.new(x: 0, y: 1, width: area.width, height: 3)}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      name.draw(frame, panes(area)[:name])
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    key "q", :mark_q
    on_submit :name, :submitted
    slot(:name) { Ratacharm::Components::Block.new(child: Ratacharm::Components::TextInput.new, title: "Name") }

    def show = draw(ShowView.new(name: name, log: @log))

    def mark_q = (@log = "q bound") && show

    def submitted(value) = (@log = "submit=#{value}") && show
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::Block do
  let(:result) { Charming::Components::Result }
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }
  let(:list) { Ratacharm::Components::List.new(items: %w[alpha beta gamma delta]) }
  let(:block) { described_class.new(child: list, title: "Pick") }

  def rows(text) = text.lines.map(&:chomp)

  def pane_click(x, y) = Charming::Events::MouseEvent.new(button: 0, x: x, y: y)

  def key(name) = Charming::Events::KeyEvent.new(key: name)

  describe "drawing" do
    it "frames the child inside a rounded border with the title on top" do
      expect(rows(screen_text(block, width: 12, height: 4))).to eq([
        "╭Pick──────╮",
        "│> alpha   │",
        "│  beta    │",
        "╰──────────╯"
      ])
      expect(block.child).to equal(list)
    end

    it "covers its whole pane over the text behind while what it frames is open, and only then" do
      select = Ratacharm::Components::Select.new(options: %w[a])
      framed = described_class.new(child: select)
      over_text = lambda do
        headless(8, 4) do
          RatatuiRuby.draw do |frame|
            frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: (["X" * 8] * 4).join("\n")), frame.area)
            framed.draw(Ratacharm::ClippedFrame.new(frame), frame.area)
          end
          rows(RatatuiRuby.get_buffer_content)
        end
      end
      expect(over_text.call).to eq(["╭──────╮", "│a ▾XXX│", "│XXXXXX│", "╰──────╯"])

      select.handle_key(key(:enter))
      expect(over_text.call).to eq(["╭──────╮", "│a ▴   │", "│> a   │", "╰──────╯"])
    end

    it "keeps the theme's background on the rows it covers and its child leaves blank" do
      select = Ratacharm::Components::Select.new(options: %w[a])
      framed = described_class.new(child: select)
      select.handle_key(key(:enter))
      framed.app_theme = nord

      headless(8, 5) do
        RatatuiRuby.draw { |frame| framed.draw(Ratacharm::ClippedFrame.new(frame), frame.area) }
        expect(RatatuiRuby.get_cell_at(3, 3).bg).to eq(Ratacharm::Theme.style(nord, :text).bg) # below the one option
      end
    end

    it "passes border type, title alignment and a single border symbol through" do
      framed = described_class.new(child: Ratacharm::Components::TextInput.new(value: "hi"),
        title: "Top", borders: :all, border_type: :plain, title_alignment: :center)

      expect(rows(screen_text(framed, width: 11, height: 3))).to eq(["┌───Top───┐", "│hi       │", "└─────────┘"])
    end

    it "pads the child inside the border" do
      padded = described_class.new(child: Ratacharm::Components::TextInput.new(value: "hi"), padding: 1)

      expect(rows(screen_text(padded, width: 8, height: 5))[2]).to eq("│ hi   │")
    end

    it "keeps the title row free when there is no top border" do
      sides = described_class.new(child: Ratacharm::Components::TextInput.new(value: "hi"), title: "T", borders: %i[left right])

      expect(rows(screen_text(sides, width: 10, height: 3))).to eq(["│T       │", "│hi      │", "│        │"])
    end

    it "re-reads a callable title on every draw, the child row following it" do
      count = 1
      live = described_class.new(child: Ratacharm::Components::TextInput.new(value: "hi"), title: -> { "Inbox (#{count})" })
      expect(rows(screen_text(live, width: 12, height: 3)).first).to eq("╭Inbox (1)─╮")

      count = 2
      expect(rows(screen_text(live, width: 12, height: 3)).first).to eq("╭Inbox (2)─╮")

      untitled = described_class.new(child: Ratacharm::Components::TextInput.new(value: "hi"), title: -> {}, borders: [:left])
      expect(rows(screen_text(untitled, width: 4, height: 2))).to eq(["│hi ", "│   "])
    end

    # ratatui drops "\t" in a title.
    it "expands tabs in a title, callable ones included" do
      expect(rows(screen_text(described_class.new(child: list, title: "a\tb"), width: 12, height: 4)).first).to eq("╭a       b─╮")

      live = described_class.new(child: list, title: -> { "a\tb" })
      expect(rows(screen_text(live, width: 12, height: 4)).first).to eq("╭a       b─╮")
    end

    # A title is one row: ratatui drops its "\n", and the tab stop counts from the start of the row.
    it "counts the tab stops of a title past a line break" do
      expect(rows(screen_text(described_class.new(child: list, title: "a\nb\tc"), width: 12, height: 4)).first).to eq("╭ab      c─╮")
    end

    # ratatui raised EncodingError on such a title.
    it "draws a title read in a C locale or as bytes as UTF-8" do
      child = Ratacharm::Components::TextInput.new(value: "hi")
      read = described_class.new(child: child, title: String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII)) # File.read in a C locale
      expect(rows(screen_text(read, width: 12, height: 3)).first).to eq("╭café──────╮")

      bytes = described_class.new(child: child, title: -> { "\xC3\xA9t\xC3\xA9".b }) # ENV, File.binread
      expect(rows(screen_text(bytes, width: 12, height: 3)).first).to eq("╭été───────╮")
    end

    it "frames a plain View, which takes no focus or app theme" do
      view = Class.new(Ratacharm::View) { def draw(frame, area) = frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "stats"), area) }.new
      framed = described_class.new(child: view, title: "S")
      framed.focused = true # what ControllerHelpers#draw does on every draw
      framed.app_theme = nil

      expect(rows(screen_text(framed, width: 9, height: 3))).to eq(["╭S──────╮", "│stats  │", "╰───────╯"])
      expect([framed.captures_text?, framed.handle_key(key(:enter)), framed.handle_mouse(pane_click(1, 1)),
        framed.handle_paste(Charming::Events::PasteEvent.new(text: "x"))]).to eq([false, nil, nil, nil])
    end

    it "never raises on tiny areas and never hands its child an empty rect" do
      strict = Class.new(Ratacharm::View) do
        def draw(_frame, area) = (raise "drawn into #{area.width}x#{area.height}" if area.empty?)
      end.new
      sizes = [[0, 0, 0, 0], [3, 3, 0, 0], [0, 0, 1, 1], [0, 0, 2, 2], [0, 0, 3, 3], [0, 0, 4, 4]]

      [Ratacharm::Components::TextInput.new(value: "x"), strict].each do |child|
        framed = described_class.new(child: child, padding: 1)
        framed.focused = true # a focused TextInput also places the cursor
        sizes.each do |x, y, width, height|
          expect {
            draw_text(width: 3, height: 3) { |frame, _| framed.draw(frame, BlockSpec::Rect.new(x: x, y: y, width: width, height: height)) }
          }.not_to raise_error
        end
      end
    end
  end

  describe "focus and theme" do
    def cell(component, x, y, width: 12, height: 4)
      headless(width, height) do
        Ratacharm::Renderer.new.render(component)
        RatatuiRuby.get_cell_at(x, y)
      end
    end

    it "paints the border with the focus style while focused and focuses the child" do
      expect(cell(block, 0, 0).fg).to be_nil

      block.focused = true
      border = cell(block, 0, 0)

      expect([border.fg, border.modifiers]).to eq([:yellow, [:bold]])
      expect(list.focused).to be true

      block.focused = false
      expect(list.focused).to be false
    end

    it "uses the theme's border and title tokens and hands the app theme to the child" do
      block.app_theme = nord

      expect(cell(block, 0, 1).fg).to eq(Ratacharm::Theme.style(nord, :border).fg)
      expect(cell(block, 1, 0).fg).to eq(Ratacharm::Theme.style(nord, :title).fg)
      expect(list.theme).to equal(nord)

      block.focused = true
      expect(cell(block, 0, 1).fg).to eq(Ratacharm::Theme.style(nord, :title).fg)
    end
  end

  describe "events" do
    before { screen_text(block, width: 20, height: 6) } # the child rect comes from the last draw

    it "selects the clicked List row, translating pane-local into child-local coordinates" do
      expect(block.handle_mouse(pane_click(3, 3))).to eq(result.handled)
      expect(list.selected_item).to eq("gamma")
    end

    it "does nothing for events on the frame" do
      [[0, 2], [19, 2], [5, 0], [5, 5]].each do |x, y|
        expect(block.handle_mouse(pane_click(x, y))).to be_nil
      end
      expect(block.handle_mouse(Charming::Events::MouseEvent.new(button: 65, x: 0, y: 1))).to be_nil
      expect(list.selected_item).to eq("alpha")
    end

    it "translates through the padding as well" do
      padded = described_class.new(child: list, padding: 1)
      screen_text(padded, width: 20, height: 8)

      expect(padded.handle_mouse(pane_click(1, 1))).to be_nil # padding is frame too
      expect(padded.handle_mouse(pane_click(2, 3))).to eq(result.handled)
      expect(list.selected_item).to eq("beta")
    end

    it "ignores the mouse until it has been drawn" do
      expect(described_class.new(child: list).handle_mouse(pane_click(1, 1))).to be_nil
    end

    it "forwards keys to the child and lets its Results bubble unchanged" do
      expect(block.handle_key(key(:down))).to eq(result.handled)
      expect(block.handle_key(key(:enter))).to eq(result.selected("beta"))
      expect(block.handle_key(key(:x))).to be_nil
    end

    it "routes text capture and pastes to a text child only" do
      input = Ratacharm::Components::TextInput.new
      framed = described_class.new(child: input)

      expect(framed.captures_text?).to be true
      expect(framed.handle_paste(Charming::Events::PasteEvent.new(text: "hi"))).to eq(result.handled)
      expect(input.value).to eq("hi")

      expect(block.captures_text?).to be false
      expect(block.handle_paste(Charming::Events::PasteEvent.new(text: "hi"))).to be_nil
    end

    it "is open while what it frames is" do
      select = Ratacharm::Components::Select.new(options: %w[a b])
      framed = described_class.new(child: select)

      expect(framed).not_to be_open
      select.handle_key(key(:enter))
      expect(framed).to be_open
      expect(described_class.new(child: Ratacharm::View.new)).not_to be_open
    end

    it "paints the background the view laid over its whole pane while open, as its dropdown does" do
      select = Ratacharm::Components::Select.new(options: %w[red green])
      framed = described_class.new(child: select)
      select.handle_key(key(:enter))
      view = Class.new(Ratacharm::View) { def draw(frame, _area) = framed.draw(frame, RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 20, height: framed.height)) }
      background = headless(30, 6) do
        Ratacharm::Renderer.new.render(view.new(framed: framed, theme: Charming::UI::Theme.new({text: {background: :blue}})))
        (0...framed.height).map { |y| RatatuiRuby.get_cell_at(10, y).bg }
      end

      expect(background).to eq([:blue] * framed.height)
    end

    it "covers its pane while open with its theme's whole :text style, as the view paints the screen" do
      select = Ratacharm::Components::Select.new(options: %w[red green])
      framed = described_class.new(child: select, theme: Charming::UI::Theme.new({text: {background: :blue, underline: true}}))
      select.handle_key(key(:enter))
      empty = headless(30, 6) do
        Ratacharm::Renderer.new.render(->(frame) { framed.draw(frame, RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 20, height: framed.height)) })
        RatatuiRuby.get_cell_at(18, 1) # inside the frame, beside the field
      end

      expect(empty).to have_attributes(bg: :blue, modifiers: include(:underlined))
    end
  end

  it "sizes a self-sizing child's pane with the frame rows added" do
    form = Ratacharm::Components::Form.new(fields: [{name: :title, label: "Title", input: Ratacharm::Components::TextInput.new}])

    expect(described_class.new(child: form).height).to eq(form.height + 2)
    expect(described_class.new(child: form, padding: 1).height).to eq(form.height + 4)
    expect(described_class.new(child: form, borders: [:bottom], title: "x").height).to eq(form.height + 2)
    expect(described_class.new(child: form, borders: []).height).to eq(form.height)
  end

  it "gives the frame rows alone for a child without a height it can count" do
    [Ratacharm::View.new, Ratacharm::View.new(height: nil), Ratacharm::View.new(height: "50%"),
      Ratacharm::View.new(height: 2.5), Class.new(Ratacharm::View) { def height(width) = width }.new,
      Class.new(Ratacharm::View) { def height(width, pad = 0) = width + pad }.new].each do |child|
      expect(described_class.new(child: child).height).to eq(2)
      expect(described_class.new(child: child, padding: 1).height).to eq(4)
    end
  end

  it "adds the frame rows to a height read from an assign or with an optional argument" do
    optional = Class.new(Ratacharm::View) { def height(width = nil) = width || 3 }

    expect(described_class.new(child: Ratacharm::View.new(height: 5)).height).to eq(7)
    expect(described_class.new(child: optional.new).height).to eq(5)
  end

  describe "at the bottom of the screen" do
    def screen(height) = BlockSpec::Rect.new(x: 0, y: 0, width: 24, height: height)

    def at(y) = BlockSpec::Rect.new(x: 0, y: y, width: 24, height: 1)

    def above(y, height) = Ratacharm::Component::DropdownAbove.new(x: 0, y: y, width: 24, height: height)

    def opened_select(options = %w[red green blue]) = opened(Ratacharm::Components::Select.new(options: options))

    def opened(component)
      component.handle_key(key(:enter))
      component
    end

    # The Select in the third field, on the form's row 7.
    def city_form(options = %w[red green blue], *after)
      Ratacharm::Components::Form.new(fields: [
        {name: :name, input: Ratacharm::Components::TextInput.new(value: "Ada")},
        {name: :city, input: Ratacharm::Components::TextInput.new(value: "Rome")},
        {name: :color, input: Ratacharm::Components::Select.new(options: options)},
        *after
      ])
    end

    def opened_form(form = city_form)
      2.times { form.handle_key(key(:tab)) }
      opened(form)
    end

    def drawn(component, pane, height, background: nil)
      text = draw_text(width: 24, height: height) do |frame, area|
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: Array.new(height, background * 24).join("\n")), area) if background
        component.draw(frame, pane)
      end
      text.lines.map(&:rstrip)
    end

    it "opens a Select in the last rows above its field, the whole frame grown upward, and picks on clicks inside it" do
      select = opened_select
      block = described_class.new(child: select, title: "Color")
      block.screen_area = screen(10)
      height = block.height
      pane = block.rect(at(7))

      expect(drawn(block, pane, 10)).to eq([
        "", "", "", "",
        "╭Color─────────────────╮",
        "│> red                 │",
        "│  green               │",
        "│  blue                │",
        "│red ▴                 │",
        "╰──────────────────────╯"
      ])
      expect(pane).to eq(above(4, 6))
      expect(pane.field_y).to eq(8)
      expect(block.height).to eq(height)

      expect(block.handle_mouse(pane_click(4, 6 - pane.y))).to eq(result.selected("green"))
      expect(select.selected_option).to eq("green")

      select.handle_key(key(:enter))
      drawn(block, pane, 10)
      expect(block.handle_mouse(pane_click(4, 8 - pane.y))).to eq(result.handled) # the field row closes
      expect(block).not_to be_open

      select.handle_key(key(:enter))
      drawn(block, pane, 10)
      [[0, 4], [23, 6], [12, 9]].each do |x, y|
        expect(block.handle_mouse(pane_click(x, y - pane.y))).to be_nil # top border, right border, bottom border
      end
      expect(block).to be_open
    end

    it "counts the frame rows when choosing the list's side: a row short opens above, enough keeps it below" do
      above = opened_select(%w[a b])
      block = described_class.new(child: above)
      block.screen_area = screen(8)
      pane = block.rect(at(4))

      expect(drawn(block, pane, 8)).to eq([
        "", "",
        "╭──────────────────────╮",
        "│> a                   │",
        "│  b                   │",
        "│a ▴                   │",
        "╰──────────────────────╯",
        ""
      ])
      expect(pane).to eq(above(2, 5))
      expect(pane.field_y).to eq(5)

      below = opened_select(%w[a b])
      block = described_class.new(child: below)
      block.screen_area = screen(9)
      below_pane = block.rect(at(4))

      expect(drawn(block, below_pane, 9)).to eq([
        "", "", "", "",
        "╭──────────────────────╮",
        "│a ▴                   │",
        "│> a                   │",
        "│  b                   │",
        "╰──────────────────────╯"
      ])
      expect(below_pane).to eq(at(4).with(height: block.height))
    end

    it "opens a Form's Select above the field inside a Block, its fields and frame in place" do
      form = opened_form
      block = described_class.new(child: form, title: "Profile")
      block.screen_area = screen(11)
      pane = block.rect(at(0))

      expect(drawn(block, pane, 11)).to eq([
        "╭Profile───────────────╮",
        "│Name                  │",
        "│  Ada                 │",
        "│                      │",
        "│City                  │",
        "│  > red               │",
        "│    green             │",
        "│    blue              │",
        "│  red ▴               │",
        "│                      │",
        "╰──────────────────────╯"
      ])
      expect(pane).to eq(above(0, 11))
      expect(pane.field_y).to eq(8)

      expect(block.handle_mouse(pane_click(4, 6))).to eq(result.handled)
      expect(form.values[:color]).to eq("green")
    end

    it "draws a Block above the list from row 0 with a negative y, as the closed one" do
      block = described_class.new(child: opened_form, title: "Profile")
      block.screen_area = screen(10)

      expect(drawn(block, block.rect(at(-2)), 10)).to eq([
        "╭Profile───────────────╮",
        "│Name                  │",
        "│  Ada                 │",
        "│                      │",
        "│City                  │",
        "│  > red               │",
        "│    green             │",
        "│    blue              │",
        "│  red ▴               │",
        "╰──────────────────────╯"
      ])
    end

    it "ends the pane where the closed one ends, with a negative y too" do
      [-2, 0].each do |y|
        form = city_form(%w[red green blue gold black], {name: :notes, input: Ratacharm::Components::TextInput.new})
        block = described_class.new(child: described_class.new(child: form))
        block.screen_area = screen(15)
        closed = block.rect(at(y))
        opened_form(form)

        expect(block.rect(at(y))).to eq(above(0, closed.bottom))
      end
    end

    it "keeps the bottom border on a frame shorter than the screen rect saw, the list cut above it" do
      block = described_class.new(child: opened_form, title: "Profile")
      block.screen_area = screen(11)

      expect(drawn(block, block.rect(at(0)), 8)).to eq([
        "╭Profile───────────────╮",
        "│Name                  │",
        "│  Ada                 │",
        "│                      │",
        "│City                  │",
        "│  > red               │",
        "│    green             │",
        "╰──────────────────────╯"
      ])
    end

    it "opens above the field through nested Blocks, each frame grown with the list" do
      select = opened_select
      inner = described_class.new(child: select, title: "Inner")
      outer = described_class.new(child: inner, title: "Outer")
      outer.screen_area = screen(10)
      pane = outer.rect(at(5))

      expect(drawn(outer, pane, 10)).to eq([
        "", "",
        "╭Outer─────────────────╮",
        "│╭Inner───────────────╮│",
        "││> red               ││",
        "││  green             ││",
        "││  blue              ││",
        "││red ▴               ││",
        "│╰────────────────────╯│",
        "╰──────────────────────╯"
      ])
      expect(pane).to eq(above(2, 8))
      expect(pane.field_y).to eq(7)

      expect(outer.handle_mouse(pane_click(4, 5 - pane.y))).to eq(result.selected("green"))
      expect(select.selected_option).to eq("green")
    end

    it "counts the title row of a Block without a top border in its frame" do
      select = opened_select
      block = described_class.new(child: select, title: "T", borders: %i[left right bottom])
      block.screen_area = screen(8)
      pane = block.rect(at(5))

      expect(drawn(block, pane, 8)).to eq([
        "", "",
        "│T                     │",
        "│> red                 │",
        "│  green               │",
        "│  blue                │",
        "│red ▴                 │",
        "╰──────────────────────╯"
      ])
      expect(pane).to eq(above(2, 6))
      expect(pane.field_y).to eq(6)

      expect(block.handle_mouse(pane_click(4, 4 - pane.y))).to eq(result.selected("green"))
    end

    it "counts the padding rows and columns of a Block when the list opens above" do
      select = opened_select
      block = described_class.new(child: select, title: "Color", padding: 1)
      block.screen_area = screen(10)
      pane = block.rect(at(5))

      expect(drawn(block, pane, 10)).to eq([
        "", "",
        "╭Color─────────────────╮",
        "│                      │",
        "│ > red                │",
        "│   green              │",
        "│   blue               │",
        "│ red ▴                │",
        "│                      │",
        "╰──────────────────────╯"
      ])
      expect(pane).to eq(above(2, 8))
      expect(pane.field_y).to eq(7)

      expect(block.handle_mouse(pane_click(4, 5 - pane.y))).to eq(result.selected("green"))
      expect(select.selected_option).to eq("green")
    end

    it "opens an Autocomplete's suggestions above the field in a padded Block, covering the text behind in the padding" do
      ac = Ratacharm::Components::Autocomplete.new(suggestions: %w[ruby rust go])
      block = described_class.new(child: ac, title: "Lang", padding: 1)
      block.screen_area = screen(10)
      height = block.height
      pane = block.rect(at(5))

      expect(drawn(block, pane, 10, background: "X")).to eq([
        "XXXXXXXXXXXXXXXXXXXXXXXX", "XXXXXXXXXXXXXXXXXXXXXXXX",
        "╭Lang──────────────────╮",
        "│                      │",
        "│ > ruby               │",
        "│   rust               │",
        "│   go                 │",
        "│                      │",
        "│                      │",
        "╰──────────────────────╯"
      ])
      expect(pane).to eq(above(2, 8))
      expect(pane.field_y).to eq(7)
      expect(block.height).to eq(height)

      expect(block.handle_mouse(pane_click(4, 5 - pane.y))).to eq(result.submitted("rust"))
    end

    it "gives the pane of height for a child whose rect is no dropdown or takes another number of arguments, or without a screen" do
      toast = Ratacharm::Components::Toast.new(message: "saved")
      block = described_class.new(child: toast)
      block.screen_area = screen(10)
      expect(block.rect(at(5))).to eq(at(5).with(height: block.height))

      no_arg = Class.new(Ratacharm::Component) do
        def height = 3

        def rect = BlockSpec::Rect.new(x: 0, y: 0, width: 1, height: 1)
      end.new
      two_args = Class.new(Ratacharm::Component) do
        def height = 3

        def rect(_field, _extra) = BlockSpec::Rect.new(x: 0, y: 0, width: 1, height: 1)
      end.new
      [no_arg, two_args].each do |child|
        framed = described_class.new(child: child)
        framed.screen_area = screen(10)
        expect(framed.rect(at(5))).to eq(at(5).with(height: framed.height))
      end

      select = opened_select
      unsized = described_class.new(child: select)
      expect(unsized.rect(at(5))).to eq(at(5).with(height: unsized.height))
    end
  end

  describe "end to end" do
    let(:app) { BlockSpec::Application.new }

    it "types through the Block ahead of key bindings, pastes, and submits" do
      frames = run_app(app, *type("qhi"), paste("!"), keystroke("enter"), width: 30, height: 5)

      expect(rows(frames.first)[1]).to start_with("╭Name")
      expect(frames.last).to include("log: submit=qhi!")
    end

    it "places the child's cursor from a click inside the frame" do
      frames = run_app(app, *type("abc"), click(2, 2), release(2, 2), *type("X"), keystroke("enter"), width: 30, height: 5)

      expect(frames.last).to include("log: submit=aXbc")
    end
  end
end
