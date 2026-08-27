# frozen_string_literal: true

require "spec_helper"

RSpec.describe "interactive components" do
  Result = Charming::Components::Result

  def key(name)
    Charming::Events::KeyEvent.new(key: name)
  end

  def click(y)
    Charming::Events::MouseEvent.new(button: 0, x: 0, y: y)
  end

  describe Ratacharm::Components::Button do
    it "fires on enter and click, with a live label" do
      count = 0
      button = described_class.new(label: -> { "[ #{count} ]" })

      expect(button.handle_key(key(:enter))).to eq(Result.selected(nil))
      expect(button.handle_mouse(click(0))).to eq(Result.selected(nil))
      count += 1
      expect(button.text).to eq("[ 1 ]")
      expect(button.handle_key(key(:x))).to be_nil
    end
  end

  describe Ratacharm::Components::Table do
    let(:table) { described_class.new(rows: [["a", 1], ["b", 2], ["c", 3]], header: ["n", "v"]) }

    it "navigates with clamping and selects on enter" do
      table.handle_key(key(:down))
      5.times { table.handle_key(key(:j)) }
      expect(table.selected_index).to eq(2)

      expect(table.handle_key(key(:enter))).to eq(Result.selected(["c", 3]))
    end

    it "maps clicks past the header onto rows" do
      expect(table.handle_mouse(click(2))).to eq(Result.handled)
      expect(table.selected_row).to eq(["b", 2])

      expect(table.handle_mouse(click(0))).to be_nil # header row
    end
  end

  describe Ratacharm::Components::Tabs do
    let(:tabs) { described_class.new(titles: %w[aa bb cc]) }

    it "switches with arrows, clamped at both ends" do
      tabs.handle_key(key(:left))
      expect(tabs.selected_index).to eq(0)

      tabs.handle_key(key(:right))
      3.times { tabs.handle_key(key(:l)) }
      expect(tabs.selected_title).to eq("cc")
    end

    it "selects the clicked title, ignoring dividers and trailing space" do
      # segments: " aa "(0..3) | (4) " bb "(5..8) | (9) " cc "(10..13)
      expect(tabs.handle_mouse(click_at(6))).to eq(Result.handled)
      expect(tabs.selected_index).to eq(1)

      expect(tabs.handle_mouse(click_at(4))).to be_nil
      expect(tabs.handle_mouse(click_at(30))).to be_nil
      expect(tabs.selected_index).to eq(1)
    end

    def click_at(x)
      Charming::Events::MouseEvent.new(button: 0, x: x, y: 0)
    end
  end

  describe Ratacharm::Components::TextInput do
    let(:input) { described_class.new(value: "ab") }

    def char(c)
      Charming::Events::KeyEvent.new(key: c.to_sym, char: c)
    end

    it "captures text, inserts at the cursor, and submits on enter" do
      expect(input.captures_text?).to be true

      input.handle_key(char("c"))
      input.handle_key(key(:home))
      input.handle_key(char("x"))
      expect(input.value).to eq("xabc")

      expect(input.handle_key(key(:enter))).to eq(Result.submitted("xabc"))
    end

    it "edits with backspace/delete and clamps cursor moves" do
      input.handle_key(key(:backspace))
      expect(input.value).to eq("a")

      input.handle_key(key(:home))
      input.handle_key(key(:delete))
      expect(input.value).to eq("")
      expect(input.handle_key(key(:left))).to eq(Result.handled)
      expect(input.cursor).to eq(0)
    end

    it "places the cursor from clicks and sanitizes pastes" do
      input.handle_mouse(click(0).with(x: 1))
      expect(input.cursor).to eq(1)

      input.handle_paste(Charming::Events::PasteEvent.new(text: "c\nd\e"))
      expect(input.value).to eq("acdb")
    end
  end

  describe Ratacharm::Components::Image do
    let(:kitty_terminal) { Charming::Image::Terminal.new(env: {"TERM" => "xterm-kitty"}) }
    let(:source) { Charming::Image::Source.new(data: "fake-png-bytes", terminal: kitty_terminal) }
    let(:image) { described_class.new(source: source, rows: 2, cols: 3) }

    it "builds placeholder rows carrying the image id in the foreground" do
      rows = image.placeholder_rows
      expect(rows.length).to eq(2)

      cells, fg = rows.first
      expect(cells.scan(Charming::Image::Protocol::Kitty::PLACEHOLDER).length).to eq(3)
      expect(fg).to eq(format("#%06x", source.image_id))
    end

    it "registers the out-of-band transmit exactly once during a dispatch" do
      escapes = Charming::Escape.collecting do
        image.register_transmit
        image.register_transmit
      end

      expect(escapes.length).to eq(1)
      expect(escapes.first.payload).to include("\e_G")
      expect(source.transmitted?).to be true
    end

    it "does nothing on terminals without graphics support" do
      plain = described_class.new(
        source: Charming::Image::Source.new(data: "x", terminal: Charming::Image::Terminal.new(env: {})),
        rows: 1, cols: 1
      )

      escapes = Charming::Escape.collecting { plain.register_transmit }
      expect(escapes).to be_empty
    end
  end

  describe "List extras" do
    let(:list) do
      Ratacharm::Components::List.new(items: %w[a b c], activate_on_click: true)
    end

    it "activates the clicked item when activate_on_click is set" do
      expect(list.handle_mouse(click(1))).to eq(Result.selected("b"))
    end

    it "moves the selection with the wheel" do
      wheel_down = Charming::Events::MouseEvent.new(button: 65, x: 0, y: 0)
      expect(list.handle_mouse(wheel_down)).to eq(Result.handled)
      expect(list.selected_item).to eq("b")
    end
  end

  describe "Tree extras" do
    let(:tree) do
      Ratacharm::Components::Tree.new(nodes: [
        {label: "a", children: [{label: "a1", children: [{label: "leaf"}]}]},
        {label: "b"}
      ])
    end

    it "expand_all! opens every branch" do
      expect(tree.rows.length).to eq(2)
      tree.expand_all!
      expect(tree.rows.length).to eq(4)
    end

    it "moves the selection with the wheel" do
      wheel_down = Charming::Events::MouseEvent.new(button: 65, x: 0, y: 0)
      expect(tree.handle_mouse(wheel_down)).to eq(Result.handled)
      expect(tree.selected_node[:label]).to eq("b")
    end
  end

  describe Ratacharm::Components::Sidebar do
    FakeRoute = Struct.new(:name, :title, keyword_init: true)

    let(:routes) do
      [FakeRoute.new(name: :root, title: "Home"), FakeRoute.new(name: :about, title: "About")]
    end
    let(:sidebar) { described_class.new(routes: routes, current: :about) }

    it "starts on the current route and selects with enter" do
      expect(sidebar.selected_index).to eq(1)
      expect(sidebar.handle_key(key(:enter))).to eq(Result.selected(routes[1]))
    end

    it "shifts clicks past the title offset and activates the clicked route" do
      expect(sidebar.handle_mouse(click(0))).to be_nil # title row
      expect(sidebar.handle_mouse(click(2))).to eq(Result.selected(routes[0]))
      expect(sidebar.selected_item).to eq(routes[0])
    end
  end

  describe Ratacharm::Components::Palette do
    let(:palette) do
      described_class.new(commands: [
        {label: "Go home", value: :home},
        {label: "Quit", value: :quit}
      ])
    end

    def char(c)
      Charming::Events::KeyEvent.new(key: c.to_sym, char: c)
    end

    it "filters as you type, selects with enter, un-filters with backspace" do
      expect(palette.captures_text?).to be true

      palette.handle_key(char("q"))
      expect(palette.filtered.map { |c| c[:label] }).to eq(["Quit"])
      expect(palette.handle_key(key(:enter))).to eq(Result.selected(label: "Quit", value: :quit))

      palette.handle_key(key(:backspace))
      expect(palette.filtered.length).to eq(2)
    end

    it "cancels on escape and swallows other keys" do
      expect(palette.handle_key(key(:escape))).to eq(Result.cancelled)
      expect(palette.handle_key(key(:x))).to eq(Result.handled)
    end
  end

  describe Ratacharm::Shell do
    it "registers commands per class and inherits them in subclasses" do
      base = Class.new(Charming::Controller) do
        include Ratacharm::ControllerHelpers
        include Ratacharm::Shell
        command "Base", :base_action
      end
      child = Class.new(base) do
        command "Child", :child_action
      end

      expect(base.palette_commands.map { |c| c[:label] }).to eq(["Base"])
      expect(child.palette_commands.map { |c| c[:label] }).to eq(["Base", "Child"])
    end
  end

  describe Ratacharm::Components::Form do
    let(:form) do
      described_class.new(fields: [
        {name: :title, label: "Title", required: true,
         input: Ratacharm::Components::TextInput.new},
        {name: :color, label: "Color",
         input: Ratacharm::Components::Select.new(options: %w[red blue])}
      ])
    end

    def char(c)
      Charming::Events::KeyEvent.new(key: c.to_sym, char: c)
    end

    it "routes typing to the active field and tabs between fields" do
      form.handle_key(char("h"))
      form.handle_key(char("i"))
      expect(form.values[:title]).to eq("hi")

      form.handle_key(key(:tab))
      expect(form.active_index).to eq(1)
      form.handle_key(Charming::Events::KeyEvent.new(key: :tab, shift: true))
      expect(form.active_index).to eq(0)
    end

    it "validates required fields on submit, then submits clean values" do
      form.handle_key(key(:enter))  # empty TextInput submits → advance
      form.handle_key(key(:enter))  # opens the Select
      form.handle_key(key(:down))
      result = form.handle_key(key(:enter)) # picks blue → last field → submit
      expect(result).to eq(Result.handled)
      expect(form.errors).to eq(title: "required")

      form.handle_key(Charming::Events::KeyEvent.new(key: :tab, shift: true))
      form.handle_key(char("x"))
      ctrl_s = Charming::Events::KeyEvent.new(key: :s, char: "s", ctrl: true)
      expect(form.handle_key(ctrl_s)).to eq(Result.submitted(title: "x", color: "blue"))
      expect(form.errors).to be_empty
    end

    it "cancels on escape unless the active field consumes it" do
      expect(form.handle_key(key(:escape))).to eq(Result.cancelled)

      form.handle_key(key(:tab))
      form.handle_key(key(:enter)) # open the Select
      expect(form.handle_key(key(:escape))).to eq(Result.handled) # Select closes
      expect(form.handle_key(key(:escape))).to eq(Result.cancelled)
    end
  end

  describe Ratacharm::Components::Select do
    let(:select) { described_class.new(options: %w[red green blue]) }

    it "opens on enter, navigates, and selects" do
      expect(select.open?).to be false
      select.handle_key(key(:enter))
      expect(select.open?).to be true

      select.handle_key(key(:down))
      expect(select.handle_key(key(:enter))).to eq(Result.selected("green"))
      expect(select.open?).to be false
      expect(select.selected_option).to eq("green")
    end

    it "swallows keys while open and closes on escape" do
      select.handle_key(key(:enter))
      expect(select.handle_key(key(:q))).to eq(Result.handled)
      expect(select.handle_key(key(:escape))).to eq(Result.handled)
      expect(select.open?).to be false
      expect(select.handle_key(key(:q))).to be_nil
    end

    it "opens on click and picks the clicked option row" do
      select.handle_mouse(click(0))
      expect(select.open?).to be true

      expect(select.handle_mouse(click(3))).to eq(Result.selected("blue"))
      expect(select.open?).to be false
    end
  end

  describe Ratacharm::Components::TextArea do
    let(:input) { described_class.new(value: "ab\ncd") }

    def char(c)
      Charming::Events::KeyEvent.new(key: c.to_sym, char: c)
    end

    it "captures text; enter inserts a newline instead of submitting" do
      expect(input.captures_text?).to be true

      input.handle_key(char("!"))
      input.handle_key(key(:enter))
      input.handle_key(char("z"))
      expect(input.value).to eq("ab\ncd!\nz")
    end

    it "moves across line boundaries and joins lines with backspace" do
      input.handle_key(key(:up))       # row 0, col clamped
      input.handle_key(key(:right))    # end of "ab" → wraps to row 1, col 0
      expect([input.cursor_row, input.cursor_col]).to eq([1, 0])

      input.handle_key(key(:backspace))
      expect(input.value).to eq("abcd")
      expect([input.cursor_row, input.cursor_col]).to eq([0, 2])
    end

    it "places the cursor from clicks and pastes multiline text" do
      input.handle_mouse(click(0).with(x: 1))
      input.handle_paste(Charming::Events::PasteEvent.new(text: "X\r\nY\e"))
      expect(input.value).to eq("aX\nYb\ncd")
      expect([input.cursor_row, input.cursor_col]).to eq([1, 1])
    end
  end

  describe Ratacharm::Components::Modal do
    let(:modal) { described_class.new(message: "Sure?") }

    it "submits on y/enter, cancels on n/escape, swallows everything else" do
      expect(modal.handle_key(key(:y))).to eq(Result.submitted(true))
      expect(modal.handle_key(key(:enter))).to eq(Result.submitted(true))
      expect(modal.handle_key(key(:n))).to eq(Result.cancelled)
      expect(modal.handle_key(key(:escape))).to eq(Result.cancelled)
      expect(modal.handle_key(key(:q))).to eq(Result.handled)
    end

    it "supports live callable messages" do
      count = 3
      live = described_class.new(message: -> { "now #{count}" })

      expect(live.message).to eq("now 3")
    end
  end

  describe Ratacharm::Components::Tree do
    let(:tree) do
      described_class.new(nodes: [
        {label: "src", children: [
          {label: "a.rb", value: 1},
          {label: "lib", children: [{label: "b.rb", value: 2}]}
        ]},
        {label: "README", value: 3}
      ])
    end

    it "starts collapsed; enter toggles branches, left collapses" do
      expect(tree.rows.map { |r| r[:node][:label] }).to eq(["src", "README"])

      tree.handle_key(key(:enter))
      expect(tree.rows.length).to eq(4)

      tree.handle_key(key(:left))
      expect(tree.rows.length).to eq(2)
    end

    it "selects leaves with enter and jumps to the parent with left" do
      tree.handle_key(key(:right))
      tree.handle_key(key(:down))
      expect(tree.handle_key(key(:enter))).to eq(Result.selected({label: "a.rb", value: 1}))

      tree.handle_key(key(:left))
      expect(tree.selected_node[:label]).to eq("src")
    end

    it "toggles branches on click and keeps expansion across nodes= refreshes" do
      expect(tree.handle_mouse(click(0))).to eq(Result.handled)
      expect(tree.rows.length).to eq(4)

      tree.nodes = tree.nodes.map(&:dup)
      expect(tree.rows.length).to eq(4) # label-path keyed expansion survives
    end
  end

  describe "focus indicator" do
    it "defaults to unfocused on every component" do
      expect(Ratacharm::Components::Button.new(label: "x").focused).to be_falsy
    end

    it "is synced onto Component assigns by ControllerHelpers#draw" do
      focused_button = Ratacharm::Components::Button.new(label: "x")
      blurred_button = Ratacharm::Components::Button.new(label: "y")
      blurred_button.focused = true
      view = Ratacharm::View.new(one: focused_button, two: blurred_button, count: 3)

      helper = Object.new.extend(Ratacharm::ControllerHelpers)
      ring = Struct.new(:current).new(:one)
      helper.define_singleton_method(:focus) { ring }
      helper.send(:sync_focus, view)

      expect(focused_button.focused).to be true
      expect(blurred_button.focused).to be false
    end
  end

  describe Ratacharm::Components::Viewport do
    let(:viewport) { described_class.new(content: (1..30).map { |i| "line #{i}" }.join("\n")) }

    it "scrolls with keys and clamps at both ends" do
      viewport.handle_key(key(:page_down))
      expect(viewport.offset).to eq(10)

      viewport.handle_key(key(:end))
      expect(viewport.offset).to eq(29)

      viewport.handle_key(key(:down))
      expect(viewport.offset).to eq(29)

      viewport.handle_key(key(:home))
      expect(viewport.offset).to eq(0)
      expect(viewport.handle_key(key(:up))).to eq(Result.handled)
      expect(viewport.offset).to eq(0)
    end

    it "scrolls with the mouse wheel and ignores clicks" do
      wheel = Charming::Events::MouseEvent.new(button: 65, x: 0, y: 0)
      expect(viewport.handle_mouse(wheel)).to eq(Result.handled)
      expect(viewport.offset).to eq(3)

      expect(viewport.handle_mouse(click(0))).to be_nil
    end
  end
end
