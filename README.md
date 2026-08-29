# Ratacharm

[Charming](https://github.com/lbpdevcodes/charming)'s Rails-like MVC — routes,
controllers, session state, timers, background tasks, generators — with
[RatatuiRuby](https://github.com/setdef/RatatuiRuby) as the rendering layer.

The best of both loops: Charming's **event-driven** runtime (repaint only when a
controller responds, zero work at idle) drawing **immediate-mode** ratatui
widgets (the UI is always a function of state; crossterm handles every platform,
Windows included, natively).

```
Charming::Application ─ routes ─▶ Charming::Controller (slots, key/on_select, state)
                                        │  draw MyView.new(...)   ← ControllerHelpers
                                        ▼
Charming::Runtime (event loop, timers, tasks)
   backend:  Ratacharm::Backend   ← RatatuiRuby.poll_event → Charming::Events
   renderer: Ratacharm::Renderer  ← body.call(frame) → RatatuiRuby.draw
                                        ▼
                          Ratacharm::View#draw(frame, area)  (ratatui widgets)
```

## Design decision: overlay, not fork

Charming's `Runtime.new(app, backend:, renderer:)` accepts injected backends and
renderers (that's how its own tests run on `MemoryBackend`). Ratacharm is a gem
**on top of** charming — zero copied code, upstream updates flow in. The five
integration points:

| Piece | What it does |
|---|---|
| `Ratacharm::Backend` | translates `RatatuiRuby.poll_event` events into `Charming::Events::*`; maps alt-screen enter/leave onto `init_terminal`/`restore_terminal` |
| `Ratacharm::Renderer` | `render(body)` → `RatatuiRuby.draw { body.call(frame) }`; strings (welcome/error screens) fall back to a `Paragraph` |
| `Ratacharm::View` | assigns-as-methods + `draw(frame, area)`; optional `panes(area)` for mouse |
| `Ratacharm::Component` | a View answering Charming's dispatch (`handle_key`/`handle_mouse` → `Charming::Components::Result`) |
| `Ratacharm::ControllerHelpers` | `draw(view)` — builds the render Response directly **and** registers `panes` as Charming mouse targets |
| `Ratacharm::Generators` + CLI | `ratacharm new` / `generate screen`: charming's generators, ratatui templates win via a `template_file` override with fallback |

## Status

- [x] Phase 1 — runtime spike (`examples/hello`): routing, key bindings, quit
- [x] Phase 2 — components (`examples/list`): `Components::List` on a native
      `ListState`, focus ring, `on_select`, pane-based mouse hit-testing
- [x] Phase 3 — generators: `ratacharm new NAME`, `ratacharm generate screen NAME`
- [x] Real app generated and verified: `D:\Sviluppo\Test\test_ratacharm`
      (two clickable buttons: hello + counter; reusable `Button` component worth
      promoting into `Ratacharm::Components`)
- [x] Phase 4 — Smith_TUI migrated to **`D:\Sviluppo\Progetti\smith`**
      (new project, in-process, no gRPC): MainController + Tree/List/Viewport,
      Switchyard pipelines in app/actions + app/services (Ikigai style),
      run_task/on_task for Linear calls. The original hand-written app stays
      in `D:\Sviluppo\Progetti\Smith_TUI` as reference.
- [x] Components: `Button`, `Table` (TableState, header-aware clicks),
      `Viewport` (Paragraph scroll + wheel) — demo in `examples/widgets`
- [x] `Tabs` (horizontal click hit-testing) and `TextInput` (captures_text?,
      real terminal cursor via `frame.set_cursor_position` + `focused` flag
      synced by the controller in `show`)
- [x] `Modal` (Clear + Block popup, swallows keys; pair with
      `focus.push_scope([:slot], origin: :modal)` / `pop_scope`) and a visual
      scrollbar built into `Viewport`
- [x] Shell chrome: `Components::Sidebar` (route list, click/enter →
      `navigate`) + `Components::Palette` overlay driven by the
      `Ratacharm::Shell` concern (`command` DSL, inherited by screens;
      `open_palette` bound by the app, e.g. `key "ctrl+p"`) — demo in
      `examples/shell`
- [x] `Form` (multi-field: composes TextInput/Select/TextArea in one slot;
      tab moves, ctrl+s submits with required/validate checks → `on_submit`
      gets `{name => value}`, escape → `on_cancel`; size the pane with
      `form.height`) — demo in `examples/form`
- [x] `Select` (dropdown: closed = one "value ▾" row, open = option list
      below; the view sizes the pane on `open?` so option clicks hit-test) —
      demo in `examples/select`
- [x] `TextArea` (multiline TextInput: enter = newline, no submit key — the
      controller reads `value`; scrolls to keep the cursor visible) — demo in
      `examples/textarea`
- [x] `Tree` (collapsible tree flattened onto a List/ListState; expansion
      keyed by label-path, enter/click toggle branches, leaves fire
      `on_select`) — demo in `examples/tree`
- [x] Focus indicator: `Component#focused` synced automatically by
      `ControllerHelpers#draw` from the focus ring (assign name == slot name);
      components render `Component::FOCUS_STYLE` (yellow bold) on their
      style/highlight_style/thumb_style when focused
- [x] Audio: `Charming::Audio::Player` works unchanged (spawns a system
      binary — ffplay on Windows —, never touches the TTY) — demo in
      `examples/audio`
- [x] Inline images: `Components::Image` wraps `Charming::Image::Source`
      (Kitty Unicode placeholders rebuilt as ratatui text + exact truecolour
      fg; `Backend#write_escape` flushes the out-of-band transmit). The
      controller must call `image.register_transmit` inside the dispatch.
      Kitty/Ghostty only — WezTerm lacks Unicode placeholders → fallback text.
      Demo in `examples/image` (FORCE_KITTY=1 to override detection).
- [x] Animation: Charming's `animate` DSL + `Charming::Spring` work unchanged
      (timers are scheduled by the EventLoop, backend-agnostic) — demo in
      `examples/animation`; spring-animated sidebar open/close in
      `examples/sidebar_animation`. Caveat: `Application#coalesce_input?` would need
      `Backend#input_pending?`, not implementable (ratatui has no 0s peek) —
      leave coalescing off.
- [ ] Theme story (ratatui `Style` objects instead of Charming's `UI::Style`)
- [ ] Publish to rubygems (blocked on charming release, see below)

## Hard-won knowledge (read before touching the integration)

1. **`Controller#render` coerces every body to String** (`render_body` calls
   `.to_s`). That is why `ControllerHelpers#draw` builds
   `Charming::Response.render(view)` directly — never route Ratacharm views
   through `render`.
2. **`Runtime#initialize` reads `backend.size` before `setup_terminal`**, and
   RatatuiRuby raises on size queries with no terminal — so `Ratacharm.run`
   calls `RatatuiRuby.init_terminal` *before* constructing the Runtime.
3. **Mouse releases must never look like clicks.** ratatui reports
   `kind: "up"` with the original button; Charming's convention is button code 3
   for releases. The Backend maps `"up"` → `{button: 3, release: true}`.
   The matching upstream bug (pane-local events dropped `release`/`motion`,
   double-firing buttons) is fixed in charming PR #26.
4. **Mouse reaches a component only through `panes(area)`**: the view returns
   `{slot_name => RatatuiRuby::Layout::Rect}`, computed *purely* (Layout math,
   no drawing) so the same rects feed `draw` and Charming's hit-testing.
   Pane name must equal the slot name. Coordinates arrive pane-local.
   Panes nothing declares — no `slot`, no `focus_ring` entry, no same-named
   method — are layout-only and skipped (registering them as focus slots
   raises `Charming::UnknownSlot`). A `focus_ring` name with no component is
   enough for a pane that only the shell handles, e.g. `:sidebar`.
5. **`ListState#select_next` is optimistic** (runs past the end until the next
   draw reclamps) — `Components::List` clamps indices itself.
6. **Slot memoization is your friend**: declare components in `slot(:name) {}`
   so native state (ListState) survives events; refresh data via accessors.
   Use an explicit `focus_ring` (the default ring filters by component type).
7. **Windows + bundler**: `bundle exec exe/app` fails ("not executable") —
   run `bundle exec ruby exe/app`.

## Usage

```sh
# generate an app (until ratacharm is on rubygems, run the CLI from this repo)
cd /d/Sviluppo/Progetti/ratacharm
bundle exec exe/ratacharm            # usage
bundle exec ruby -e 'require_relative "lib/ratacharm/cli"; Ratacharm::CLI.new(pwd: "TARGET_DIR").call(["new", "myapp"])'

cd TARGET_DIR/myapp
# point the generated Gemfile at the local checkouts (see "Local paths" below),
# uncomment/add:
#   gem "ratacharm", path: "D:/Sviluppo/Progetti/ratacharm"
#   gem "charming",  path: "D:/Sviluppo/Vendor/charming"
bundle install
bundle exec ruby -e '...CLI...call(["generate", "screen", "home"])'
# set `root "home#show"` in config/routes.rb
bundle exec ruby exe/myapp
```

Canonical screen (from the verified test app):

```ruby
class HomeController < ApplicationController      # includes Ratacharm::ControllerHelpers
  focus_ring :hello_button, :counter_button
  on_select :hello_button, :greet
  on_select :counter_button, :increment
  slot(:hello_button)   { Button.new(label: "[ Hello World ]") }
  slot(:counter_button) { Button.new(label: -> { "[ Counter: #{@count} ]" }) }

  def show
    @count ||= 0
    draw Home::ShowView.new(hello_button: hello_button,
      counter_button: counter_button, greeting: @greeting)
  end

  def greet(_ = nil) = (@greeting = "Hello!") && show
  def increment(_ = nil) = (@count += 1) && show
end

class Home::ShowView < Ratacharm::View
  def panes(area)   # pure rect math → drawing AND mouse hit-testing
    {hello_button: RatatuiRuby::Layout::Rect.new(x: 2, y: 2, width: 20, height: 1),
     counter_button: RatatuiRuby::Layout::Rect.new(x: 2, y: area.height / 2 + 1, width: 20, height: 1)}
  end

  def draw(frame, area)
    hello_button.draw(frame, panes(area)[:hello_button])
    counter_button.draw(frame, panes(area)[:counter_button])
  end
end
```

## Local paths & related repos (dev environment)

| What | Where |
|---|---|
| This repo | `D:\Sviluppo\Progetti\ratacharm` |
| charming checkout (dependency, **with the Windows fixes**) | `D:\Sviluppo\Vendor\charming`, branch `fix/windows-support` |
| Upstream PR carrying those fixes | https://github.com/lbpdevcodes/charming/pull/26 (fork `ichelema/charming`) |
| Verified demo app | `D:\Sviluppo\Test\test_ratacharm` (Button component lives here) |
| Phase-4 migration target | `D:\Sviluppo\Progetti\Smith_TUI` (hand-written ratatui + gRPC/Linear backend) |
| ratatui_ruby API skill | `D:\AI\skills\ratatuiRuby` (SKILL.md + references) |
| charming API skill | `D:\AI\skills\charming` |

**Gemfile constraint**: this repo (and generated apps) pin
`gem "charming", path: "D:/Sviluppo/Vendor/charming"` because the Windows/ConPTY
fixes exist only on that branch until PR #26 is merged and released. When
charming ships a release containing it, drop the path entries and pin versions.

## Tests

```sh
bundle exec rspec        # backend translation, List component, generators (11 examples)
```

Generator specs build a real app in a tmpdir; the generated app's own specs are
exercised in `D:\Sviluppo\Test\test_ratacharm` (5 examples).
