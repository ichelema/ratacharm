# frozen_string_literal: true

require "spec_helper"

module TreeSpecApp
  Rect = RatatuiRuby::Layout::Rect

  class ShowView < Ratacharm::View
    def panes(area) = {tree: Rect.new(x: 0, y: 1, width: area.width, height: area.height - 1)}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "picked: #{picked}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      tree.draw(frame, panes(area)[:tree])
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    on_select :tree, :pick
    slot(:tree) { Ratacharm::Components::Tree.new(nodes: [{label: "src", children: [{label: "a.rb"}]}]) }

    def show = draw(ShowView.new(tree: tree, picked: @picked))

    def pick(node) = (@picked = node[:label]) && show
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::Tree do
  let(:result) { Charming::Components::Result }
  let(:tree) do
    described_class.new(nodes: [
      {label: "src", children: [
        {label: "a.rb", value: 1},
        {label: "lib", children: [{label: "b.rb", value: 2}]}
      ]},
      {label: "README", value: 3}
    ])
  end
  let(:deep) do
    described_class.new(nodes: [
      {label: "a", children: [{label: "a1", children: [{label: "leaf"}]}]},
      {label: "b"}
    ])
  end
  let(:long) { described_class.new(nodes: (1..30).map { |i| {label: "n#{i}"} }) }

  def key(name) = Charming::Events::KeyEvent.new(key: name)

  def press(component, *names) = names.map { |name| component.handle_key(key(name)) }.last

  def pane_mouse(y, button: 0, x: 0) = Charming::Events::MouseEvent.new(button: button, x: x, y: y)

  def rect(x, y, width, height) = RatatuiRuby::Layout::Rect.new(x: x, y: y, width: width, height: height)

  def labels(tree) = tree.rows.map { |row| row[:node][:label] }

  it "paints the selected row with the theme's :selected, and the focus style while focused" do
    nord = Charming::UI::Theme.load_builtin("nord")
    cell = -> {
      headless(12, 3) {
        Ratacharm::Renderer.new.render(tree)
        RatatuiRuby.get_cell_at(3, 0)
      }
    }
    expect(cell.call.bg).to be_nil

    tree.app_theme = nord
    expect(cell.call.bg).to eq(Ratacharm::Theme.style(nord, :selected).bg)
    tree.focused = true
    expect(cell.call.fg).to eq(Ratacharm::Theme.style(nord, :title).fg)
  end

  it "starts collapsed; enter toggles branches, left/h collapse and l expands" do
    expect(tree.rows.map { |r| r[:node][:label] }).to eq(["src", "README"])

    tree.handle_key(key(:enter))
    expect(tree.rows.length).to eq(4)

    tree.handle_key(key(:left))
    expect(tree.rows.length).to eq(2)

    expect(tree.handle_key(key(:l))).to eq(result.handled)
    expect(tree.rows.length).to eq(4)
    expect(tree.handle_key(key(:h))).to eq(result.handled)
    expect(tree.rows.length).to eq(2)
  end

  it "selects leaves with enter and jumps to the parent with left" do
    tree.handle_key(key(:right))
    tree.handle_key(key(:down))
    expect(tree.handle_key(key(:enter))).to eq(result.selected({label: "a.rb", value: 1}))

    tree.handle_key(key(:left))
    expect(tree.selected_node[:label]).to eq("src")
  end

  it "toggles branches on click and keeps expansion across nodes= refreshes" do
    expect(tree.handle_mouse(pane_mouse(0))).to eq(result.handled)
    expect(tree.rows.length).to eq(4)

    tree.nodes = tree.nodes.map(&:dup)
    expect(tree.rows.length).to eq(4) # label-path keyed expansion survives
  end

  it "selects the clicked row through the scroll offset" do
    long.handle_key(key(:end))
    screen_text(long, width: 10, height: 6) # scrolled to n25-n30

    expect(long.handle_mouse(pane_mouse(0))).to eq(result.handled)
    expect(long.selected_node[:label]).to eq("n25")
  end

  it "draws and picks a node with an empty children Array as a leaf, as Charming does" do
    folder = {label: "empty_dir", children: []}
    leaf = described_class.new(nodes: [folder])

    expect(screen_text(leaf, width: 14, height: 1)).to eq(">   empty_dir \n")
    expect(leaf.handle_key(key(:enter))).to eq(result.selected(folder))
    expect(leaf.handle_mouse(pane_mouse(0))).to eq(result.handled)
    expect(screen_text(leaf, width: 14, height: 1)).to eq(">   empty_dir \n")

    expect(leaf.handle_key(key(:right))).to be_nil
    leaf.expand_all!
    leaf.nodes = [{label: "empty_dir", children: [{label: "new.rb"}]}]
    expect(labels(leaf)).to eq(["empty_dir"]) # neither the click, the key nor expand_all! left it expanded
  end

  it "expand_all! opens every branch" do
    expect(deep.rows.length).to eq(2)
    deep.expand_all!
    expect(deep.rows.length).to eq(4)
  end

  it "keeps the selected node when expand_all! adds rows above it" do
    tree.handle_key(key(:down))
    tree.expand_all!

    expect(tree.selected_node[:label]).to eq("README")
  end

  it "handles an empty tree, then selects the first node arriving" do
    empty = described_class.new(nodes: [])
    %i[down end right left enter].each { |name| empty.handle_key(key(name)) }

    expect(empty.handle_mouse(pane_mouse(0))).to be_nil
    expect(screen_text(empty.expand_all!, width: 8, height: 2).strip).to be_empty
    empty.nodes = [{label: "a"}]
    expect(empty.selected_node).to eq({label: "a"})
  end

  it "takes nodes: nil as an empty tree, as Charming does" do
    none = described_class.new(nodes: nil)

    expect(none.selected_node).to be_nil
    expect(none.handle_key(key(:down))).to eq(result.handled)
    expect(screen_text(none, width: 8, height: 2).strip).to be_empty
  end

  it "empties a full tree with nodes = nil, then takes nodes again" do
    long.handle_key(key(:end))
    screen_text(long, width: 10, height: 6) # scrolled to n25-n30
    long.nodes = nil
    press(long, :down, :end, :right, :left, :enter, :page_up)

    expect(long.handle_mouse(pane_mouse(0))).to be_nil
    expect(long.handle_mouse(pane_mouse(0, button: 65))).to eq(result.handled)
    expect([long.nodes, long.rows, long.selected_node]).to eq([nil, [], nil])
    expect(screen_text(long.expand_all!, width: 10, height: 6).strip).to be_empty
    long.nodes = [{label: "a"}]
    expect(long.selected_node).to eq({label: "a"})
  end

  {right: 2, middle: 1}.each do |name, button|
    it "neither selects nor opens a node on a #{name} click" do
      expect(tree.handle_mouse(pane_mouse(0, button: button))).to be_nil
      expect(tree.handle_mouse(pane_mouse(1, button: button))).to be_nil
      expect([tree.selected_index, labels(tree)]).to eq([0, %w[src README]])
    end
  end

  it "moves the selection with the wheel, down and up" do
    expect(deep.handle_mouse(pane_mouse(0, button: 65))).to eq(result.handled)
    expect(deep.selected_node[:label]).to eq("b")
    expect(deep.handle_mouse(pane_mouse(0, button: 64))).to eq(result.handled)
    expect(deep.selected_node[:label]).to eq("a")
  end

  it "pages by the pane height less one row and jumps with home/end" do
    expect(long.handle_key(key(:page_down))).to eq(result.handled)
    expect(long.selected_index).to eq(10) # PAGE before the first draw

    screen_text(long, width: 10, height: 6)
    long.handle_key(key(:page_down))
    expect(long.selected_index).to eq(15)
    long.handle_key(key(:end))
    expect(long.selected_node[:label]).to eq("n30")
    long.handle_key(key(:page_up))
    expect(long.selected_index).to eq(24)
    long.handle_key(key(:home))
    expect(long.selected_index).to eq(0)
  end

  it "keeps the window when the rows exactly fill the pane and the cursor moves up" do
    long.handle_key(key(:end))
    screen_text(long, width: 10, height: 6) # scrolled to n25-n30

    long.handle_key(key(:up))
    drawn = screen_text(long, width: 10, height: 6).lines.map { |line| line.chomp[0...-1].rstrip } # without the scrollbar column
    expect(drawn).to eq(["    n25", "    n26", "    n27", "    n28", ">   n29", "    n30"])
  end

  it "scrolls back by the one row the pane grew, the selection not on the last row, clicks following" do
    long.handle_key(key(:end))
    screen_text(long, width: 10, height: 6) # scrolled to n25-n30
    press(long, :up, :up, :up)

    drawn = screen_text(long, width: 10, height: 7).lines.map { |line| line.chomp[0...-1].rstrip } # without the scrollbar column
    expect(drawn).to eq(["    n24", "    n25", "    n26", ">   n27", "    n28", "    n29", "    n30"])
    long.handle_mouse(pane_mouse(0))
    expect(long.selected_node[:label]).to eq("n24")
  end

  it "pages, ends and rewinds in a pane taller than the screen as in a pane the screen's height" do
    walk = lambda do |pane_height|
      tree = described_class.new(nodes: (1..30).map { |i| {label: "n#{i}"} })
      drawn = -> { draw_text(width: 10, height: 6) { |frame, _| tree.draw(frame, rect(0, 0, 10, pane_height)) } }
      drawn.call
      %i[page_down page_down end up up up up up up page_up].map { |name| tree.handle_key(key(name)) && [tree.selected_index, drawn.call] }
    end

    expect(walk.call(10)).to eq(walk.call(6))
  end

  it "draws its scrollbar on the last column the screen shows" do
    drawn = draw_text(width: 10, height: 6) { |frame, _| long.draw(frame, rect(0, 0, 30, 6)) }

    expect(drawn.lines.map { |line| line.chomp[-1] }.join).to eq("▲█║║║▼")
  end

  it "takes Charming's cursor_index: and keymap: options, and tolerates the others" do
    picked = described_class.new(nodes: [{label: "a"}, {label: "b"}], cursor_index: 5, keymap: nil, height: 3)

    expect(picked.cursor_index).to eq(1) # clamped
    expect(picked.selected_node[:label]).to eq("b")
    expect(picked.handle_key(key(:k))).to be_nil
    expect(picked.handle_key(key(:up))).to eq(result.handled)
    expect(picked.cursor_index).to eq(0)
  end

  it "opens nodes that arrive with expanded: true and keeps the user's toggles across refreshes" do
    data = -> { [{label: "src", expanded: true, children: [{label: "a.rb"}]}] }
    seeded = described_class.new(nodes: data.call)
    expect(labels(seeded)).to eq(["src", "a.rb"])

    seeded.handle_key(key(:left))
    seeded.nodes = data.call
    expect(labels(seeded)).to eq(["src"])

    seeded.nodes = data.call + [{label: "lib", expanded: true, children: [{label: "b.rb"}]}]
    expect(labels(seeded)).to eq(["src", "lib", "b.rb"])

    held = seeded.nodes
    held << {label: "doc", expanded: true, children: [{label: "c.md"}]} # appended in place
    seeded.nodes = held
    expect(labels(seeded)).to eq(["src", "lib", "b.rb", "doc", "c.md"])
  end

  it "keeps a folder open when siblings with other labels come, go or move" do
    folder = {label: "a", children: [{label: "a1"}]}
    other = {label: "z", children: [{label: "z1"}]}
    moved = described_class.new(nodes: [folder, {label: "b"}])
    press(moved, :right)

    moved.nodes = [other, folder, {label: "b"}]
    expect(labels(moved)).to eq(%w[z a a1 b])
    moved.nodes = [{label: "b"}, other, folder]
    expect(labels(moved)).to eq(%w[b z a a1])
    moved.nodes = [folder]
    expect(labels(moved)).to eq(%w[a a1])
  end

  describe "sibling labels that repeat" do
    let(:twins) { described_class.new(nodes: twin_nodes) }

    # +"src": a new String every time, as YAML, JSON or the file system give it, not one frozen literal.
    def twin_nodes = %w[a.rb b.rb].map { |leaf| {label: +"src", children: [{label: +"lib", children: [{label: leaf}]}]} }

    it "opens and closes each one on its own, with its children" do
      press(twins, :down, :right, :down, :right) # the second src, then its lib
      expect(labels(twins)).to eq(%w[src src lib b.rb])

      press(twins, :home, :enter)
      expect(labels(twins)).to eq(%w[src lib src lib b.rb])

      twins.handle_mouse(pane_mouse(2))
      expect(labels(twins)).to eq(%w[src lib src])
    end

    it "tells apart equal Line labels too" do
      line = -> { RatatuiRuby::Text::Line.from_string("src") }
      lines = described_class.new(nodes: [{label: line.call, children: [{label: "a.rb"}]}, {label: line.call, children: [{label: "b.rb"}]}])
      press(lines, :right)
      expect(labels(lines)).to eq([line.call, "a.rb", line.call])
      lines.nodes = lines.nodes.map { |node| node.merge(label: line.call) }
      expect(labels(lines)).to eq([line.call, "a.rb", line.call])
    end

    it "takes a String and a subclass of String with the same text as one label" do
      safe = Class.new(String) # such as ActiveSupport::SafeBuffer
      press(twins, :down, :right)
      twins.nodes = twin_nodes.map { |node| node.merge(label: safe.new(node[:label])) }

      expect(labels(twins)).to eq(%w[src src lib])
    end

    it "takes labels that only share their hash as different" do # in Ruby false.hash == 0.0.hash
      folder = ->(label) { {label: label, children: [{label: "lib", children: [{label: "a.rb"}]}]} }
      mixed = described_class.new(nodes: [folder.call(false), folder.call(0.0)])
      press(mixed, :right, :down, :right, :end, :right)
      expect(labels(mixed)).to eq([false, "lib", "a.rb", 0.0, "lib"])

      mixed.nodes = [folder.call(0.0)]
      expect(labels(mixed)).to eq([0.0, "lib"])
    end

    it "keeps each one's state across nodes= refreshes and goes left to its own parent" do
      press(twins, :down, :right, :down, :right)
      twins.nodes = twin_nodes
      expect(labels(twins)).to eq(%w[src src lib b.rb])

      press(twins, :left, :left)
      expect(twins.selected_index).to eq(1)
    end

    it "does not count a sibling with an :id among them" do
      press(twins, :right)
      twins.nodes = [{id: 1, label: "src", children: [{label: "c.rb"}]}, *twins.nodes]

      expect(labels(twins)).to eq(%w[src src lib src])
    end

    it "keeps the selection on the row used when one node Hash is there twice" do
      shared = {label: "src", children: [{label: "a.rb"}]}
      same = described_class.new(nodes: [shared, shared])

      same.handle_mouse(pane_mouse(1))
      expect([labels(same), same.selected_index]).to eq([%w[src src a.rb], 1])
    end

    it "keeps the selection on the row used when two nodes share an :id and open together" do
      shared = described_class.new(nodes: [
        {id: 1, label: "src", children: [{label: "a.rb"}]},
        {id: 1, label: "src", children: [{label: "b.rb"}]}
      ])
      press(shared, :down, :right)
      expect([labels(shared), shared.selected_index]).to eq([%w[src a.rb src b.rb], 2])

      press(shared, :left)
      expect([labels(shared), shared.selected_index]).to eq([%w[src src], 1])
    end

    it "keeps folders with the same path below different parents apart" do
      folder = ->(leaf) { [{label: "lib", children: [{label: "x", children: [{label: leaf}]}]}] }
      apart = described_class.new(nodes: [{label: "a", children: folder.call("a.rb")}, {label: "b", children: folder.call("b.rb")}])
      press(apart, :right, :down, :right, :down, :right, :end, :right, :down, :right) # a, a/lib, a/lib/x, b, b/lib

      expect(labels(apart)).to eq(%w[a lib x a.rb b lib x])
    end

    it "keys expansion by :id when nodes have one" do
      nodes = ->(second) { [{id: 1, label: "src", children: [{label: "a.rb"}]}, {id: 2, label: second, children: [{label: "b.rb"}]}] }
      ids = described_class.new(nodes: nodes.call("src"))
      ids.handle_key(key(:down))
      ids.handle_key(key(:right))
      expect(labels(ids)).to eq(["src", "src", "b.rb"])

      ids.nodes = nodes.call("renamed")
      expect(labels(ids)).to eq(["src", "renamed", "b.rb"])
    end

    it "keeps the folders open below a node with an :id that changes its label" do
      nodes = ->(label) { [{id: 1, label: label, children: [{label: "lib", children: [{label: "a.rb"}]}]}] }
      renamed = described_class.new(nodes: nodes.call("src")).expand_all!

      renamed.nodes = nodes.call("app")
      expect(labels(renamed)).to eq(%w[app lib a.rb])
    end
  end

  # SystemStackError when Tree walks the nodes with a recursive method. The spec compares labels
  # only: Ruby's own ==, hash and inspect overflow on a Hash this deep.
  it "draws and walks a tree 10,000 levels deep" do
    chain = 9_999.downto(1).reduce({label: "leaf"}) { |child, depth| {label: "d#{depth}", children: [child]} }
    deepest = described_class.new(nodes: [chain]).expand_all!
    walk = ->(name) { deepest.handle_key(key(name)) && [deepest.selected_node[:label], deepest.rows.length] }

    expect(walk.call(:end)).to eq(["leaf", 10_000])
    expect(screen_text(deepest, width: 24, height: 5).lines.last).to start_with(">").and include(" leaf")
    expect(walk.call(:left)).to eq(["d9999", 10_000])
    expect(walk.call(:left)).to eq(["d9999", 9_999])
    expect(walk.call(:enter)).to eq(["d9999", 10_000])
    expect(walk.call(:home)).to eq(["d1", 10_000])
  end

  describe "drawing" do
    def cell_at(component, x, y, width:, height:)
      headless(width, height) do
        Ratacharm::Renderer.new.render(component)
        RatatuiRuby.get_cell_at(x, y)
      end
    end

    it "shows the rows above again after collapsing a long branch" do
      collapsing = described_class.new(nodes: [{label: "a"}, {label: "b"}, {label: "src", children: (1..30).map { |i| {label: "c#{i}"} }}])
      screen = nil
      [:down, :down, :right, *[:down] * 30, :left, :left].each do |name| # to the last child, its parent, collapse
        collapsing.handle_key(key(name))
        screen = screen_text(collapsing, width: 12, height: 6) # the runtime redraws after every key
      end

      expect(screen.lines.first(3).map(&:rstrip)).to eq(["    a", "    b", "> ▸ src"])
    end

    it "expands tabs in labels (ratatui drops them)" do
      expect(screen_text(described_class.new(nodes: [{label: "a\tb"}]), width: 16, height: 1)).to start_with(">   a     b")
    end

    # Encoding::CompatibilityError (UTF-8 and US-ASCII) joining the arrow and the label.
    it "draws labels read in a C locale or as bytes as UTF-8" do
      read = String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII) # File.read in a C locale
      tree = described_class.new(nodes: [{label: read, children: [{label: "\xC3\xA9t\xC3\xA9".b}]}]).expand_all! # ENV, File.binread

      expect(screen_text(tree, width: 12, height: 2).lines.map(&:rstrip)).to eq(["> ▾ café", "      été"])
    end

    # Encoding::CompatibilityError joining the arrow and the label.
    it "draws labels in ISO-8859-1 or Windows-1252" do
      tree = described_class.new(nodes: [
        {label: "Caffè".encode("ISO-8859-1"), children: [{label: "x"}]},
        {label: "“Tè” –".encode("Windows-1252"), children: [{label: "y"}]}
      ])

      expect(screen_text(tree, width: 12, height: 2).lines.map(&:rstrip)).to eq(["> ▸ Caffè", "  ▸ “Tè” –"])
    end

    it "draws styled Line and Span labels with their style" do
      red = RatatuiRuby::Style::Style.new(fg: :red)
      styled = described_class.new(nodes: [
        {label: RatatuiRuby::Text::Line.new(spans: [RatatuiRuby::Text::Span.new(content: "err", style: red)])},
        {label: RatatuiRuby::Text::Span.new(content: "warn", style: red)}
      ])

      expect(screen_text(styled, width: 12, height: 2).lines.map(&:rstrip)).to eq([">   err", "    warn"])
      expect(cell_at(styled, 4, 0, width: 12, height: 2).fg).to eq(:red)
      expect(cell_at(styled, 4, 1, width: 12, height: 2).fg).to eq(:red)
    end

    it "caps the indentation so deep labels stay in the pane" do
      chain = 12.downto(1).reduce({label: "leaf"}) { |child, depth| {label: "d#{depth}", children: [child]} }
      nested = described_class.new(nodes: [chain]).expand_all!
      nested.handle_key(key(:end))
      screen = screen_text(nested, width: 24, height: 13).lines.map(&:rstrip)

      expect(screen[1]).to eq("    ▾ d2") # shallow rows keep their indent
      expect(screen.last).to start_with(">").and end_with(" leaf")
    end

    it "draws the rows one column narrower when the scrollbar shows" do
      long.focused = true

      expect(cell_at(long, 10, 0, width: 12, height: 4).fg).to eq(:yellow) # the selected row
      expect(cell_at(long, 11, 0, width: 12, height: 4)).to have_attributes(symbol: "▲", fg: nil)
    end

    it "keeps the whole width in a pane too short to draw a scrollbar" do
      short = described_class.new(nodes: [{label: "abcdefgh"}, {label: "x"}, {label: "y"}])

      expect(screen_text(short, width: 12, height: 2).lines.first.chomp).to eq(">   abcdefgh")
      expect(short.handle_mouse(pane_mouse(1, x: 11))).to eq(result.handled)
    end

    it "moves the scrollbar thumb to the bottom on the last row" do
      long.handle_key(key(:end))
      column = screen_text(long, width: 10, height: 8).lines.map { |line| line.chomp[-1] }

      expect(column.join).to end_with("█▼")
    end

    it "ignores clicks on the scrollbar column" do
      branches = described_class.new(nodes: (1..10).map { |i| {label: "dir#{i}", children: [{label: "f#{i}"}]} })
      screen_text(branches, width: 16, height: 4)

      expect(branches.handle_mouse(pane_mouse(2, x: 15))).to be_nil
      expect(branches.selected_index).to eq(0)
      expect(branches.rows.length).to eq(10)
      expect(branches.handle_mouse(pane_mouse(2, x: 14))).to eq(result.handled)
      expect(branches.rows.length).to eq(11)
    end

    it "draws nothing in a zero-width pane, even with rows to scroll" do
      expect { headless(6, 5) { RatatuiRuby.draw { |frame| long.draw(frame, rect(0, 0, 0, 5)) } } }.not_to raise_error

      screen = draw_text(width: 6, height: 5) { |frame, _| long.draw(frame, rect(3, 0, 0, 5)) }
      expect(screen.strip).to be_empty
    end
  end

  describe "end to end" do
    it "toggles a branch once per click, not again while dragging, and picks a leaf with enter" do
      frames = run_app(TreeSpecApp::Application.new, click(4, 1), drag(5, 1), release(5, 1), keystroke("down"), keystroke("enter"), width: 20, height: 4)

      expect(frames.first).to include("▸ src")
      expect(frames.drop(1)).to all(include("▾ src")) # the drag and the release toggle nothing
      expect(frames.last).to include("picked: a.rb")
    end
  end
end
