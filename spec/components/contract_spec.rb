# frozen_string_literal: true

require "spec_helper"
require "prism"

# Rules every component follows (memory/componenti.md):
# - focusable? (Tab stops): components that take keys are stops; display-only
#   components and overlays opened with focus.push_scope are not;
# - draw never raises, whatever the area: empty, negative (view math such as
#   `area.height - 4` on a tiny terminal) or partly off-screen;
# - a pane past the screen's edges draws as its part on the screen: components
#   measure (scroll, center, page) what the screen shows;
# - the slot examples in the class comments work copied into a controller.
RSpec.describe "Component contract" do
  c = Ratacharm::Components
  kitty = Charming::Image::Source.new(data: "png", terminal: Charming::Image::Terminal.new(env: {"TERM" => "xterm-kitty"}))
  # More than a small screen shows, scrolled to the end where a component scrolls.
  long = (1..40).map { |n| "row #{n}" }

  # name => [builder, Tab stop?]
  components = {
    "ActivityIndicator" => [-> { c::ActivityIndicator.new }, false],
    "Audio" => [-> { c::Audio.new(player: Object.new.tap { |player| def player.playing? = false }) }, false],
    "Autocomplete" => [-> { c::Autocomplete.new(suggestions: long, value: "row") }, true],
    "Badge" => [-> { c::Badge.new(label: "v1") }, false],
    "BarChart" => [-> { c::BarChart.new(data: {a: 1, b: 3, c: 2, d: 5}) }, true],
    "Breadcrumbs" => [-> { c::Breadcrumbs.new(items: %w[home docs api guides reference]) }, false],
    "Button" => [-> { c::Button.new(label: "ok") }, true],
    "Calendar" => [-> { c::Calendar.new }, true],
    "Canvas" => [-> { c::Canvas.new }, false],
    "Chart" => [-> { c::Chart.new(series: [1, 3, 2, 5, 4]) }, true],
    "EmptyState" => [-> { c::EmptyState.new }, false],
    "Filepicker" => [-> { c::Filepicker.new(root: __dir__) }, true],
    "Form" => [-> { c::Form.new(fields: (1..8).map { |n| {name: :"f#{n}", label: "Field #{n}", input: c::TextInput.new(value: "value #{n} " * 5)} }) }, true],
    "Gauge" => [-> { c::Gauge.new }, false],
    "HelpOverlay" => [-> { c::HelpOverlay.new(bindings: {"q" => :quit, "j" => :down, "k" => :up}) }, false],
    "Image" => [-> { c::Image.new(source: kitty, rows: 2, cols: 2) }, false],
    "LineGauge" => [-> { c::LineGauge.new }, false],
    "List" => [-> { c::List.new(items: long, selected_index: 39) }, true],
    "Markdown" => [-> { c::Markdown.new(content: long.join("\n\n")) }, true],
    "Modal" => [-> { c::Modal.new(message: "Sure?") }, false],
    "MultiSelectList" => [-> { c::MultiSelectList.new(items: long, selected_index: 39) }, true],
    "Paginator" => [-> { c::Paginator.new(total: 30, per_page: 10) }, true],
    "Palette" => [-> { c::Palette.new(commands: long.map { |label| {label: label, value: label} }) }, false],
    "Paragraph" => [-> { c::Paragraph.new(text: long.join(" ")) }, false],
    "Progressbar" => [-> { c::Progressbar.new(total: 10) }, false],
    "RatatuiLogo" => [-> { c::RatatuiLogo.new }, false],
    "RatatuiMascot" => [-> { c::RatatuiMascot.new }, false],
    "Scrollbar" => [-> { c::Scrollbar.new(content_length: 50) }, true],
    "Select" => [-> { c::Select.new(options: long) }, true],
    "Sidebar" => [-> { c::Sidebar.new(routes: []) }, true],
    "Sparkline" => [-> { c::Sparkline.new(values: (1..40).to_a) }, false],
    "Spinner" => [-> { c::Spinner.new }, false],
    "StatusBar" => [-> { c::StatusBar.new(left: "left", right: "right") }, false],
    "Stopwatch" => [-> { c::Stopwatch.new }, false],
    "Table" => [-> { c::Table.new(rows: long.map { |row| [row, "x"] }, selected_index: 39) }, true],
    "Tabs" => [-> { c::Tabs.new(titles: %w[one two three four five six], selected_index: 5) }, true],
    "TextArea" => [-> { c::TextArea.new(value: long.join("\n")) }, true], # the cursor starts on the last line
    "TextInput" => [-> { c::TextInput.new(value: "abcdefghijklmnopqrstuvwxyz0123456789") }, true],
    "Timer" => [-> { c::Timer.new(duration: 5) }, false],
    "Toast" => [-> { c::Toast.new(message: "saved") }, true], # escape dismisses it
    "Tree" => [-> { c::Tree.new(nodes: long.map { |label| {label: label} }, cursor_index: 39) }, true],
    "Viewport" => [-> { c::Viewport.new(content: long.join("\n"), follow: true) }, true],
    # wrappers follow what they wrap
    "Block" => [-> { c::Block.new(child: c::List.new(items: long, selected_index: 39), title: "t") }, true],
    "Embed" => [-> { c::Embed.new(Charming::Components::TextInput.new) }, true]
  }

  it "covers every component" do
    all = c.constants.map { |name| c.const_get(name) }.grep(Class).select { |klass| klass <= Ratacharm::Component }

    expect(all.map { |klass| klass.name.split("::").last }.sort).to eq(components.keys.sort)
  end

  it "makes the components that take keys Tab stops, and no others" do
    wrong = components.reject { |_, (build, stop)| build.call.focusable? == stop }.keys

    expect(wrong).to be_empty
  end

  it "makes Block and Embed Tab stops only around something that takes keys" do
    expect(c::Block.new(child: c::Paragraph.new(text: "x")).focusable?).to be false
    expect(c::Embed.new(Charming::Components::Badge.new("v1")).focusable?).to be false
  end

  it "makes a Block around a plain View a Tab stop only when the View takes keys" do
    keys = Class.new(Ratacharm::View) { def handle_key(_event) = nil }

    expect(c::Block.new(child: Ratacharm::View.new).focusable?).to be false
    expect(c::Block.new(child: keys.new).focusable?).to be true
    expect([c::List.new(items: %w[a]), c::TextInput.new].map { |child| c::Block.new(child: child).focusable? }).to eq([true, true])
  end

  def constants(node)
    return [node.full_name] if node.is_a?(Prism::ConstantReadNode) || node.is_a?(Prism::ConstantPathNode)

    node.compact_child_nodes.flat_map { |child| constants(child) }
  end

  # Six examples said Paragraph.new and the like: NameError at the first draw.
  it "names the constants of the slot examples in the comments as a controller finds them" do
    lib = File.dirname($LOADED_FEATURES.find { |path| path.end_with?("/ratacharm/component.rb") }) # bin/mutate's copy too
    examples = Dir[File.join(lib, "components", "*.rb")].flat_map do |path|
      File.readlines(path, encoding: Encoding::UTF_8).filter_map { |line| line[/^ *# {2,}(slot\b.*)/, 1] } # not the locale's encoding
    end

    expect(examples).not_to be_empty
    expect(examples.reject { |example| Prism.parse(example).success? }).to be_empty # each is one line: none is read in part
    expect(examples.reject { |example| constants(Prism.parse(example).value).all? { |name| Object.const_defined?(name) } }).to be_empty
  end

  components.each do |name, (build, _)|
    it "draws #{name} on empty, negative and off-screen areas without raising" do
      component = build.call
      component.focused = true
      [[0, 0, 0, 0], [2, 2, -1, -2], [0, 0, 5, -1], [0, 0, -3, 2], [-2, -1, 3, 2], [8, 4, 6, 3], [12, 7, 3, 2], [10, 0, 3, 2]].each do |x, y, width, height|
        draw_text(width: 10, height: 5) { |frame, _| component.draw(frame, RatatuiRuby::Layout::Rect.new(x: x, y: y, width: width, height: height)) }
      end
    end

    it "draws #{name} in a pane past the screen's edges as in the pane's part on the screen" do
      screens = [[40, 20], [16, 6]].map do |width, height|
        component = build.call
        component.focused = true
        pane = RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: width, height: height)
        2.times.map { draw_text(width: 16, height: 6) { |frame, _| component.draw(frame, pane) } }.last # the second draw sees the first's measures
      end

      expect(screens.first).to eq(screens.last)
    end
  end
end
