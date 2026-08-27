# Ratacharm

[Charming](https://github.com/lbpdevcodes/charming)'s Rails-like MVC — routes,
controllers, session state, timers, background tasks, generators — with
[RatatuiRuby](https://github.com/setdef/RatatuiRuby) as the rendering layer.

The best of both loops: Charming's **event-driven** runtime (repaint only when a
controller responds `render`, zero work at idle) drawing **immediate-mode**
ratatui widgets (the UI is always a function of state; crossterm handles every
platform, Windows included).

## Status — phase 1 spike

- [x] `Ratacharm::Backend` — RatatuiRuby events → `Charming::Events`
- [x] `Ratacharm::Renderer` — response bodies → `RatatuiRuby.draw`
- [x] `Ratacharm::View` — assigns + `draw(frame, area)`
- [x] `ControllerHelpers#draw` — responses carry views intact (Charming's
      `render` coerces bodies to String, so controllers use `draw view` instead)
- [ ] Run `examples/hello/app.rb` on a real terminal (spike goal)
- [x] Phase 2: `Ratacharm::Component` + `Components::List` (stateful ListState),
      pane registration in `draw` → Charming mouse hit-testing (`examples/list`)
- [x] Phase 3: `ratacharm new NAME` / `ratacharm generate screen NAME`
      (Charming's generators, ratatui templates via `template_file` override)

## Usage sketch

```ruby
class HomeController < Charming::Controller
  key "q", :quit

  def show
    render_view Ratacharm::View # your subclass drawing ratatui widgets
  end
end

Ratacharm.run(MyApp::Application.new)
```
