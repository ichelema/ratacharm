# Ratacharm

[Charming](https://rubygems.org/gems/charming)'s Rails-like MVC — routes,
controllers, session state, timers, background tasks, generators — with
[RatatuiRuby](https://github.com/setdef/RatatuiRuby) as the rendering layer.

Charming's event-driven runtime repaints only when a controller responds, so an
idle app does no work. The views draw immediate-mode ratatui widgets, so the UI
is always a function of state, and crossterm drives the terminal on Linux, macOS
and Windows.

```
Charming::Application ─ routes ─▶ Charming::Controller (slots, key/on_select, state)
                                        │  draw MyView.new(...)   ← Ratacharm::ControllerHelpers
                                        ▼
Charming::Runtime (event loop, timers, tasks)
   backend:  Ratacharm::Backend   ← RatatuiRuby.poll_event → Charming::Events
   renderer: Ratacharm::Renderer  ← view.call(frame) inside RatatuiRuby.draw
                                        ▼
                          Ratacharm::View#draw(frame, area)  (ratatui widgets)
```

Ratacharm is a gem on top of Charming, not a fork: `Charming::Runtime` takes an
injected backend and renderer, and Ratacharm plugs into those two seams. Routes,
controllers, slots, key bindings, focus rings, timers, tasks, themes and
generators stay Charming's.

## Requirements

- Ruby 4.0 or later
- [charming](https://rubygems.org/gems/charming) 0.4.x
- [ratatui_ruby](https://github.com/setdef/RatatuiRuby) 1.5
- On Ruby 4.1, Rust and a C compiler: ratatui_ruby 1.5.2 and commonmarker 2.10.1 (a
  dependency of charming) have precompiled gems only up to Ruby 4.0, so they compile from
  source

## Installation

Ratacharm is not on rubygems.org yet. Point your Gemfile at a checkout:

```ruby
gem "ratacharm", path: "../ratacharm"
```

## Quick start

From a ratacharm checkout:

```sh
bundle install
bundle exec ruby exe/ratacharm new myapp
cd myapp
bundle install
bundle exec ratacharm generate screen home
```

The app opens on the first screen in `config/routes.rb`: to open on another one,
move its line to the top. Then:

```sh
bundle exec myapp        # on Windows: bundle exec ruby exe/myapp
bundle exec rspec
```

The generated Gemfile points at the ratacharm and charming checkouts the app was
generated from. The generated `ApplicationController` includes
`Ratacharm::ControllerHelpers` and `Ratacharm::Shell`: `ctrl+p` opens a command
palette with one command per generated screen, `q` quits.

## A screen

```ruby
module Demo
  class HomeController < ApplicationController
    on_select :hello, :greet
    on_select :counter, :increment

    slot(:hello) { Ratacharm::Components::Button.new(label: "[ Say hello ]") }
    slot(:counter) { Ratacharm::Components::Button.new(label: -> { "[ Count: #{@count} ]" }) }

    def show
      @count ||= 0
      draw Home::ShowView.new(hello: hello, counter: counter, greeting: @greeting)
    end

    private

    def greet(_)
      @greeting = "Hello!"
      show
    end

    def increment(_)
      @count += 1
      show
    end
  end

  module Home
    class ShowView < Ratacharm::View
      # Pure rect math: the same rects feed draw, mouse hit-testing and Tab.
      def panes(area) = {hello: rows(area)[0], counter: rows(area)[1]}

      def draw(frame, area)
        hello.draw(frame, rows(area)[0])
        counter.draw(frame, rows(area)[1])
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: greeting.to_s), rows(area)[2])
      end

      private

      def rows(area)
        line = RatatuiRuby::Layout::Constraint.length(1)
        RatatuiRuby::Layout::Layout.split(area.inner(1), direction: :vertical,
          constraints: [line, line, line, RatatuiRuby::Layout::Constraint.fill(1)])
      end
    end
  end
end
```

Tab moves the focus between the two buttons. Enter or space presses the focused
button, and a click presses the clicked one. The focused button shows the focus
style without any code in the view.

## Concepts

### Views

`Ratacharm::View` is immediate-mode: implement `draw(frame, area)` with
RatatuiRuby widgets. The keywords given to `new` become readers (`greeting`
above). `theme_style(:muted)` returns the app theme's style for a token, or nil
without a theme. `assigns`, `call`, `draw`, `panes` and Ruby's own methods of
every object (`hash`, `method`, `display`, …) cannot be assign names: `new`
raises ArgumentError. Methods a library adds to every object (ActiveSupport's
`presence` and `try` in a `--database` app) can, and so can the private ones
(Kernel's `select`, a top-level `def`): the view reads the assign over them,
and called with arguments, keywords or a block they keep working. A method of
the view's own class, or of a module it includes, stays the view's: an assign
of the same name does not replace it. `private :presence` or `public :select`
alone defines no method: the assign is still read. A `theme:` assign is the theme
the view paints with: give the component of a `slot(:theme)` another assign name.

`ControllerHelpers#draw` responds with the view itself. Do not pass Ratacharm
views to Charming's `render`: `render` turns every body into a String.
`draw` also takes a lambda that receives the frame.

The frame is a `Ratacharm::ClippedFrame`, with RatatuiRuby's frame interface:

- `render_widget` clips every rect to the buffer: a widget whose rect has a
  negative size, a negative origin or reaches past the screen is laid out
  again in the visible part of the rect (shifted, not cropped), or draws
  nothing when no part is visible. ratatui panics or raises on these rects.
  A Ratacharm component's `draw` likewise gets only the visible part of its
  rect, so it scrolls and lays out what the screen shows, and a pane's mouse
  target is that same part.
- Ratacharm components and views passed to `render_widget` draw themselves.
- Gauge and LineGauge ratios outside 0..1 (or NaN) are clamped, also inside the
  children of Block, Layout, Overlay and Center: ratatui panics on them.
- A `Widgets::Canvas` or `Widgets::Chart`, also inside those four, draws only
  its background or its axes when a bound is NaN, infinite or 1e300 or more in
  size, or when two bounds are in reverse order: on such bounds ratatui can loop
  forever.

String bodies (Charming's welcome and error screens, Charming string views)
still work: their ANSI styling becomes ratatui spans. Text read as bytes still
draws in string bodies and in `ActivityIndicator`, `Audio`, `Autocomplete`,
`Badge`, `BarChart`, `Block`, `Breadcrumbs`, `Button`, `Chart`, `EmptyState`,
`Filepicker`, `Form`, `Gauge`, `HelpOverlay`, `Image` (fallback text),
`LineGauge`, `List`, `Markdown`, `Modal`, `MultiSelectList`, `Palette`,
`Paragraph`, `Progressbar`, `Select`, `Sidebar`, `Spinner`, `StatusBar`,
`Stopwatch`, `Table`, `Tabs`, `TextArea`, `TextInput`, `Timer`, `Toast`,
`Tree`, `Viewport` and a Charming `Form::Select` or `Form::Multiselect` inside
`Embed`: byte reads (`File.binread`, HTTP bodies, `File.read` in a C locale)
are read as UTF-8, and stray bytes show as U+FFFD. Text in another encoding
(ISO-8859-1, Windows-1252, Shift_JIS, UTF-16) is transcoded to UTF-8 in the
same places except `Filepicker`, which reads file names as bytes; characters
with no Unicode mapping show as U+FFFD. Ruby has no table from a few encodings:
of Windows-1258, EUC-TW or MacJapanese text only the ASCII characters show, and
UTF-7 or ISO-2022-JP-2 text shows in its encoded form. A picked `Select`
option comes back as the app gave it, and a picked `Autocomplete` suggestion as
its `to_s` (a String as given), also as `Form` values: only the drawn text
changes, so a Latin-1 file name still opens. A `Form` `validate:` gets that
value too, so it may not be valid UTF-8: `scrub` it before a regex, which
raises `ArgumentError` on invalid bytes. Typed text, in `TextInput`, `TextArea`
or `Autocomplete`, comes back as UTF-8.

### Panes: mouse and Tab stops

A view's optional `panes(area)` returns `{slot_name => Rect}`. Compute the rects
without drawing (`Layout.split`, `Rect#inner`), from `area`, so that `draw` and
the controller agree. `ControllerHelpers` registers the panes as Charming render
artifacts:

- A click inside a pane goes to the component of the slot with that name, in
  pane-local coordinates, and moves the focus there. Only the left button
  chooses: with the right or the middle one a List, a Table or a Calendar
  takes the focus, and a Form goes to the clicked field, but no selection or
  value changes. A text field places its cursor, a Scrollbar scrolls and a
  Toast or a HelpOverlay closes with any button, and a Charming component in an
  `Embed` follows Charming, where any button chooses.
- Tab cycles over the panes whose component takes keys, in pane order: its
  `focusable?` says so or, without one (a plain View, a Charming component),
  it has `handle_key`. An empty slot stays a stop. On a screen where no pane
  takes keys (an open component's pane, like a Toast, does not count), every
  pane whose `focusable?` does not answer false stays a stop, so the keys do
  not go to a slot shown nowhere; a `Block` counts as what it frames there,
  and one that answers false around a child that takes keys stays off. With an
  explicit
  `focus_ring`, Tab keeps the ring's order and members (those that have a
  pane).
- When the focused pane leaves the screen and no new Tab stop comes with the
  same draw (the pane of an open component, like a Toast, is not new), the
  focus goes back to the pane that had it before, if that pane stayed on the
  screen (a pane that comes back with the same draw did not stay).
  Otherwise Charming's rule holds: the first pane. A handler that wants another
  pane calls `focus.focus(:slot)` with a pane that is a Tab stop already: a
  pane that comes with the same draw is not one yet, and the call does nothing.
- The focus goes back the same way when the focused component answers
  `Result.cancelled` and is still `open?` after the draw: a dismissed Toast
  that shows the next notice, or a component of yours that stays open. The pane
  to go back to needs a cell on the screen.
- A response without panes of its own, such as Charming's `render` of a String or
  its implicit `render("")` when an action renders nothing, hides the panes of the
  frame before it: clicks, pasted text, Tab and the keys of the components go
  nowhere, and only the `key` bindings answer, whatever their scope. Bind a key
  that draws the panes again; the focus is back where it was. A scope opened with
  `focus.push_scope` keeps its keys.
- A `nil` or `false` rect hides a pane. A pane that names no `slot`, no
  `focus_ring` entry and no method of the app's controller classes (Charming's
  own, like `screen` or `route`, do not count) is layout-only and is skipped.

A view without `panes` keeps Charming's focus ring: every slot with a focusable
component, in declaration order.

### Components

`Ratacharm::Component` is a View that answers Charming's dispatch:
`handle_key`, `handle_mouse` and `handle_paste` return a
`Charming::Components::Result`, or nil when the event is not handled. Wire the
results with Charming's DSL:

- `Result.selected(value)` → `on_select :slot, :action`
- `Result.submitted(value)` → `on_submit :slot, :action`
- `Result.cancelled` → `on_cancel :slot, :action`
- `Result.changed(value)` and `Result.handled` need no handler: Charming repaints
  with the default action, which reads the component's state. This also holds
  if Charming adds the `on_change` it keeps `changed` for.

Without a handler, `selected`, `submitted` and `cancelled` raise
`Charming::UnhandledComponentEvent` in development and test.

Declare components in `slot(:name) { ... }`: slots are memoized, so the
component's state (selection, scroll, text) survives events. Refresh their data
through their setters (`items=`, `rows=`, `content=`).

Before every draw, `ControllerHelpers#draw` sets `focused` on every component
assign (true for the component of the focused slot, under any assign name) and
hands over the app theme. `component_for(:name)`, which slot readers call too,
does the same for the slot's component on every read, so a component a layout
reads that way while drawing gets them as well. Each read sets both again, and
so does every action that responds, for each slot built so far: give a
component a theme of its own with `theme:` in its constructor, not with
`app_theme=`, and leave `focused` to the focus ring. A read keeps a focused
Block's child focused, down nested Blocks; it does not know the children of
other composites, nor a slot resolved by a method: read their children through
them, not as slots of their own. Components with `focusable?` false
(display-only components, overlays) are no Tab stops.

### Layouts

Charming's `layout` DSL works with `Ratacharm::Layout`. The layout draws the
chrome that every screen shares, and `super` draws the screen's view in
`content_area`, where the view's panes move too:

```ruby
class AppLayout < Ratacharm::Layout
  def panes(area) = {sidebar: split(area).first, **super}

  def content_area(area) = split(area).last.inner(1)

  def draw(frame, area)
    sidebar.draw(frame, split(area).first)
    super
  end

  private

  def split(area)
    RatatuiRuby::Layout::Layout.split(area, direction: :horizontal, constraints: [
      RatatuiRuby::Layout::Constraint.length(22), RatatuiRuby::Layout::Constraint.fill(1)
    ])
  end
end

class ApplicationController < Charming::Controller
  include Ratacharm::ControllerHelpers

  layout AppLayout
  slot(:sidebar) { Ratacharm::Components::Sidebar.new(routes: application.routes.all, current: route&.name) }
  on_select :sidebar, :go

  def go(route) = navigate(route.name)
end
```

The layout receives Charming's layout assigns: the view's own assigns, `content`
(the view), `screen` and `controller`. As in Charming, the layout paints with
the app theme: a `theme:` assign of the view stays the view's. A layout pane
named after a controller slot (`sidebar` above) also receives the slot's
component as an assign, with its focus flag and theme, even when the view has
an assign of the same name; `panes` and `content_area` can read it too. Slots
without a layout pane, and slots whose pane has a name no assign can take
(`display`, `hash`), are no assigns of the layout: read them with
`controller.component_for(:name)`, which hands them their focus flag and the
app theme too. Read a `slot(:theme)` that way as well, with or without a pane: in
the layout of a controller `theme` is always the app theme. Only a layout built by
hand, as in a spec, keeps the Charming theme given as `theme:`.
Charming's string layouts keep wrapping `render` only; with a `Ratacharm::Layout`,
Charming's `render` (and its implicit `render("")`) shows the String without the
layout. `ratacharm generate layout` writes this layout into an app; see also
`examples/shell`.

### Overlays

Modal, Palette and HelpOverlay take the keys through a pushed Charming focus
scope:

```ruby
def ask_reset
  focus.push_scope([:confirm], origin: :modal)
  show
end

def close_confirm
  focus.pop_scope
  show
end
```

The overlays also capture printable keys (`captures_text?`): a global binding on
one, like the generated app's `q`, does not fire while the overlay is open.
Global bindings on ctrl and alt chords and on named keys (escape, enter, tab,
arrows) still run first.

While a pushed scope is open, the mouse belongs to it as well. A click on the
pane of one of its slots goes to that slot, pane-local, and moves the focus
there, as in Charming. Every other click goes to the focused slot's component,
in screen coordinates; when that slot has a pane of its own (a dialog made of
Buttons), a click beside the panes does nothing. Draw the overlay last.

Select's dropdown needs no scope: while it is open it captures the printable
keys. Give its pane with `select.rect(field)`, where `field` is the field's
row (x, y and width), so clicks on the options reach it. The options open below
the field, or above it when the screen has fewer rows below the field than
options and more rows above than below; the draw and the clicks follow.
`rect` knows the screen only when the Select is one of the view's assigns, as
for its theme and focus: in an Array or a lambda body it keeps the
list below. Give that pane as it is to `panes` and to the draw, and leave the clipping to
Ratacharm: a Rect of your own, such as one from `Rect#intersection`, draws the
field on top. `Autocomplete#rect` does the same with the matches. A pane sized with
`height` keeps the list below the field. An Autocomplete has no open state:
its matches get the clicks over another pane only when its pane comes after
that pane in `panes`, and it is drawn after it too.

For a Select in a Form, or a Select, an Autocomplete or a Form in a Block, give
the pane with `form.rect(at)` or `block.rect(at)`, where `at` is the x, y and
width of the whole Form or Block, which has to be the view's assign. Above the
field the options cover the Form's own rows, and its fields stay where they are;
the pane grows past the Form's top only for the options that do not fit there,
and a Block's frame grows up with the list. Place what comes below from the
`bottom` of that pane: `form.height` counts the open options below the field.
That `bottom` stays where it is when the list opens above, except for a Form
that starts two or more rows above the screen (a negative y): closed, its pane
can end before the field, and open it reaches the field's row.

```ruby
def panes(area)
  profile = form.rect(area.with(y: 2))
  {form: profile, save: area.with(y: profile.bottom, height: 1)}
end
```

An open dropdown, in a Form or a Block too, takes the clicks on the panes it
covers, while Tab keeps the pane order: draw it after those panes. An open
Form or Block takes the clicks on its whole pane, so it paints all of it.
The controller reads `open?` (no arguments) on each pane's component: the
panes of open components (a Select, Form or Block with an open dropdown, a
Toast, which is always open, or a component of yours that defines `open?`)
get their mouse targets after the others, in pane order among themselves.
Charming's `Shell::Sidebar` follows the same targets: it gets a click only
when its pane is the last target under it, so an open dropdown, a Toast or a
dialog drawn over the routes takes the click.
Only components declared with `slot` count: a component resolved by a
controller method (Charming's deprecated convention) keeps its pane order.

### App shell

`Ratacharm::Shell` mirrors Charming's `Shell::Palette`: a `command` class DSL
(inherited by subclasses), a `:ratacharm_palette` slot, and the theme picker.
A slot's reader is a private controller method, so a slot named like a method of
`ControllerHelpers` or, in a controller that includes it, of Shell would hide that
method. Such a `slot` raises an `ArgumentError` that names the class, the slot and
the method, and so does including the module after the slot or in a subclass of the
controller that declares it, which the error names too. With `ControllerHelpers` the
names are `draw`, `component_for`, and Charming's hooks `dispatch_key`,
`dispatch_paste`, `layout_body`, `commit_render_artifacts`, `resolved_focus_ring`
and `mouse_response`; with Shell
also `palette_open?`, `open_palette`, `open_theme_palette`, `close_palette`,
`run_palette_command`, and the hooks `render_with_layout`, `render_default_action`
and `screen_exited`. Names that start with `ratacharm_` are reserved too,
`:ratacharm_palette` included. A screen can declare its own `slot(:palette)`. The
check does not see the slots of a controller that gets the modules through a module
of the app: include them in the controller itself. The open palette is the focus
scope `[:ratacharm_palette]` (`focus.current` is `:ratacharm_palette`), and
`component_for(:ratacharm_palette)` returns it.

```ruby
include Ratacharm::Shell
key "ctrl+p", :open_palette, scope: :global
key "ctrl+t", :open_theme_palette, scope: :global
command("Go home") { navigate :root }
command "Quit", :quit
```

A command's action is a block, run on the controller, or a method name (Symbol
or String), as in Charming. While the palette is open, Shell paints it over the
screen and its layout, whether the screen answers with `draw` or with Charming's
`render`, `render_view` or `render_template`: views never draw it. When the
default action renders nothing (a timer or another action draws the screen), the
last frame stays under the palette, and on the screen once it closes. Charming's
implicit `render("")` counts as one: after a resize of a screen only a timer
draws, or, in a controller without `auto_render`, a key whose action renders
nothing, the screen is blank until something draws it, with the palette or
without.
`open_palette`, `open_theme_palette` and `close_palette` answer for the action
that calls them (they render the screen's default action): do not render after
them. Add a `Components::Sidebar` slot for route navigation.

### Themes

Register Charming themes on the application and switch with `use_theme`:

```ruby
class Application < Charming::Application
  theme :nord, built_in: "nord"
  theme :mocha, built_in: "catppuccin-mocha"
end
```

Views and components then paint with the active theme's tokens (`:text`,
`:title`, `:muted`, `:border`, `:selected`, `:info`, `:warn`, …), and the frame
background takes the `:text` style. Without registered themes the terminal's
default colors stay, with a few fixed accents (the focus style is yellow and
bold).

### Charming components, timers, tasks, media

- `Components::Embed.new(charming_component)` hosts any Charming component or
  view in a Ratacharm view: its ANSI render becomes ratatui text, and its keys,
  clicks and Results pass through.
- `timer`, `animate`, `run_task` / `on_task` and `Charming::Spring` work
  unchanged (see `examples/animation`).
- `Charming::Audio::Player` works unchanged; `Components::Audio` shows its
  state (see `examples/audio`).
- `Components::Image` shows a `Charming::Image::Source` with the Kitty graphics
  protocol (Kitty, Ghostty), and fallback text elsewhere or with `NO_COLOR`. Call
  `image.register_transmit` inside the action (see `examples/image`): the image
  data goes out ahead of the frame, and right after the frame when called in a
  draw.

## Components

All in `Ratacharm::Components`. Each class documents its options, keys and
Results in its header comment.

| Component | What it is | Interaction |
|---|---|---|
| **Input** | | |
| `Button` | clickable label (live with a callable) | enter, space, click → `selected` |
| `TextInput` | single-line input: placeholder, masked, history | typing, paste; enter → `submitted(value)` |
| `TextArea` | multiline editor | enter inserts a newline; read `value` |
| `Select` | dropdown | enter, space, click open; pick → `selected(option)` |
| `Autocomplete` | TextInput with filtered suggestions | enter, click → `submitted`; escape → `cancelled` |
| `Form` | fields of TextInput, TextArea, Select, Autocomplete, Form::Confirm and Form::Multiselect, with validation; an input without a value (Calendar, MultiSelectList, Filepicker, Button) raises ArgumentError | tab moves; ctrl+s → `submitted({name => value})`; escape → `cancelled` |
| `MultiSelectList` | List with checkboxes; checks stay on their items under `filter:` | space toggles; enter → `submitted(items)` |
| `Calendar` | monthly date picker | arrows, pages → `changed(date)`; enter, click → `selected(date)` |
| `Filepicker` | directory browser | enter on a file → `selected(path)` |
| **Lists and navigation** | | |
| `List` | stateful ratatui List: `label:`, fuzzy `filter:`, styled rows | arrows, j/k, pages, home/end, wheel, click; enter → `selected(item)` |
| `Table` | stateful ratatui Table: header, Array/Hash/String rows, `sort_by!` | as List; a header click sorts; enter → `selected(row)` |
| `Tree` | collapsible tree: `id:` keys the expansion, `expanded:` opens a node | arrows, pages, home/end; right/left open and close; enter on a leaf → `selected(node)` |
| `Tabs` | tab bar (Charming's TabBar) that scrolls to the selected tab | left/right, h/l, home/end, click; enter → `selected(index)` |
| `Sidebar` | route list for app shells | enter, click → `selected(route)` |
| `Breadcrumbs` | navigation trail | click on an item → `selected(item)` |
| `Paginator` | page indicator (dots or `2/3`) | left/right, click → `changed(page)` |
| `Viewport` | scrollable text (ANSI colors, styled lines, anything with `render`): `wrap:`, `follow:`, horizontal scroll, scrollbar | arrows, h/j/k/l, pages, home/end, wheel |
| `Scrollbar` | interactive scrollbar | arrows, click, drag → `changed(position)` |
| **Overlays** | | |
| `Modal` | confirm dialog | y, enter → `submitted(true)`; n, escape → `cancelled` |
| `Palette` | command palette with fuzzy matching | typing filters; enter → `selected(command)` |
| `HelpOverlay` | key binding cheat sheet (`for_controller`) | any key or click → `cancelled` |
| `Toast` | notification in a corner | click, escape → `cancelled` |
| **Data and charts** | | |
| `BarChart` | bars with a highlight | arrows → `changed(index)`; enter, click → `selected` |
| `Chart` | line, bar or scatter datasets with a cursor | arrows → `changed([x, y])`; enter, click → `selected` |
| `Canvas` | free drawing with ratatui shapes | click → `selected([x, y])`; drag → `changed` |
| `Sparkline` | trend line, rolling window with `push` | display |
| `Gauge` | progress bar | display |
| `LineGauge` | one-row progress bar | display |
| `Progressbar` | Charming's Progressbar API on a LineGauge | display |
| **Text and status** | | |
| `Paragraph` | text with a theme token, ANSI aware | display |
| `Markdown` | CommonMark/GFM through Charming's renderer | arrows, j/k, pages, home/end, wheel scroll |
| `Badge` | inline pill | display |
| `StatusBar` | bottom bar: left, center, right segments | display |
| `EmptyState` | placeholder: message, loading, error | display |
| **Activity and time** | | |
| `Spinner` | Charming's spinner presets | display |
| `ActivityIndicator` | Charming's gradient activity row | display |
| `Timer` | countdown | display |
| `Stopwatch` | elapsed time | display |
| **Media** | | |
| `Image` | Kitty graphics protocol image | display |
| `Audio` | playback indicator for an audio player | display |
| **Composition** | | |
| `Block` | borders, title and padding around one child | the child's |
| `Embed` | any Charming component or view | the component's |
| **Ratatui extras** | | |
| `RatatuiLogo` | the Ratatui wordmark | display |
| `RatatuiMascot` | the Ratatui mascot | display |

## CLI

```sh
ratacharm new NAME [--database sqlite3] [--force]
ratacharm generate screen NAME            # controller, view, state, specs, route, palette command
ratacharm generate component NAME         # a Ratacharm::Component in app/components
ratacharm generate view NAME [ACTION]     # a Ratacharm::View
ratacharm generate controller NAME [ACTIONS]
ratacharm generate layout [--style sidebar]        # app chrome: sidebar layout, themes
ratacharm generate model|migration NAME [fields]   # Charming's generators (model with name checks)
ratacharm console
ratacharm db:install sqlite3 | db:setup | db:migrate | db:rollback | db:seed | db:status
```

`ratacharm` is Charming's CLI with Ratacharm generators for the view layer.
`generate` and `db:install` run from the app's root: in a directory without
`config/routes.rb` or `app/controllers/application_controller.rb` they write
nothing and exit with 1.

`generate layout` writes `app/views/layouts/application_layout.rb` (the route
sidebar beside the screen), adds the layout, the `:sidebar` slot and a ctrl+t
theme picker to `ApplicationController`, and registers Charming's built-in
themes. It adds no `focus_ring`, so Tab reaches the screens' own panes.

`ratacharm new` refuses, even with `--force`, an app name that is a gem the
app declares (`ratacharm`, `charming`, `ratatui_ruby`, `rake`, `rspec`, `irb`,
`activerecord`, `sqlite3`, and Charming's `activemodel` and `activesupport`),
a top-level constant (`file`, `monitor`, `time`, `active_record`) or a library
the app's `lib/NAME.rb` would hide from `require` (`timeout`, `json`, `yaml`,
and `csv` or `ostruct`, which Ruby moved out of the stdlib): such an app does
not bundle or does not start.

`generate screen`, `generate view`, `generate controller` and `generate model`
refuse a name whose view module or model class would hide a constant the
generated code uses (`ratacharm`, `ratatui_ruby`, `charming`, `file`,
`active_record`) or clash with the app's `VERSION` (`version`).

Two files of the app cannot share a constant either:

- `generate screen`, `generate view` and `generate controller` refuse a name
  whose constant a file of the app already defines (`app/models/task.rb`,
  `lib/demo/application.rb`, also `task.rb` for `task_`), unless every such file
  only declares the namespace, as `module Demo; module Task` or
  `module Demo::Task`.
- `generate screen` also refuses a name whose state or controller class another
  file or directory of the app takes (`app/models/task_state.rb` or
  `app/views/task_state/` for `task`), and `generate controller` one whose
  controller class is taken.
- `generate model` refuses the name of a screen's views (`app/views/task/`), of a
  controller that draws them (`app/controllers/task_controller.rb`) and of
  another file of the app. With `--force` it rewrites its own model, but not a
  file that declares a module.

`generate screen` also refuses names its view cannot read as an assign:
`Ratacharm::View` methods (`draw`, `theme`, `theme_style`), Ruby's own methods of
every object (`display`, `hash`), the `frame` and `area` parameters of `draw`,
and Ruby keywords (`case`, `self`). The generated controller spec checks the
screen's own view, without the layout's sidebar.

`generate controller` refuses an action named like a method the controller
inherits: Charming's and Ratacharm's (`initialize`, `dispatch`, `draw`), Ruby's
own (`send`, `open`, `select`), the ones Charming's libraries add to every object
(`presence`, `try`, `to_json`) and those the app's `ApplicationController`
defines, slots included (`go_to` and `sidebar` after `generate layout`). `show`
is always accepted. The generator reads `ApplicationController` without running
it, so it does not see a method whose name is not written there (a module the app
includes, `define_method(name)`), nor what the app's other gems, or a part of
ActiveSupport the app requires itself, add to every object.

`generate screen` and `generate model` check every file before they write the
first one: when they exit with 1 for a file that exists or that they cannot
update, the app stays as it was.

## Testing

`Ratacharm::TestHelper` adds headless drawing to `Charming::TestHelper`
(`build_controller`, `key_event`, `press`, `navigate_to`). Generated apps
include it in `spec/spec_helper.rb`.

For the key names `keystroke` knows, `key_event` and `press` produce the key
events `Ratacharm::Backend` reads on a terminal, not Charming's (a name no
terminal sends, such as `"pageup"` for `"page_up"`, still builds a key of that
name): `"space"` carries `" "`, enter and tab carry `"\n"` and
`"\t"`, and ctrl chords carry no character. So a focused input takes the space
of `press(controller, "space")` as text, as in the app, and a `key "space"`
binding does not fire. A spec written against Charming's `key_event` may need
updating. `press` and `press_sequence` pass a ready `KeyEvent` through unchanged.

```ruby
RSpec.describe Demo::HomeController do
  it "greets on enter" do
    expect(press(build_controller(described_class), "enter")).to render_text("Hello!")
  end

  it "counts clicks, end to end" do
    frames = run_app(Demo::Application.new, keystroke("tab"), keystroke("enter"), click(3, 2))

    expect(frames.last).to include("[ Count: 2 ]")
  end
end
```

- `render_text` and `render_match` draw Ratacharm bodies (80x24, or `width:` and
  `height:`).
- `screen_text(body)` and `draw_text { |frame, area| ... }` return the buffer as
  text.
- `run_app(app, *events)` runs the real `Charming::Runtime` with Ratacharm's
  backend on RatatuiRuby's test terminal and returns every repainted frame. It
  quits with ctrl+c at the end (`quit: false` when the app quits by itself).
  A run that ends on Charming's error screen raises the app's error, with the
  last frame in its message: there any unbound ctrl+c ends the run, while on a
  terminal it dismisses the error (a `q` still quits and returns the frames).
  An app that binds ctrl+c ends the run with `Timeout::Error` after `timeout:`
  (5 seconds by default).
  Out-of-band escapes (`copy`, `notify`, `set_title`, `bell`, image transmits)
  never reach the terminal: `frames.escapes` holds them in order (`.payload` is
  the raw sequence).
- Events for `run_app`: `keystroke("ctrl+p")` (Charming's key names, also
  `ctrl+backslash` and `ctrl+square_close`), `type("text")` (a `"\n"` or `"\r"`
  is an Enter and a `"\t"` a Tab, as a terminal sends them), `click(x, y)`,
  `release(x, y)`, `drag(x, y)`, `scroll(x, y, :up)`, `paste("text")`,
  `resize(width, height)`.

RatatuiRuby's event injection accepts ASCII characters only; real terminal
input has no such limit.

## Charming compatibility

`Ratacharm::Backend` mirrors the key normalization of Charming's TTY: ctrl
chords carry no character, a character never carries shift (`"G"`), space is
`:space`, and ctrl+\ and ctrl+] keep their names. Drags and releases are never
clicks; hover moves arrive only with `mouse_motion :all`. Resize, bracketed
paste, focus events, `coalesce_input true` and suspension (SIGTSTP/SIGCONT)
work. When the terminal closes (window, SSH, tmux pane) the app stops and saves
its session, as on Charming's TTY.

`Ratacharm::Patches` compensates for Charming bugs. Each patch is a no-op where
Charming already has the fix (two more fix no bug: one notes which slot answered
`Result.cancelled`, for the focus of a dismissed Toast, the other lets a
`Result.changed` go without a handler under a future `on_change`):

- pane-local mouse events keep their drag and release flags (a drag over a pane
  was a click);
- on Windows, `Charming::Audio::System` finds `ffplay.exe` and stops players with
  KILL;
- `Charming::Audio::Player#stop` sends no signal to a sound that `playing?` found
  finished (its pid could already be another process);
- `content_focused?` exists on every controller (a `:content` entry in the focus
  ring raised `NoMethodError` on every key);
- an error raised while a Ratacharm view draws, or a view or component without
  `draw`, shows Charming's error screen instead of killing the app;
- a resize while the error screen shows draws it again at the new size, and once a
  key dismisses the error the panes and the mouse use that size (Charming dropped
  the resize and clicks hit the wrong component); so does a resume after a
  suspend, which left the screen empty until a key;
- an error whose class name, message or backtrace is not UTF-8 (a message read as
  bytes, an Errno in a C locale) shows the error screen, stray bytes as U+FFFD,
  instead of killing the app; the log still gets the original message, also when its encoding
  and the backtrace's don't mix (Charming's log line raised, and the app quit);
- a SIGTSTP that arrives while a frame draws suspends the app as soon as the
  frame is drawn (RatatuiRuby lends its terminal out during a draw, so the shell
  stayed in raw mode on the alternate screen and `fg` showed a blank screen);
- out-of-band escapes registered while a view draws (a Charming `Image` inside
  an `Embed`) reach the terminal right after the frame (Charming collects them
  only while an action runs, so the image data never arrived and the image
  never showed);
- with `NO_COLOR` set, a Charming `Image` shows its `fallback:` text (crossterm
  then writes no color, and the image id travels in one: Kitty showed empty
  cells);
- `key "+"` and `key "ctrl++"` bind the plus key (Charming's key name parser
  raised `NoMethodError` while the controller class loaded), and
  `key_event("+")` works in tests;
- a task's last progress is on screen before its `on_task` action runs (Charming
  held that frame when the result was already due, and an action that quit
  dropped it);
- a `Timer` ticked by fractions of a second expires on the tick that reaches its
  duration (Charming kept the float error: one second in ticks of 0.1 took
  eleven);
- a `Stopwatch` ticked by fractions of a second shows each second on the tick that
  reaches it (same float error: ten ticks of 0.1 still showed `00:00`);
- an `ActivityIndicator` whose `chars:` are wide (CJK, emoji) keeps its width, so
  the label stays in the pane; a space fills a column no glyph fits in.

## Known limits

- The horizontal wheel is ignored: Charming reads its mouse codes as vertical
  scrolling.
- In raw mode ctrl+z reaches the app as a key; the app suspends on a SIGTSTP
  sent from outside.
- On Charming's error screen only keys work: `q` quits, any other key closes the
  screen.
- An app whose logger adds non-ASCII text of its own (`progname: "café"`, a
  formatter) can still exit before the error screen, when the logged error is in
  another encoding: the logger joins the two, and raises.
- An Autocomplete inside a `Form` always lists its matches below the field: on
  the screen's last rows they stay out of sight.
- `rect` counts every screen row below the field as free, a status bar or other
  chrome drawn there included: a list that fits in those rows opens below the
  field, under the chrome.
- `Components::Image` needs a terminal with Kitty Unicode placeholders (Kitty,
  Ghostty). WezTerm and others show the fallback text.
- With `NO_COLOR` set, `Ratacharm.run` draws without colors, even after
  `RatatuiRuby::Terminal.force_color_output(true)`. An app that wants them (a
  `--color=always` flag) removes `NO_COLOR` from `ENV` before `Ratacharm.run`.
  After `force_color_output(false)` without `NO_COLOR`, colored cells still lose
  bold, reverse and the other modifiers: crossterm 0.29 resets them.
- Ratacharm does not send Charming's OSC 11 background query (crossterm owns
  the terminal input), so `Charming::UI::AdaptiveColor` follows `COLORFGBG` and
  otherwise assumes a dark background. Set
  `Charming::UI::Background.assume = :light` for light terminals.
- `Components::Modal` scrolls a message at most 65,535 rows down (ratatui's
  scroll is a u16): the rows past 65,535 plus the box's height stay out of reach.
- In a narrow pane ratatui cuts the axis labels of a `Chart`, which can then read
  as other numbers: the y labels get at most a third of the width, so at 24
  columns `1.752e+18` shows as `1.752e+1`. Pass shorter `x_labels:` and
  `y_labels:`, or a wider pane.
- On Windows, bundler cannot run `exe/` files directly: use
  `bundle exec ruby exe/NAME`.
- On Windows, crossterm reports AltGr as ctrl+alt, so ctrl+alt with a visible
  character or a space that is not ASCII (the no-break space) types it (`@`, `{`,
  `€`, `ą`, also `,` for ctrl+alt+comma). ctrl+alt with an ASCII letter, an ASCII
  digit or the plain space stays a chord, so layouts that type digits with AltGr
  (Lithuanian) cannot type them in text fields.
- If the terminal closes in the instant crossterm reads input, the app can
  still hang at 100% CPU until SIGKILL: crossterm 0.29 loops forever on a closed
  terminal. The app enters that read only as it starts, when input or a resize
  comes, or every millisecond while crossterm leaves input unread (it reads 1 KB
  at a time). See [crossterm #793](https://github.com/crossterm-rs/crossterm/issues/793).
- Alt+[ and Alt+Shift+O send the start of an escape sequence: the next key is
  lost, or read as another one (`A` as the up arrow). After a mouse report cut
  short (`\e[<0;`) every key is lost, up to an `m` or an `M`. The app goes on
  meanwhile: timers run, and SIGTERM closes it. With stdin redirected
  (`app < file`) it stops until the next key instead, and no signal but SIGKILL
  closes it: crossterm then opens the terminal itself. See crossterm
  [#993](https://github.com/crossterm-rs/crossterm/issues/993) and
  [#1223](https://github.com/crossterm-rs/crossterm/issues/1223).
- While the app runs, ratacharm handles SIGWINCH in place of crossterm. It calls
  the block, or the object with `call`, the program gave to `trap` before
  `Ratacharm.run`, but not a String of Ruby code; at the end it puts any of them
  back. A handler the app sets while it runs takes ratacharm's place: the app then
  misses a resize that returns to the old size before it looks, so what another
  program wrote on the screen stays until the next resize or SIGCONT it sees. At
  the end that handler gives way to the one from before the start.
- A SIGWINCH handler that native code set, such as the one of ncurses, gets no
  signal from the start of `Ratacharm.run` to the end of the process: Ruby can
  neither call it nor put it back. crossterm's own is one, set once per process: a
  program that calls `RatatuiRuby.poll_event` itself after `Ratacharm.run` gets no
  `Resize` events.

## Examples

```sh
bundle exec ruby examples/NAME/app.rb
```

| Example | Shows |
|---|---|
| `gallery` | all 44 components on six pages, in a shared layout, with the theme picker (ctrl+t) |
| `hello` | the smallest app: routing, a key binding, a ratatui widget |
| `list` | List in a slot, `on_select`, mouse hit-testing through panes |
| `widgets` | Button, TextInput, Tabs, Table, Viewport and a confirm Modal (d) |
| `form` | Form with validation, a Select field and a TextArea |
| `select` | dropdown Select |
| `textarea` | multiline editor with paste |
| `tree` | collapsible Tree |
| `shell` | `Ratacharm::Layout` with a route Sidebar, and the command palette |
| `sidebar_animation` | a sidebar that opens and closes with spring physics |
| `animation` | Charming's `animate` DSL and `Charming::Spring` |
| `audio` | `Charming::Audio::Player` with the Audio indicator |
| `image` | an inline image with the Kitty graphics protocol |

## Development

```sh
bundle install
bundle exec rspec
bundle exec rubocop
COVERAGE=1 bundle exec rspec
```

The Gemfile uses the charming checkout at `../../Vendor/charming` or
`../../Fork/20261023_charming` when one exists, and the charming gem otherwise. `spec/integration/examples_spec.rb`
boots every example headless, and `spec/generators_spec.rb` generates an app,
bundles it and runs its own specs.

## License

MIT, see [LICENSE.txt](LICENSE.txt).
