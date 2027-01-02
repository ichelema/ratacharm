# frozen_string_literal: true

require "spec_helper"

# examples/select plus a Button in the ring and a "q" content binding.
module SelectSpec
  Rect = RatatuiRuby::Layout::Rect
  COLORS = %w[red green blue yellow magenta cyan].freeze

  class ShowView < Ratacharm::View
    def panes(_area)
      {color: Rect.new(x: 2, y: 1, width: 24, height: color.height), ok: Rect.new(x: 30, y: 1, width: 6, height: 1)}
    end

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      color.draw(frame, panes(area)[:color])
      ok.draw(frame, panes(area)[:ok])
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    focus_ring :color, :ok
    key "q", :mark
    on_select :color, :pick
    slot(:color) { Ratacharm::Components::Select.new(options: COLORS) }
    slot(:ok) { Ratacharm::Components::Button.new(label: "[ok]") }

    def show
      @log ||= []
      draw ShowView.new(color: color, ok: ok, log: "#{@log.join(",")} focus=#{focus.current}")
    end

    def mark = (@log << "q") && show

    def pick(option) = (@log << "pick=#{option}") && show
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::Select do
  let(:result) { Charming::Components::Result }
  let(:select) { described_class.new(options: %w[red green blue]) }

  def pane_click(y, button: 0) = Charming::Events::MouseEvent.new(button: button, x: 1, y: y)

  def wheel(button) = Charming::Events::MouseEvent.new(button: button, x: 1, y: 1)

  def highlighted(component, height: 4) = screen_text(component, width: 12, height: height)[/> (\w+)/, 1]

  describe "keys" do
    it "opens on enter or space, moves with arrows, j/k and home/end, and picks with enter" do
      expect(select.handle_key(key_event("space"))).to eq(result.handled)
      expect(select).to be_open

      select.handle_key(key_event("end"))
      expect(highlighted(select)).to eq("blue")
      select.handle_key(key_event("k"))
      expect(highlighted(select)).to eq("green")
      select.handle_key(key_event("up"))
      expect(highlighted(select)).to eq("red")
      select.handle_key(key_event("end"))
      select.handle_key(key_event("home"))
      select.handle_key(key_event("j"))
      expect(select.handle_key(key_event("enter"))).to eq(result.selected("green"))
      expect([select.open?, select.selected_option]).to eq([false, "green"])

      select.handle_key(key_event("enter"))
      expect(highlighted(select)).to eq("green") # reopens on the selection
    end

    it "captures text only while open, swallowing it there" do
      expect(select.captures_text?).to be false
      expect(select.handle_key(key_event("q"))).to be_nil

      select.handle_key(key_event("enter"))
      expect(select.captures_text?).to be true
      expect(select.handle_key(key_event("q"))).to eq(result.handled)
      expect(select.handle_key(key_event("ctrl+x"))).to eq(result.handled)
    end

    it "closes on escape, on tab (left unhandled so the focus moves on), and on close" do
      select.handle_key(key_event("enter"))
      expect(select.handle_key(key_event("escape"))).to eq(result.handled)
      expect(select).not_to be_open

      select.handle_key(key_event("enter"))
      expect(select.handle_key(key_event("tab"))).to be_nil
      expect(select).not_to be_open

      select.handle_key(key_event("enter"))
      expect(select.close).to eq(result.handled)
      expect([select.open?, select.selected_option]).to eq([false, "red"])
    end
  end

  describe "mouse" do
    it "opens on a click, picks the clicked option, and closes on the field row" do
      expect(select.handle_mouse(pane_click(0))).to eq(result.handled)
      expect(select.handle_mouse(pane_click(0))).to eq(result.handled)
      expect(select).not_to be_open

      select.handle_mouse(pane_click(0))
      expect(select.handle_mouse(pane_click(3))).to eq(result.selected("blue"))
      expect(select).not_to be_open
    end

    it "takes no right or middle click: it neither opens, closes nor picks" do
      [2, 1].each do |button| # right, middle
        expect(select.handle_mouse(pane_click(0, button: button))).to be_nil
        expect(select).not_to be_open
      end

      select.handle_mouse(pane_click(0))
      clicked_rows = [0, 2, 3, 4] # field, green, blue, past the last
      [2, 1].each do |button|
        clicked_rows.each { |y| expect(select.handle_mouse(pane_click(y, button: button))).to be_nil }
      end
      expect([select.open?, select.selected_option]).to eq([true, "red"])
      expect(select.handle_mouse(pane_click(2))).to eq(result.selected("green"))
    end

    it "closes without picking on a click on the first row past the last option" do
      select.handle_mouse(pane_click(0))
      expect(select.handle_mouse(pane_click(3))).to eq(result.selected("blue")) # the last option

      select.handle_mouse(pane_click(0))
      expect(select.handle_mouse(pane_click(4))).to eq(result.handled)
      expect(select).not_to be_open
      expect(select.selected_option).to eq("blue")
    end

    it "maps clicks through the scroll offset of a list taller than its pane" do
      select = described_class.new(options: (1..10).map { |n| "opt#{n}" })
      select.handle_key(key_event("enter"))
      7.times { select.handle_key(key_event("down")) }

      expect(rows(screen_text(select, width: 10, height: 5))).to eq(["opt1 ▴", "  opt5", "  opt6", "  opt7", "> opt8"])
      expect(select.handle_mouse(pane_click(1))).to eq(result.selected("opt5"))
    end

    it "moves the open highlight with the wheel and ignores motion and release" do
      expect(select.handle_mouse(wheel(65))).to be_nil # closed: nothing to scroll

      select.handle_key(key_event("enter"))
      select.handle_mouse(wheel(65))
      select.handle_mouse(wheel(65))
      select.handle_mouse(wheel(65))
      expect(highlighted(select)).to eq("blue")
      select.handle_mouse(wheel(64))
      expect(highlighted(select)).to eq("green")

      expect(select.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 1, y: 2, motion: true))).to be_nil
      expect(select.handle_mouse(Charming::Events::MouseEvent.new(button: 3, x: 1, y: 2, release: true))).to be_nil
      expect(select).to be_open
    end
  end

  # ratatui keeps the offset of the last draw: a list that shrank or a pane
  # that grew showed the last options over blank rows, the first ones hidden.
  describe "scroll offset" do
    let(:select) { described_class.new(options: (1..20).map { |n| "opt#{n}" }) }

    def open_at_end(select)
      select.handle_key(key_event("enter"))
      select.handle_key(key_event("end"))
      expect(rows(screen_text(select, width: 10, height: 6))).to eq(["opt1 ▴", "  opt16", "  opt17", "  opt18", "  opt19", "> opt20"])
    end

    it "ends on the last option without blank rows after options= shrinks the list, clicks following" do
      open_at_end(select)
      select.handle_key(key_event("enter")) # picks opt20
      select.options = (1..10).map { |n| "new#{n}" }
      select.handle_key(key_event("enter"))

      expect(rows(screen_text(select, width: 10, height: 6))).to eq(["new10 ▴", "  new6", "  new7", "  new8", "  new9", "> new10"])
      expect(select.handle_mouse(pane_click(1))).to eq(result.selected("new6"))
    end

    it "scrolls back as the pane grows, one row, then to every option from the first" do
      open_at_end(select)

      expect(rows(screen_text(select, width: 10, height: 7))).to eq(["opt1 ▴", *(15..19).map { |n| "  opt#{n}" }, "> opt20"])
      expect(rows(screen_text(select, width: 10, height: 21))).to eq(["opt1 ▴", *(1..19).map { |n| "  opt#{n}" }, "> opt20"])
    end

    it "scrolls back by the one row the pane grew, the highlight not on the last option, clicks following" do
      open_at_end(select)
      4.times { select.handle_key(key_event("up")) }

      expect(rows(screen_text(select, width: 10, height: 7))).to eq(["opt1 ▴", "  opt15", "> opt16", *(17..20).map { |n| "  opt#{n}" }])
      expect(select.handle_mouse(pane_click(1))).to eq(result.selected("opt15"))
    end

    it "ends on the last option after options= shrinks the list, the highlight not on it" do
      open_at_end(select)
      4.times { select.handle_key(key_event("up")) }
      select.handle_key(key_event("enter")) # picks opt16
      select.options = (1..18).map { |n| "new#{n}" }
      select.handle_key(key_event("enter"))

      expect(rows(screen_text(select, width: 10, height: 6))).to eq(["new16 ▴", "  new14", "  new15", "> new16", "  new17", "  new18"])
    end

    it "scrolls back at the next draw when options= shrinks the list and the pane shows only the field" do
      open_at_end(select)
      select.handle_key(key_event("enter")) # picks opt20
      select.options = (1..10).map { |n| "new#{n}" }
      %w[enter up up].each { |name| select.handle_key(key_event(name)) }

      screen_text(select, width: 10, height: 1)
      expect(rows(screen_text(select, width: 10, height: 6))).to eq(["new10 ▴", "  new6", "  new7", "> new8", "  new9", "  new10"])
    end

    it "scrolls up to a highlight above the last options, showing it first, after options= shrinks the list" do
      picked = described_class.new(options: (1..20).map { |n| "opt#{n}" }, selected_index: 3)
      %w[enter end].each { |name| picked.handle_key(key_event(name)) }
      screen_text(picked, width: 10, height: 6) # scrolled to opt16-opt20
      picked.handle_key(key_event("escape"))
      picked.options = (1..18).map { |n| "new#{n}" }
      picked.handle_key(key_event("enter"))

      expect(rows(screen_text(picked, width: 10, height: 6))).to eq(["new4 ▴", "> new4", *(5..8).map { |n| "  new#{n}" }])
    end

    it "keeps the window while the options fill the list: end, then up" do
      open_at_end(select)
      select.handle_key(key_event("up"))

      expect(rows(screen_text(select, width: 10, height: 6))).to eq(["opt1 ▴", "  opt16", "  opt17", "  opt18", "> opt19", "  opt20"])
    end
  end

  describe "data" do
    it "refreshes options with options=, keeping the selection and highlight in range" do
      select = described_class.new(options: %w[a b c], selected_index: 2)
      select.handle_key(key_event("enter"))

      select.options = %w[x y]
      expect([select.selected_option, highlighted(select)]).to eq(%w[y y])

      select.options = []
      expect([select.open?, select.selected_index, select.selected_option]).to eq([false, nil, nil])

      select.options = %w[z]
      expect(select.selected_option).to eq("z")
    end

    it "clamps the initial selection and labels options with label:" do
      expect(described_class.new(options: %w[a b], selected_index: 9).selected_option).to eq("b")
      expect(described_class.new(options: %w[a b], selected_index: -1).selected_option).to eq("a")

      named = described_class.new(options: [{n: "Alpha"}], label: ->(option) { option[:n] })
      expect(screen_text(named, width: 10, height: 1)).to eq("Alpha ▾   \n")
    end

    it "draws labels of any type via to_s, open too, and styled labels as they are" do
      codes = described_class.new(options: [:it, 7, nil], label: ->(option) { option })
      codes.handle_key(key_event("enter"))
      expect(rows(screen_text(codes, width: 8, height: 4))).to eq(["it ▴", "> it", "  7", ""])

      styled = described_class.new(options: %w[a b], label: ->(option) { RatatuiRuby::Text::Span.new(content: option, style: {fg: :red}) })
      styled.handle_key(key_event("enter"))
      headless(8, 3) do
        Ratacharm::Renderer.new.render(styled)
        expect(RatatuiRuby.get_cell_at(0, 0)).to have_attributes(symbol: "a", fg: :red) # the field
        expect(RatatuiRuby.get_cell_at(2, 2)).to have_attributes(symbol: "b", fg: :red) # below the highlight
      end

      line = ->(option) { RatatuiRuby::Text::Line.new(spans: [RatatuiRuby::Text::Span.new(content: option)]) }
      [line, ->(option) { RatatuiRuby::Widgets::ListItem.new(content: line.call(option)) }].each do |label|
        expect(rows(screen_text(described_class.new(options: %w[c], label: label), width: 8, height: 1))).to eq(["c ▾"])
      end
    end

    # The closed field drew the content without the item's style.
    it "draws a ListItem label closed as its row of the open list: the item's style under its content's" do
      plain = RatatuiRuby::Text::Span.new(content: "a")
      contents = { # content => colors of the label and of the arrow
        "a" => %i[red red],
        plain.with(style: {fg: :green}) => %i[green red],
        RatatuiRuby::Text::Line.new(spans: [plain]) => %i[red red],
        RatatuiRuby::Text::Line.new(spans: [plain], style: {fg: :green}) => %i[green green]
      }

      contents.each do |content, (label_color, arrow_color)|
        select = described_class.new(options: %w[x y], label: ->(_) { RatatuiRuby::Widgets::ListItem.new(content: content, style: {fg: :red, bg: :blue}) })
        headless(8, 3) do
          Ratacharm::Renderer.new.render(select)
          expect(RatatuiRuby.get_cell_at(0, 0)).to have_attributes(symbol: "a", fg: label_color, bg: :blue, modifiers: [])
          expect(RatatuiRuby.get_cell_at(2, 0)).to have_attributes(symbol: "▾", fg: arrow_color, bg: :blue)
          expect(RatatuiRuby.get_cell_at(7, 0).bg).to eq(:blue) # past the arrow, as in the list

          select.focused = true
          select.handle_key(key_event("enter"))
          Ratacharm::Renderer.new.render(select)
          expect(RatatuiRuby.get_cell_at(0, 0)).to have_attributes(symbol: "a", fg: label_color, modifiers: include(:bold)) # the label's color, as a Span's
          expect(RatatuiRuby.get_cell_at(2, 0).symbol).to eq("▴")
          expect(RatatuiRuby.get_cell_at(2, 2)).to have_attributes(symbol: "a", fg: label_color, bg: :blue) # below the highlight
        end
      end
    end

    # The field joined such a label to the UTF-8 arrow (incompatible encodings),
    # and ratatui's List refused it.
    it "draws and picks an option read in a C locale as UTF-8, closed and open" do
      cafe = String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII) # File.read in a C locale
      select = described_class.new(options: [cafe, "tea"])

      expect(rows(screen_text(select, width: 8, height: 1))).to eq(["café ▾"])
      select.handle_key(key_event("enter"))
      expect(rows(screen_text(select, width: 8, height: 3))).to eq(["café ▴", "> café", "  tea"])
      expect(select.handle_key(key_event("enter"))).to eq(result.selected(cafe))
    end

    # Encoding::CompatibilityError joining such a label to the UTF-8 arrow, at every draw.
    it "draws and picks an option in ISO-8859-1 or Windows-1252, closed and open" do
      [["Caffè".encode("ISO-8859-1"), "Caffè"], ["“Tè” –".encode("Windows-1252"), "“Tè” –"]].each do |label, shown|
        select = described_class.new(options: [label, "tea"])

        expect(rows(screen_text(select, width: 10, height: 1))).to eq(["#{shown} ▾"])
        select.handle_key(key_event("enter"))
        expect(rows(screen_text(select, width: 10, height: 3))).to eq(["#{shown} ▴", "> #{shown}", "  tea"])
        expect(select.handle_key(key_event("enter"))).to have_attributes(kind: :selected, value: equal(label))
      end
    end

    it "stays closed and selects nothing without options" do
      empty = described_class.new(options: [])

      %w[enter space].each { |key| expect(empty.handle_key(key_event(key))).to be_nil } # a Form goes on with enter
      expect(empty).not_to be_open
      expect(empty.handle_mouse(pane_click(0))).to eq(result.handled)
      expect([empty.open?, empty.selected_option, empty.height]).to eq([false, nil, 1])
      expect(screen_text(empty, width: 4, height: 1)).to eq(" ▾  \n")
    end

    it "tells the view the pane height: the field, plus the options while open" do
      expect(select.height).to eq(1)
      select.handle_key(key_event("enter"))
      expect(select.height).to eq(4)
    end
  end

  describe "tabs and newlines" do
    # ratatui drops "\t": the field and the open list joined the words.
    it "expands a tab in a String or ListItem label to the next 8-column stop, in the field and the list" do
      [->(option) { option }, ->(option) { RatatuiRuby::Widgets::ListItem.new(content: option) }].each do |label|
        select = described_class.new(options: ["a\tb"], label: label)

        expect(rows(screen_text(select, width: 12, height: 1))).to eq(["a       b ▾"])
        select.handle_key(key_event("enter"))
        expect(rows(screen_text(select, width: 12, height: 2))).to eq(["a       b ▴", "> a       b"])
      end
    end

    # column => [symbol, fg, bg] of the cells with a symbol on pane row *y*.
    def painted(select, y)
      headless(12, 3) do
        Ratacharm::Renderer.new.render(select)
        cells = (0...12).to_h { |x| [x, RatatuiRuby.get_cell_at(x, y)] }.reject { |_, cell| cell.symbol == " " }
        cells.transform_values { |cell| [cell.symbol, cell.fg, cell.bg] }
      end
    end

    # The field, then the label's row in the open list, off the highlight that would paint over it.
    def closed_and_open(label)
      select = described_class.new(options: [label, "next"], label: :itself.to_proc)
      field = painted(select, 0)
      %w[enter down].each { |name| select.handle_key(key_event(name)) }
      [field, painted(select, 1)]
    end

    it "expands a tab in a Span label and keeps its style, closed and open" do
      span = RatatuiRuby::Text::Span.new(content: "a\tb", style: {fg: :green})

      expect(closed_and_open(span)).to eq([
        {0 => ["a", :green, nil], 8 => ["b", :green, nil], 10 => ["▾", nil, nil]},
        {2 => ["a", :green, nil], 10 => ["b", :green, nil]}
      ])
    end

    it "expands a tab in a ListItem's Span content, with the item's style under it" do
      span = RatatuiRuby::Text::Span.new(content: "a\tb", style: {fg: :green})
      item = RatatuiRuby::Widgets::ListItem.new(content: span, style: {fg: :red, bg: :blue})

      expect(closed_and_open(item)).to eq([
        {0 => ["a", :green, :blue], 8 => ["b", :green, :blue], 10 => ["▾", :red, :blue]},
        {2 => ["a", :green, :blue], 10 => ["b", :green, :blue]}
      ])
    end

    it "carries the tab column from one span of a Line to the next, keeping the styles" do
      line = RatatuiRuby::Text::Line.new(spans: [
        RatatuiRuby::Text::Span.new(content: "ab", style: {fg: :red}),
        RatatuiRuby::Text::Span.new(content: "\tb", style: {fg: :blue})
      ])

      expect(closed_and_open(line)).to eq([
        {0 => ["a", :red, nil], 1 => ["b", :red, nil], 8 => ["b", :blue, nil], 10 => ["▾", nil, nil]},
        {2 => ["a", :red, nil], 3 => ["b", :red, nil], 10 => ["b", :blue, nil]}
      ])
    end

    # A Paragraph shows only the first row of a newline and loses the arrow,
    # and ratatui's List joins the words.
    it "joins newlines in a String label as spaces, in the field and the open list" do
      {
        "New\nYork" => "New York",
        "a\r\nb" => "a b",
        "main\n" => "main",
        "New\nYork".encode("UTF-16LE") => "New York",
        "New\nYork\tx" => "New York        x" # the newline is joined before the tabs are expanded
      }.each do |raw, drawn|
        select = described_class.new(options: [raw])

        expect(rows(screen_text(select, width: 20, height: 1))).to eq(["#{drawn} ▾"])
        select.handle_key(key_event("enter"))
        expect(rows(screen_text(select, width: 20, height: 2))).to eq(["#{drawn} ▴", "> #{drawn}"])
      end
    end

    it "joins newlines in a ListItem's content as spaces, closed and open" do
      item = RatatuiRuby::Widgets::ListItem.new(content: "New\nYork")
      select = described_class.new(options: ["x"], label: ->(_) { item })

      expect(rows(screen_text(select, width: 12, height: 1))).to eq(["New York ▾"])
      select.handle_key(key_event("enter"))
      expect(rows(screen_text(select, width: 12, height: 2))).to eq(["New York ▴", "> New York"])
    end

    # ratatui drops the line break of a Span: the words join, and the arrow stays.
    it "leaves the line break of a Span label to ratatui" do
      select = described_class.new(options: ["x"], label: ->(_) { RatatuiRuby::Text::Span.new(content: "New\nYork") })

      expect(rows(screen_text(select, width: 12, height: 1))).to eq(["NewYork ▾"])
      select.handle_key(key_event("enter"))
      expect(rows(screen_text(select, width: 12, height: 2))).to eq(["NewYork ▴", "> NewYork"])
    end

    # The arrow was pushed to nil.
    it "draws a Line label without spans as an empty one" do
      select = described_class.new(options: ["x"], label: ->(_) { RatatuiRuby::Text::Line.new(spans: nil) })

      expect(rows(screen_text(select, width: 12, height: 1))).to eq([" ▾"])
    end

    # ratatui drew an empty row for it in the list.
    it "draws the to_s of a ListItem's content in the open list, as on the field" do
      select = described_class.new(options: [:red], label: ->(option) { RatatuiRuby::Widgets::ListItem.new(content: option) })

      select.handle_key(key_event("enter"))
      expect(rows(screen_text(select, width: 12, height: 2))).to eq(["red ▴", "> red"])
    end

    # The pane height and clicks follow the option rows, not the label's lines.
    it "keeps the height and row clicks with a multi-line label, picking the original option" do
      options = [{name: "New\nYork"}, {name: "Paris"}]
      select = described_class.new(options: options, label: ->(option) { option[:name] })

      expect(select.height).to eq(1)
      expect(select.handle_mouse(pane_click(0))).to eq(result.handled)
      expect(select.height).to eq(3)
      expect(select.handle_mouse(pane_click(1))).to have_attributes(kind: :selected, value: equal(options[0]))

      select.handle_mouse(pane_click(0))
      expect(select.handle_mouse(pane_click(2))).to have_attributes(kind: :selected, value: equal(options[1]))
    end
  end

  describe "drawing" do
    it "draws the closed field, then the option list below it" do
      expect(rows(screen_text(select, width: 10, height: 4))).to eq(["red ▾", "", "", ""])

      select.handle_key(key_event("enter"))
      expect(rows(screen_text(select, width: 10, height: 4))).to eq(["red ▴", "> red", "  green", "  blue"])
    end

    it "never raises on tiny areas and keeps to the area it gets" do
      select.handle_key(key_event("enter"))

      [[0, 0], [1, 1], [3, 1], [1, 3]].each do |width, height|
        expect { draw_text(width: 4, height: 4) { |frame, _| select.draw(frame, SelectSpec::Rect.new(x: 0, y: 0, width: width, height: height)) } }.not_to raise_error
      end
      text = draw_text(width: 6, height: 3) { |frame, _| select.draw(frame, SelectSpec::Rect.new(x: 0, y: 1, width: 6, height: 0)) }
      expect(text.strip).to be_empty
    end

    it "styles the focused field and the open highlight, with the theme when there is one" do
      headless(10, 3) do
        select.focused = true
        Ratacharm::Renderer.new.render(select)
        expect([RatatuiRuby.get_cell_at(0, 0).fg, RatatuiRuby.get_cell_at(0, 0).modifiers]).to eq([:yellow, [:bold]])
      end

      nord = Charming::UI::Theme.load_builtin("nord")
      select.app_theme = nord
      select.handle_key(key_event("enter"))
      headless(10, 3) do
        Ratacharm::Renderer.new.render(select)
        expect(RatatuiRuby.get_cell_at(2, 1).fg).to eq(Ratacharm::Theme.style(nord, :title).fg)
        expect(RatatuiRuby.get_cell_at(2, 2).bg).to eq(Ratacharm::Theme.style(nord, :text).bg) # Clear leaves no hole
      end
    end

    it "clears the option rows, and only those, over the text behind the open list" do
      select = described_class.new(options: %w[a b])
      select.handle_key(key_event("enter"))

      headless(10, 5) do
        RatatuiRuby.draw do |frame|
          frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: (["X" * 10] * 5).join("\n")), frame.area)
          select.draw(Ratacharm::ClippedFrame.new(frame), frame.area)
        end
        expect(rows(RatatuiRuby.get_buffer_content)).to eq(["a ▴XXXXXXX", "> a", "  b", "XXXXXXXXXX", "XXXXXXXXXX"])
      end
    end
  end

  # rect(field) gives the pane: the list goes above the field when the screen
  # has fewer rows below it than options and more rows above than below.
  describe "at the bottom of the screen" do
    def field(y) = SelectSpec::Rect.new(x: 0, y: y, width: 30, height: 1)

    def pane(y, height) = SelectSpec::Rect.new(x: 0, y: y, width: 30, height: height)

    def above(y, height) = Ratacharm::Component::DropdownAbove.new(x: 0, y: y, width: 30, height: height)

    def opened(options, screen_height)
      described_class.new(options: options).tap do |select|
        select.screen_area = pane(0, screen_height)
        select.handle_key(key_event("enter"))
      end
    end

    def drawn(select, y, screen_height)
      rows(draw_text(width: 30, height: screen_height) { |frame, _| select.draw(frame, select.rect(field(y))) })
    end

    it "opens the list above a field on the last row, with the highlight visible" do
      select = opened(%w[red green blue], 6)

      expect(select.rect(field(5))).to eq(above(2, 4))
      expect(drawn(select, 5, 6)).to eq(["", "", "> red", "  green", "  blue", "red ▴"])
      select.handle_key(key_event("down"))
      expect(drawn(select, 5, 6)).to eq(["", "", "  red", "> green", "  blue", "red ▴"])
    end

    it "keeps the list below while it fits there, the pane height tall, with more rows free above" do
      select = opened(%w[red green blue], 8)

      expect(select.rect(field(4))).to eq(pane(4, select.height))
      expect(drawn(select, 4, 8)).to eq(["", "", "", "", "red ▴", "> red", "  green", "  blue"])
    end

    it "opens above once a row is missing below and more rows are free above" do
      select = opened(%w[red green blue], 6)

      expect(select.rect(field(3))).to eq(above(0, 4))
      expect(drawn(select, 3, 6)).to eq(["> red", "  green", "  blue", "red ▴", "", ""])
    end

    it "keeps the list below when as many rows are free above as below" do
      select = opened(%w[red green blue yellow magenta], 7)

      expect(select.rect(field(3))).to eq(pane(3, 6))
    end

    it "fits a list taller than the rows above, scrolled to the highlight, and clicks follow the scroll" do
      select = opened(SelectSpec::COLORS, 4)
      select.handle_key(key_event("end"))

      expect(select.rect(field(3))).to eq(above(0, 4))
      expect(drawn(select, 3, 4)).to eq(["  yellow", "  magenta", "> cyan", "red ▴"])
      expect(select.handle_mouse(pane_click(0))).to eq(result.selected("yellow"))
    end

    it "picks the option clicked above the field and closes on a click on the field" do
      select = opened(%w[red green blue], 6)
      drawn(select, 5, 6)
      expect(select.handle_mouse(pane_click(0))).to eq(result.selected("red"))

      select.handle_key(key_event("enter"))
      drawn(select, 5, 6)
      expect(select.handle_mouse(pane_click(2))).to eq(result.selected("blue"))

      select.handle_key(key_event("enter"))
      drawn(select, 5, 6)
      expect(select.handle_mouse(pane_click(3))).to eq(result.handled)
      expect(select).not_to be_open
    end

    it "opens above a field on the screen's last row, and below one past it, as with height" do
      select = opened(%w[red green blue], 2)

      expect(select.rect(field(1))).to eq(above(0, 2))
      expect(select.rect(field(2))).to eq(pane(2, 4))
      expect(drawn(select, 2, 2)).to eq(["", ""])
    end

    it "keeps the list above when the screen clips the pane's width, and clicks follow" do
      select = opened(%w[red green blue], 4)
      text = draw_text(width: 16, height: 4) { |frame, _| select.draw(frame, select.rect(field(3))) }

      expect(rows(text)).to eq(["> red", "  green", "  blue", "red ▴"])
      expect(select.handle_mouse(pane_click(0))).to eq(result.selected("red"))
    end

    it "draws no field when a screen shorter than the one rect saw cuts it off, and clicks follow" do
      select = opened(%w[red green blue], 6) # rect: rows 2 to 5, the field on row 5
      text = draw_text(width: 30, height: 5) do |frame, area|
        select.draw(frame, Ratacharm::Component.visible_area(select.rect(field(5)), area))
      end

      expect(rows(text)).to eq(["", "", "> red", "  green", "  blue"])
      expect(select.handle_mouse(pane_click(2))).to eq(result.selected("blue"))
    end

    it "draws the field on top in a pane of the same size that rect did not give" do
      select = opened(%w[red green blue], 4)
      select.rect(field(3)) # above: rows 0 to 3
      text = draw_text(width: 30, height: 4) { |frame, _| select.draw(frame, pane(0, 4)) }

      expect(rows(text)).to eq(["red ▴", "> red", "  green", "  blue"])
      expect(select.handle_mouse(pane_click(1))).to eq(result.selected("red"))
    end

    it "keeps the background the view painted above the field, under its own theme's when it has one" do
      view_theme = Charming::UI::Theme.new({text: {foreground: :white, background: :blue}})
      look = lambda do |theme|
        select = described_class.new(options: %w[red green], theme: theme).tap do |s|
          s.screen_area = pane(0, 4)
          s.handle_key(key_event("enter"))
        end
        view = Class.new(Ratacharm::View) { def draw(frame, _area) = select.draw(frame, select.rect(SelectSpec::Rect.new(x: 0, y: 3, width: 20, height: 1))) }
        headless(30, 4) do
          Ratacharm::Renderer.new.render(view.new(select: select, theme: view_theme))
          [[10, 2], [25, 2], [10, 3]].map { |x, y| RatatuiRuby.get_cell_at(x, y).bg } # list, beside it, field
        end
      end

      expect(look.call(Charming::UI::Theme.new({text: {foreground: :white}}))).to eq([:blue] * 3)
      expect(look.call(Charming::UI::Theme.new({text: {foreground: :white, background: :red}})).first).to eq(:red)
    end

    it "keeps the background the view painted under a list below the field too" do
      select = described_class.new(options: %w[red green], theme: Charming::UI::Theme.new({text: {foreground: :white}})).tap do |s|
        s.screen_area = pane(0, 4)
        s.handle_key(key_event("enter"))
      end
      view = Class.new(Ratacharm::View) { def draw(frame, _area) = select.draw(frame, select.rect(SelectSpec::Rect.new(x: 0, y: 0, width: 20, height: 1))) }
      background = headless(30, 4) do
        Ratacharm::Renderer.new.render(view.new(select: select, theme: Charming::UI::Theme.new({text: {background: :blue}})))
        [[10, 1], [10, 2], [25, 1]].map { |x, y| RatatuiRuby.get_cell_at(x, y).bg } # the list, beside it
      end

      expect(background).to eq([:blue] * 3)
    end

    it "draws a pane that is not the one rect gave with the field on top, and clicks follow" do
      select = opened(%w[red green blue], 6)
      drawn(select, 5, 6) # above
      text = draw_text(width: 30, height: 6) { |frame, _| select.draw(frame, pane(0, select.height)) }

      expect(rows(text)).to eq(["red ▴", "> red", "  green", "  blue", "", ""])
      expect(select.handle_mouse(pane_click(1))).to eq(result.selected("red"))
    end

    it "gives the field alone while closed, and the list below without the screen's area" do
      closed = described_class.new(options: %w[red green blue])
      closed.screen_area = pane(0, 6)
      expect(closed.rect(field(5))).to eq(pane(5, 1))

      unsized = described_class.new(options: %w[red green blue])
      unsized.handle_key(key_event("enter"))
      expect(unsized.rect(field(5))).to eq(pane(5, 4))
    end
  end

  describe "end to end" do
    let(:app) { SelectSpec::Application.new }

    it "swallows a bound printable key while open; closed, the binding fires" do
      frames = run_app(app, keystroke("enter"), keystroke("q"), width: 40, height: 9)
      expect(frames.last).to include("red ▴").and include("> red")
      expect(frames.last.lines.first).not_to include("q")

      frames = run_app(app, keystroke("enter"), keystroke("escape"), keystroke("q"), width: 40, height: 9)
      expect(frames.last.lines.first).to include("log: q ")
    end

    it "routes keyboard and mouse picks to on_select" do
      expect(run_app(app, keystroke("enter"), keystroke("down"), keystroke("enter"), width: 40, height: 9).last).to include("log: pick=green")

      frames = run_app(app, click(3, 1), release(3, 1), click(3, 4), release(3, 4), width: 40, height: 9)
      expect(frames.last).to include("log: pick=blue").and include("blue ▾")
    end

    it "closes on tab and lets the focus ring move on" do
      frames = run_app(app, keystroke("enter"), keystroke("tab"), width: 40, height: 9)

      expect(frames.last).to include("focus=ok").and include("red ▾")
    end

    it "opens on a short, narrow terminal, scrolled to the highlight, and clicks follow the scroll" do
      frames = run_app(app, keystroke("enter"), keystroke("end"), width: 20, height: 6)
      expect(rows(frames.last)[1..]).to eq(["  red ▴", "    blue", "    yellow", "    magenta", "  > cyan"])

      frames = run_app(app, keystroke("enter"), keystroke("end"), click(4, 2), width: 20, height: 6)
      expect(frames.last).to include("pick=blue")
    end
  end

  def rows(text) = text.lines.map(&:rstrip)
end

RSpec.describe Ratacharm::Components::Select, "basics" do
  let(:result) { Charming::Components::Result }
  let(:select) { described_class.new(options: %w[red green blue]) }

  def key(name) = Charming::Events::KeyEvent.new(key: name)

  def mouse(y) = Charming::Events::MouseEvent.new(button: 0, x: 0, y: y)

  it "opens on enter, navigates, and selects" do
    expect(select.open?).to be false
    select.handle_key(key(:enter))
    expect(select.open?).to be true

    select.handle_key(key(:down))
    expect(select.handle_key(key(:enter))).to eq(result.selected("green"))
    expect(select.open?).to be false
    expect(select.selected_option).to eq("green")
  end

  it "swallows keys while open and closes on escape" do
    select.handle_key(key(:enter))
    expect(select.handle_key(key(:q))).to eq(result.handled)
    expect(select.handle_key(key(:escape))).to eq(result.handled)
    expect(select.open?).to be false
    expect(select.handle_key(key(:q))).to be_nil
  end

  it "opens on click and picks the clicked option row" do
    select.handle_mouse(mouse(0))
    expect(select.open?).to be true

    expect(select.handle_mouse(mouse(3))).to eq(result.selected("blue"))
    expect(select.open?).to be false
  end
end
