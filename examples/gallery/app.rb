# frozen_string_literal: true

# Gallery of all 44 Ratacharm components, one screen per group: Input, Lists,
# Data, Feedback, Overlays and Media. A shared Ratacharm::Layout frames every
# page with the route Sidebar, Breadcrumbs, a Badge and a StatusBar showing the
# last value a component produced, then the page's key hints.
# Keys: up/down + enter (or a click) on the sidebar switch pages; tab and
# shift+tab move the focus through the page; ctrl+p opens the command palette,
# ctrl+t the theme picker (every component follows the theme) and ? the key
# help on every page; q quits (ctrl+c while typing).
# Overlays: m modal, t toast. Feedback: -/= progress, space stopwatch, r timer,
# e empty state. Media: p plays a short beep, s stops it.
# Run with: bundle exec ruby examples/gallery/app.rb
require "ratacharm"
require "tempfile"
require "zlib"

module GalleryDemo
  Components = Ratacharm::Components
  Constraint = RatatuiRuby::Layout::Constraint

  def self.split(area, direction, *constraints)
    RatatuiRuby::Layout::Layout.split(area, direction: direction, constraints: constraints)
  end

  # A 64x64 gradient as a minimal truecolor PNG, written by hand (as in examples/image).
  def self.png(size = 64)
    raw = (0...size).map { |y| "\0" + (0...size).map { |x| [x * 255 / size, y * 255 / size, 160].pack("C3") }.join }.join
    chunk = ->(type, data) { [data.bytesize].pack("N") + type + data + [Zlib.crc32(type + data)].pack("N") }
    "\x89PNG\r\n\x1a\n".b + chunk.call("IHDR", [size, size, 8, 2, 0, 0, 0].pack("NNC5")) +
      chunk.call("IDAT", Zlib::Deflate.deflate(raw)) + chunk.call("IEND", "")
  end

  # A 0.3 s 880 Hz beep as 16-bit mono PCM WAV (as in examples/audio), written on the first play
  # to a file only this run has. @chime holds the Tempfile: Ruby deletes the file with it.
  def self.chime(seconds: 0.3, hz: 880, rate: 22_050)
    @chime ||= Tempfile.new(["chime", ".wav"], binmode: true).tap do |file|
      data = Array.new((seconds * rate).to_i) { |i| (Math.sin(2 * Math::PI * hz * i / rate) * 12_000).round }.pack("s<*")
      file.write("RIFF".b + [36 + data.bytesize].pack("V") + "WAVEfmt ".b +
        [16, 1, 1, rate, rate * 2, 2, 16].pack("VvvVVvv") + "data".b + [data.bytesize].pack("V") + data)
      file.close
    end
    @chime.path
  end

  # The chrome every page shares: the route sidebar, a header with the
  # breadcrumbs and a version badge, the status bar; the page goes in between.
  class GalleryLayout < Ratacharm::Layout
    EDGE = RatatuiRuby::Widgets::Block.new(borders: [:right], border_style: {fg: :dark_gray})

    def panes(area)
      rects = regions(area)
      {sidebar: rects[:sidebar], crumbs: rects[:crumbs], **super}
    end

    def content_area(area) = regions(area)[:content]

    def draw(frame, area)
      rects = regions(area)
      frame.render_widget(EDGE, rects[:side])
      sidebar.draw(frame, rects[:sidebar])
      crumbs.draw(frame, rects[:crumbs])
      badge.draw(frame, rects[:badge])
      Components::StatusBar.new(left: status, right: hints, theme: theme).draw(frame, rects[:footer])
      super
    end

    private

    def badge = @badge ||= Components::Badge.new(label: "ratacharm #{Ratacharm::VERSION}", theme: theme)

    def regions(area)
      body, footer = GalleryDemo.split(area, :vertical, Constraint.fill(1), Constraint.length(1))
      side, _gap, main = GalleryDemo.split(body, :horizontal, Constraint.length(15), Constraint.length(1), Constraint.fill(1))
      header, content = GalleryDemo.split(main, :vertical, Constraint.length(1), Constraint.fill(1))
      crumbs, badge_rect = GalleryDemo.split(header, :horizontal, Constraint.fill(1), Constraint.length(badge.width))
      {side: side, sidebar: EDGE.inner(side), crumbs: crumbs, badge: badge_rect, content: content, footer: footer}
    end
  end

  # A page: its components stacked in columns, each under a label naming its
  # class (in the focus style while focused); the key help goes over it all.
  class PageView < Ratacharm::View
    LABELS = {}.freeze # pane => label instead of the class name; nil: none

    def draw(frame, area)
      panes(area).each do |name, rect|
        component = send(name)
        label = self.class::LABELS.fetch(name) { component.class.name.split("::").last }
        if label
          style = component.focused ? Ratacharm::Component::FOCUS_STYLE : theme_style(:muted, {fg: :dark_gray})
          frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: label, style: style), rect.with(y: rect.y - 1, height: 1))
        end
        component.draw(frame, rect)
      end
      help&.draw(frame, area)
    end

    private

    # Two columns, two cells apart.
    def columns(area, left = Constraint.fill(1))
      first, _gap, second = GalleryDemo.split(area, :horizontal, left, Constraint.length(2), Constraint.fill(1))
      [first, second]
    end

    # Stacks [pane, rows] down *column*: a label row, the pane, a blank row.
    # nil rows take what the panes below leave; panes past the bottom shrink to nothing.
    def stack(column, *items)
      top = column.y
      items.each_with_index.to_h do |(name, rows), index|
        room = [column.bottom - top - 1, 0].max
        rows ||= room - items.drop(index + 1).sum { |_, below| below.to_i + 2 }
        rect = column.with(y: [top + 1, column.bottom].min, height: rows.clamp(0, room))
        top = rect.bottom + 1
        [name, rect]
      end
    end
  end

  class InputView < PageView
    def panes(area)
      left, right = columns(area)
      {**stack(left, [:name, 1], [:counter, 1], [:language, 5], [:color, color.height]), # the dropdown opens into free rows
       **stack(right, [:notes, nil], [:signup, signup.height])}
    end
  end

  class ListsView < PageView
    LABELS = {fruits: "List + Scrollbar", scrollbar: nil}.freeze

    def panes(area)
      left, right = columns(area)
      rects = stack(left, [:fruits, 6], [:toppings, 4], [:files, nil])
      rects[:fruits], rects[:scrollbar] = GalleryDemo.split(rects[:fruits], :horizontal, Constraint.fill(1), Constraint.length(1))
      rects.merge(stack(right, [:tree, 7], [:tabs, 1], [:viewport, nil]))
    end
  end

  class DataView < PageView
    def panes(area)
      left, right = columns(area)
      rects = stack(left, [:table, 5], [:pager, 1], [:calendar, 8], [:sparkline, nil])
      rects[:calendar] = rects[:calendar].with(width: [calendar.width, rects[:calendar].width].min) # header centered on the grid
      rects.merge(stack(right, [:bars, 6], [:chart, 7], [:canvas, nil]))
    end
  end

  class FeedbackView < PageView
    def panes(area)
      left, right = columns(area)
      {**stack(left, [:spinner, 1], [:activity, 1], [:countdown, 1], [:stopwatch, 1]),
       **stack(right, [:gauge, 1], [:line_gauge, 1], [:progressbar, 1], [:empty, nil])}
    end
  end

  class OverlaysView < PageView
    LABELS = {modal_button: "Modal", palette_button: "Palette", help_button: "HelpOverlay", toast_button: "Toast", toast: nil}.freeze

    # The toast pane comes last: it wins the clicks.
    def panes(area)
      left, right = columns(area)
      rects = stack(left, [:modal_button, 1], [:palette_button, 1], [:help_button, 1], [:toast_button, 1], [:about, nil])
      toast ? rects.merge(toast: toast.rect(right)) : rects
    end

    def draw(frame, area)
      super
      modal&.draw(frame, area)
    end
  end

  class MediaView < PageView
    def panes(area)
      left, right = columns(area, Constraint.length(mascot.width))
      {**stack(left, [:mascot, mascot.height], [:logo, logo.height]),
       **stack(right, [:image, 5], [:audio, 1], [:wrapped, 3], [:readme, nil])}
    end
  end

  # Every page: the layout, the sidebar and breadcrumbs, the palette (ctrl+p)
  # and the key help (?).
  class BaseController < Charming::Controller
    include Ratacharm::ControllerHelpers
    include Ratacharm::Shell

    layout GalleryLayout

    key "q", :quit
    key "?", :open_help
    key "ctrl+p", :open_palette, scope: :global
    key "ctrl+t", :open_theme_palette, scope: :global
    {root: "Input", lists: "Lists", data: "Data", feedback: "Feedback", overlays: "Overlays", media: "Media"}.each do |name, title|
      command("Go to #{title}") { navigate name }
    end
    command "Quit", :quit

    on_select :sidebar, :go
    on_select :crumbs, :crumb
    on_cancel :help, :close_help

    slot(:sidebar) { Components::Sidebar.new(routes: application.routes.all, current: route&.name, title: "Pages") }
    slot(:crumbs) { Components::Breadcrumbs.new(items: ["Gallery", route&.title].compact) }
    slot(:help) { Components::HelpOverlay.for_controller(self.class) }

    def go(target) = (target.name == route&.name) ? show : navigate(target.name)

    def crumb(item) = (item == "Gallery") ? navigate(:root) : show

    def open_help(_ = nil)
      focus.push_scope([:help], origin: :modal) unless focus.focused?(:help)
      show
    end

    def close_help
      focus.pop_scope
      show
    end

    private

    # The page with the status (the last value a component produced) and the
    # page's key hints for the layout's status bar.
    def page(view, **components)
      draw view.new(**components, status: @status || "ready", hints: self.class::HINTS, help: (help if focus.focused?(:help)))
    end

    def report(status)
      @status = status
      show
    end
  end

  class InputController < BaseController
    HINTS = "tab next · enter submits · ? help"

    focus_ring :sidebar, :name, :counter, :language, :color, :notes, :signup # the form keeps tab: last
    on_submit :name, :greet
    on_select :counter, :count
    on_submit :language, :language_picked
    on_cancel :language, :language_cleared
    on_select :color, :color_picked
    on_submit :signup, :signed_up
    on_cancel :signup, :leave_form

    slot(:name) { Components::TextInput.new(placeholder: "your name, enter greets") }
    slot(:counter) { Components::Button.new(label: -> { "[ Pressed #{@presses.to_i} times ]" }) }
    slot(:language) do
      Components::Autocomplete.new(suggestions: %w[Ruby Rust Go Elixir Zig Crystal], placeholder: "a language", max_suggestions: 4)
    end
    slot(:color) { Components::Select.new(options: %w[red green blue]) }
    slot(:notes) { Components::TextArea.new(placeholder: "notes: enter adds a line") }
    slot(:signup) do
      Components::Form.new(fields: [
        {name: :email, required: true, input: Components::TextInput.new(placeholder: "you@example.com")},
        {name: :news, label: "Newsletter (space)", input: Components::Form::Confirm.new}
      ])
    end

    def show
      color.close unless focus.focused?(:color) # a click elsewhere leaves the dropdown open otherwise
      page(InputView, name: name, counter: counter, language: language, color: color, notes: notes, signup: signup)
    end

    def greet(value) = report("Hello, #{value.empty? ? "stranger" : value}!")

    def count(_)
      @presses = @presses.to_i + 1
      report("pressed #{@presses} times")
    end

    def language_picked(value) = report("language: #{value}")

    def language_cleared
      language.value = ""
      report("language: cleared")
    end

    def color_picked(value) = report("color: #{value}")

    def signed_up(values) = report("signed up: #{values[:email]}#{" + newsletter" if values[:news]}")

    # Tab stays inside a Form: esc hands the focus back to the ring.
    def leave_form
      focus.cycle
      report("form: left with esc")
    end
  end

  class ListsController < BaseController
    HINTS = "tab next · enter picks · ? help"
    FRUITS = %w[Apple Banana Cherry Durian Elderberry Fig Grape Honeydew Kiwi Lemon Mango].freeze
    TREE = [
      {label: "app", expanded: true, children: [
        {label: "controllers", children: [{label: "input_controller.rb"}, {label: "lists_controller.rb"}]},
        {label: "views", children: [{label: "page_view.rb"}]}
      ]},
      {label: "config", children: [{label: "routes.rb"}]},
      {label: "README.md"}
    ].freeze
    TEXTS = {
      "Lorem" => (1..40).map { |i| "line #{i}: j/k or wheel scrolls" }.join("\n"),
      "Squares" => (1..40).map { |i| "#{i} squared is #{i * i}" }.join("\n"),
      "About" => "The Tabs above pick what this\nViewport shows: left/right\nswitch, enter reports the tab."
    }.freeze

    focus_ring :sidebar, :fruits, :scrollbar, :toppings, :files, :tree, :tabs, :viewport
    on_select :fruits, :fruit_picked
    on_submit :toppings, :toppings_picked
    on_select :files, :file_picked
    on_select :tree, :node_picked
    on_select :tabs, :tab_picked

    slot(:fruits) { Components::List.new(items: FRUITS) }
    slot(:scrollbar) { Components::Scrollbar.new(content_length: FRUITS.size) }
    slot(:toppings) { Components::MultiSelectList.new(items: %w[cheese olives basil mushrooms], max_selections: 3) }
    slot(:files) { Components::Filepicker.new(root: __dir__) }
    slot(:tree) { Components::Tree.new(nodes: TREE) }
    slot(:tabs) { Components::Tabs.new(titles: TEXTS.keys) }
    slot(:viewport) { Components::Viewport.new(content: TEXTS.values.first) }

    def show
      # The bar and the list move on their own: whichever moved since the last draw leads.
      if scrollbar.position == @synced
        scrollbar.position = fruits.selected_index.to_i
      else
        fruits.state.select(scrollbar.position)
      end
      @synced = scrollbar.position
      text = TEXTS.fetch(tabs.selected_title)
      viewport.scroll_to(0) unless viewport.content.equal?(text) # another tab: its text from the top
      viewport.content = text
      page(ListsView, fruits: fruits, scrollbar: scrollbar, toppings: toppings, files: files, tree: tree, tabs: tabs, viewport: viewport)
    end

    def fruit_picked(fruit) = report("fruit: #{fruit}")

    def toppings_picked(items) = report("toppings: #{items.empty? ? "none" : items.join(", ")}")

    def file_picked(path) = report("file: #{File.basename(path)}")

    def node_picked(node) = report("tree: #{node[:label]}")

    def tab_picked(index) = report("tab: #{tabs.titles[index]}")
  end

  class DataController < BaseController
    HINTS = "tab next · arrows move · ? help"
    PLANETS = [%w[Mercury 0.39 0], %w[Venus 0.72 0], %w[Earth 1.00 1], %w[Mars 1.52 2],
      %w[Jupiter 5.20 95], %w[Saturn 9.58 146], %w[Uranus 19.2 28], %w[Neptune 30.1 16]].freeze

    focus_ring :sidebar, :table, :pager, :calendar, :bars, :chart # the canvas takes clicks only
    on_select :table, :planet_picked
    on_select :calendar, :date_picked
    on_select :bars, :bar_picked
    on_select :chart, :point_picked
    on_select :canvas, :dot_placed

    slot(:table) { Components::Table.new(header: %w[Planet AU Moons]) }
    slot(:pager) { Components::Paginator.new(total: PLANETS.size, per_page: 4) }
    slot(:calendar) { Components::Calendar.new }
    slot(:sparkline) { Components::Sparkline.new(values: Array.new(80) { |i| (Math.sin(i / 4.0) * 40 + 50).round }) }
    slot(:bars) { Components::BarChart.new(data: {"Mon" => 3, "Tue" => 7, "Wed" => 5, "Thu" => 9, "Fri" => 4}) }
    slot(:chart) { Components::Chart.new(series: [3, 5, 2, 8, 6, 9, 4, 7]) }
    slot(:canvas) { Components::Canvas.new(shapes: -> { [RatatuiRuby::Widgets::Shape::Label.new(x: 2, y: 85, text: "click to draw"), *dots] }) }

    def show
      table.rows = pager.page_items(PLANETS)
      page(DataView, table: table, pager: pager, calendar: calendar, sparkline: sparkline, bars: bars, chart: chart, canvas: canvas)
    end

    def planet_picked(row) = report("planet: #{row[0]}, #{row[1]} AU")

    def date_picked(date) = report("date: #{date}")

    def bar_picked((day, value)) = report("bar: #{day} #{value}")

    def point_picked((x, y)) = report("point: #{x}, #{y}")

    def dot_placed((x, y))
      dots << RatatuiRuby::Widgets::Shape::Circle.new(x: x, y: y, radius: 3, color: :yellow)
      report("canvas: #{x.round}, #{y.round}")
    end

    private

    def dots = @dots ||= []
  end

  class FeedbackController < BaseController
    HINTS = "-/= progress · e state · ? help"
    EMPTY_STATES = {"empty" => {}, "loading" => {loading: true}, "error" => {error: "Feed unreachable", help: "e: next state"}}.freeze

    timer :spin, every: 0.1, action: :spin
    timer :clock, every: 1, action: :clock
    key "-", :less_progress
    key "=", :more_progress
    key "space", :toggle_stopwatch
    key "r", :restart_timer
    key "e", :next_empty_state

    slot(:spinner) { Components::Spinner.new(style: :dots, label: "spinning") }
    slot(:activity) { Components::ActivityIndicator.new(label: "Working", fallback_label: "Busy") }
    slot(:countdown) { Components::Timer.new(duration: 90, label: "tea") }
    slot(:stopwatch) { Components::Stopwatch.new(label: "elapsed").start }
    slot(:gauge) { Components::Gauge.new(total: 10) }
    slot(:line_gauge) { Components::LineGauge.new(total: 10) }
    slot(:progressbar) { Components::Progressbar.new(total: 10, gradient: %w[#ff5f6d #ffc371]) }

    def show
      @progress ||= 4
      [gauge, line_gauge, progressbar].each { |bar| bar.value = @progress }
      empty = Components::EmptyState.new(message: "No messages yet.", **EMPTY_STATES.values[@state.to_i])
      page(FeedbackView, spinner: spinner, activity: activity, countdown: countdown, stopwatch: stopwatch,
        gauge: gauge, line_gauge: line_gauge, progressbar: progressbar, empty: empty)
    end

    def spin
      spinner.tick
      activity.tick
      show
    end

    def clock
      countdown.tick
      stopwatch.tick
      show
    end

    def less_progress = progress(-1)

    def more_progress = progress(+1)

    def toggle_stopwatch = report("stopwatch: #{stopwatch.toggle.running? ? "running" : "paused"}")

    def restart_timer = report("timer: #{countdown.reset.remaining} s left")

    def next_empty_state
      @state = (@state.to_i + 1) % EMPTY_STATES.size
      report("EmptyState: #{EMPTY_STATES.keys[@state]}")
    end

    private

    def progress(delta)
      @progress = (@progress + delta).clamp(0, 10)
      report("progress: #{@progress * 10}%")
    end
  end

  class OverlaysController < BaseController
    HINTS = "m modal · t toast · ctrl+p palette"
    ABOUT = "Overlays go over the page and take the keys while open. Modal: y or n. " \
      "Palette: type to filter, enter runs. HelpOverlay: any key closes it. Toast: esc, a click or 3 s dismiss it."

    focus_ring :sidebar, :modal_button, :palette_button, :help_button, :toast_button, :toast
    key "m", :open_modal
    key "t", :show_toast
    timer :toast_expiry, every: 3, action: :hide_toast, autostart: false
    on_select :modal_button, :open_modal
    on_select :palette_button, :open_palette
    on_select :help_button, :open_help
    on_select :toast_button, :show_toast
    on_submit :modal, :modal_confirmed
    on_cancel :modal, :modal_cancelled
    on_cancel :toast, :hide_toast

    slot(:modal_button) { Components::Button.new(label: "[ Open ]  m") }
    slot(:palette_button) { Components::Button.new(label: "[ Open ]  ctrl+p") }
    slot(:help_button) { Components::Button.new(label: "[ Open ]  ?") }
    slot(:toast_button) { Components::Button.new(label: "[ Show ]  t") }
    slot(:about) { Components::Paragraph.new(text: ABOUT) }
    slot(:modal) { Components::Modal.new(title: "Modal", message: "A Modal takes every key until you answer. Confirm?") }
    slot(:toast) { Components::Toast.new(message: "Saved! Gone in 3 s.", kind: :success) }

    def show
      page(OverlaysView, modal_button: modal_button, palette_button: palette_button, help_button: help_button,
        toast_button: toast_button, about: about, modal: (modal if focus.focused?(:modal)), toast: (toast if @toast))
    end

    def open_palette(_ = nil) = super()

    def open_modal(_ = nil)
      focus.push_scope([:modal], origin: :modal)
      show
    end

    def modal_confirmed(_) = close_modal("modal: confirmed")

    def modal_cancelled = close_modal("modal: cancelled")

    def show_toast(_ = nil)
      @toast = true
      start_timer(:toast_expiry)
      report("toast: shown")
    end

    def hide_toast
      @toast = false
      stop_timer(:toast_expiry)
      show
    end

    private

    def close_modal(status)
      focus.pop_scope
      report(status)
    end
  end

  class MediaController < BaseController
    HINTS = "p plays · s stops · ? help"
    README = <<~MARKDOWN
      # Markdown

      Charming renders it, **ratatui** draws it:

      - headings, *emphasis*, lists
      - `code` and quotes

      > j/k scroll it while focused.
    MARKDOWN

    focus_ring :sidebar, :readme, :wrapped
    key "p", :play
    key "s", :stop
    timer :audio_ui, every: 0.25, action: :refresh_audio, autostart: false # keeps ▶/■ live while playing
    on_select :wrapped, :tab_picked

    slot(:mascot) { Components::RatatuiMascot.new }
    slot(:logo) { Components::RatatuiLogo.new }
    slot(:image) do
      source = Charming::Image::Source.new(data: GalleryDemo.png, terminal: Charming::Image::Terminal.new)
      Components::Image.new(source: source, rows: 5, cols: 10, fallback: "No Kitty graphics here: open the gallery in Kitty or Ghostty for the image.")
    end
    slot(:audio) { Components::Audio.new(player: player, label: "chime.wav") }
    slot(:wrapped) do
      Components::Block.new(title: "Embed: Charming TabBar",
        child: Components::Embed.new(Charming::Components::TabBar.new(tabs: %w[alpha beta gamma])))
    end
    slot(:readme) { Components::Markdown.new(content: README) }

    def show
      image.register_transmit # inside the dispatch: the image data goes out ahead of the frame
      page(MediaView, mascot: mascot, logo: logo, image: image, audio: audio, wrapped: wrapped, readme: readme)
    end

    def play
      return report("audio: no player on PATH (ffplay, paplay, aplay...)") unless player.available?

      player.play(GalleryDemo.chime)
      start_timer(:audio_ui)
      report("audio: playing")
    end

    def stop
      player.stop
      report("audio: stopped")
    end

    def refresh_audio
      stop_timer(:audio_ui) unless player.playing?
      show
    end

    def tab_picked(index) = report("TabBar: tab #{index + 1}")

    # The page goes, on navigation or on quit. Windows does not delete a file
    # in use: a player still running would leave the beep's behind.
    def screen_exited
      super # Shell closes the palette
      player.stop if player.playing?
    end

    private

    # Runtime engine handle: built once in the session, never per render.
    def player = session[:player] ||= Charming::Audio::Player.new
  end

  class Application < Charming::Application
    Charming::UI::Theme.built_in_names.each { |name| theme name.to_sym, built_in: name }
    default_theme :tokyonight

    routes do
      root "input#show", title: "Input"
      screen :lists, "lists#show"
      screen :data, "data#show"
      screen :feedback, "feedback#show"
      screen :overlays, "overlays#show"
      screen :media, "media#show"
    end
  end
end

Ratacharm.run(GalleryDemo::Application.new)
