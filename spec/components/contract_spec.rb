# frozen_string_literal: true

require "spec_helper"

# Rules every component follows (memory/componenti.md):
# - focusable? (Tab stops): components that take keys are stops; display-only
#   components and overlays opened with focus.push_scope are not;
# - draw never raises, whatever the area: empty, negative (view math such as
#   `area.height - 4` on a tiny terminal) or partly off-screen.
RSpec.describe "Component contract" do
  c = Ratacharm::Components
  kitty = Charming::Image::Source.new(data: "png", terminal: Charming::Image::Terminal.new(env: {"TERM" => "xterm-kitty"}))

  # name => [builder, Tab stop?]
  components = {
    "ActivityIndicator" => [-> { c::ActivityIndicator.new }, false],
    "Audio" => [-> { c::Audio.new(player: Object.new.tap { |player| def player.playing? = false }) }, false],
    "Autocomplete" => [-> { c::Autocomplete.new(suggestions: %w[apple banana]) }, true],
    "Badge" => [-> { c::Badge.new(label: "v1") }, false],
    "BarChart" => [-> { c::BarChart.new(data: {a: 1, b: 3}) }, true],
    "Breadcrumbs" => [-> { c::Breadcrumbs.new(items: %w[home docs]) }, false],
    "Button" => [-> { c::Button.new(label: "ok") }, true],
    "Calendar" => [-> { c::Calendar.new }, true],
    "Canvas" => [-> { c::Canvas.new }, false],
    "Chart" => [-> { c::Chart.new(series: [1, 3, 2]) }, true],
    "EmptyState" => [-> { c::EmptyState.new }, false],
    "Filepicker" => [-> { c::Filepicker.new(root: __dir__) }, true],
    "Form" => [-> { c::Form.new(fields: [{name: :name, label: "Name"}]) }, true],
    "Gauge" => [-> { c::Gauge.new }, false],
    "HelpOverlay" => [-> { c::HelpOverlay.new(bindings: {"q" => :quit}) }, false],
    "Image" => [-> { c::Image.new(source: kitty, rows: 2, cols: 2) }, false],
    "LineGauge" => [-> { c::LineGauge.new }, false],
    "List" => [-> { c::List.new(items: %w[a b]) }, true],
    "Markdown" => [-> { c::Markdown.new(content: "# Title\n\ntext") }, true],
    "Modal" => [-> { c::Modal.new(message: "Sure?") }, false],
    "MultiSelectList" => [-> { c::MultiSelectList.new(items: %w[a b]) }, true],
    "Paginator" => [-> { c::Paginator.new(total: 30, per_page: 10) }, true],
    "Palette" => [-> { c::Palette.new(commands: [{label: "Home", value: :home}]) }, false],
    "Paragraph" => [-> { c::Paragraph.new(text: "hello") }, false],
    "Progressbar" => [-> { c::Progressbar.new(total: 10) }, false],
    "RatatuiLogo" => [-> { c::RatatuiLogo.new }, false],
    "RatatuiMascot" => [-> { c::RatatuiMascot.new }, false],
    "Scrollbar" => [-> { c::Scrollbar.new(content_length: 50) }, true],
    "Select" => [-> { c::Select.new(options: %w[a b]) }, true],
    "Sidebar" => [-> { c::Sidebar.new(routes: []) }, true],
    "Sparkline" => [-> { c::Sparkline.new }, false],
    "Spinner" => [-> { c::Spinner.new }, false],
    "StatusBar" => [-> { c::StatusBar.new }, false],
    "Stopwatch" => [-> { c::Stopwatch.new }, false],
    "Table" => [-> { c::Table.new(rows: [%w[a b]]) }, true],
    "Tabs" => [-> { c::Tabs.new(titles: %w[one two]) }, true],
    "TextArea" => [-> { c::TextArea.new(value: "text") }, true],
    "TextInput" => [-> { c::TextInput.new(value: "text") }, true],
    "Timer" => [-> { c::Timer.new(duration: 5) }, false],
    "Toast" => [-> { c::Toast.new(message: "saved") }, true], # escape dismisses it
    "Tree" => [-> { c::Tree.new(nodes: [{label: "a", children: [{label: "b"}]}]) }, true],
    "Viewport" => [-> { c::Viewport.new(content: "a\nb\nc") }, true],
    # wrappers follow what they wrap
    "Block" => [-> { c::Block.new(child: c::List.new(items: %w[a])) }, true],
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

  components.each do |name, (build, _)|
    it "draws #{name} on empty, negative and off-screen areas without raising" do
      component = build.call
      component.focused = true
      [[0, 0, 0, 0], [2, 2, -1, -2], [0, 0, 5, -1], [0, 0, -3, 2], [-2, -1, 3, 2], [8, 4, 6, 3]].each do |x, y, width, height|
        draw_text(width: 10, height: 5) { |frame, _| component.draw(frame, RatatuiRuby::Layout::Rect.new(x: x, y: y, width: width, height: height)) }
      end
    end
  end
end
