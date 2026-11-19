---
name: ratatuiRuby
description: Look up the RatatuiRuby API (the ratatui_ruby gem) in the installed gem — RDoc, Ruby source, RBS signatures and the Rust code behind native methods — plus verified design guidance (immediate mode, gotchas, lifecycle, architecture) and runnable examples. Use this skill whenever a task touches a RatatuiRuby class or method — widgets (Paragraph, Block, List, Table, Tabs, Gauge, Chart, Scrollbar...), Layout/Rect/Constraint, Text/Line/Span, Style, Frame, events from poll_event, terminal lifecycle (init_terminal, restore_terminal, inline viewports), or the test terminal (init_test_terminal, inject_test_event, get_cell_at, get_buffer_content) — while writing or debugging Ratacharm::Backend, Ratacharm::Renderer, a Ratacharm::View, or specs that render to the test terminal, and for symptoms such as a shell left broken after a crash, `puts` corrupting the screen, a list selection that does not update or a click hitting the wrong row — even if the user does not ask for documentation. Not for Charming's routes, controllers and runtime, and not for generic Ruby or gem tooling (that is context7-mcp).
---

# RatatuiRuby docs

Ratacharm renders through `ratatui_ruby` (version pinned in `Gemfile.lock`). Read
the installed gem instead of answering from memory or from generic docs: the API
moves between minor versions, many methods are native (Rust via magnus), and their
real behavior — nil returns, errors, test-mode shortcuts — is only in the Rust code.

## Look up a class or method

Run the bundled script from the repository root (works under `bundle exec` too).
The paths below are for the project install; if the skill is installed as a user
skill, the script is `~/.claude/skills/ratatuiRuby/scripts/rrdoc.sh`. Either way,
run it from the project, because it reads the gem version that the project bundles:

```sh
.claude/skills/ratatuiRuby/scripts/rrdoc.sh RatatuiRuby.poll_event
.claude/skills/ratatuiRuby/scripts/rrdoc.sh Frame#render_widget
.claude/skills/ratatuiRuby/scripts/rrdoc.sh Paragraph
```

Accepted names: `RatatuiRuby.method`, `Class#method`, `Class.method`, a full
constant (`RatatuiRuby::Layout::Rect`), a bare class name (`Paragraph`) or a bare
method name (`line_count`). An ambiguous bare class name (`Cell`, `Line`) prints
the candidates; ask again with the full name. Output sections:

1. **RDOC**: the gem's documentation, rendered by `ri` (data built once from the
   installed gem into `~/.cache/ratatui-ruby-ri/`). Methods of modules that
   `RatatuiRuby` extends (`TerminalLifecycle`: `init_terminal`, `restore_terminal`...)
   are found by their bare name.
2. **RUBY SOURCE**: the definition in the gem's `lib/`, or a note that the method
   has no Ruby code because `lib.rs` binds it straight to Rust.
3. **RBS**: the signatures in the gem's `sig/`.
4. **NATIVE**: when the Ruby code calls a `_function`, or `lib.rs` binds the name
   itself, the binding target and the Rust function from `ext/ratatui_ruby/src/`.

Other modes:

```sh
.claude/skills/ratatuiRuby/scripts/rrdoc.sh --guide                  # list the guides
.claude/skills/ratatuiRuby/scripts/rrdoc.sh --guide application_testing
.claude/skills/ratatuiRuby/scripts/rrdoc.sh --search 'viewport'      # guides + RDoc comments
.claude/skills/ratatuiRuby/scripts/rrdoc.sh --examples widget_       # upstream examples
```

Guides and examples are not shipped in the gem: they come from the upstream clone
in `/mnt/data/Sviluppo/Progetti/Vendor/20261023_RatatuiRuby` (override with
`RATATUI_RUBY_SRC`). The header line warns when the clone is not at the gem's tag.

## Which source wins

RDoc, RBS and Rust sometimes disagree. Decide by what the question is about:

- **What a call returns or raises → the code that runs.** For native methods that
  is the Rust function in NATIVE, not the RBS. Example: `get_cursor_position` has
  RBS `() -> [Integer, Integer]`, but the Rust returns `Option`: on a real
  (Crossterm) terminal it is always `nil`, only the test terminal reports `[x, y]`,
  and it raises `RatatuiRuby::Error::Terminal` when no terminal is initialized.
  Follow such chains into `ext/ratatui_ruby/src/terminal/query.rs` when the
  NATIVE function delegates to a backend. Two more cases where the docs are wrong
  for 1.5.2: `ListState.new`, `TableState.new`, `ScrollbarState.new` (and
  `tui.list_state`) need one argument, although RDoc and RBS say it is optional;
  a `Cursor` widget inside a tree passed to `RatatuiRuby.draw(tree)` (or inside
  `Overlay`/`Center`) does nothing: only `frame.render_widget(cursor, area)` moves
  the cursor.
- **Test terminal behavior → Rust.** After `init_test_terminal`, `poll_event`
  never waits: it returns the injected events (`inject_test_event`), then
  `Event::None`, whatever the `timeout`. Specs that loop on events rely on this.
- **Intent, parameters and examples → RDoc and guides.** They explain what a
  widget is for and how its options combine.
- **Ruby wrappers matter too.** Many public methods add checks or conversions
  before the native call (`poll_event` validates `timeout` and turns the raw hash
  into frozen `Event::*` objects). Read RUBY SOURCE before assuming the Rust
  function is called as is.

When sources conflict, say so in the answer and name both. Two traps:

- `lib/ratatui_ruby/labs/frame_a11y_capture.rb` is always prepended to `Frame`, so
  RUBY SOURCE shows it for `render_widget` and `render_stateful_widget`. It only
  records the widgets when the `a11y` lab is on (`RR_LABS=a11y`), then calls
  `super`: the real work is the native method in NATIVE.
- Methods that call `warn_experimental_feature` (e.g. `Paragraph#line_count`) print
  a warning on first use. Mention it when proposing them.

## Design guidance and examples

The script answers "what does this call do". For "how should I structure this",
read the bundled references (in Italian, checked against 1.5.2 with test-terminal
runs; claims marked "(non verificato su 1.5.2)" could not be run). They describe
design, not the full API: check any call you take from them with `rrdoc.sh`.

| Need | File |
|---|---|
| How ratatui_ruby thinks: immediate mode, `Data` widgets, Frame vs Tree API, golden rules, common errors | `references/mental-model.md` |
| High-impact traps: terminal not restored, `puts` during the session, unknown kwargs, state objects, `case/in` without `else`, Ctrl+C | `references/gotchas.md` |
| Lifecycle and main loop: `run` vs manual init, headless, `poll_event` timeouts, `guard_io`, inline viewport and `insert_before`, cursor | `references/lifecycle-loop.md` |
| App architecture: MVU, components with hit testing, modals, async with `Process.spawn`, Ractor safety, debugging | `references/architecture.md` |

Runnable examples (each one ran headless on 1.5.2): `examples/hello_tui.rb`
(minimal loop), `examples/dashboard_layout.rb` (nested layouts, data widgets),
`examples/mvu_counter.rb` (Model-View-Update), `examples/stateful_browser.rb`
(List + Table state, click-to-row), `examples/modal_form.rb` (declarative tree
plus the Frame API for the cursor).

In Ratacharm, views draw through `Ratacharm::View#draw(frame, area)` and Charming
owns the loop: the references' loop and MVU patterns explain the library, not how
to structure a Ratacharm app.

## When the gem does not answer

The Rust code delegates the actual drawing, wrapping and layout solving to the
`ratatui` crate (version in the gem's `ext/ratatui_ruby/Cargo.toml`), whose source
is not on disk. For questions about that crate's behavior, use Context7 with
the version-specific `ratatui` library, as `.claude/rules/context7.md` describes.

## Raw paths

- Installed gem: `bundle info --path ratatui_ruby` (`lib/`, `sig/`, `ext/ratatui_ruby/src/`).
- `ext/ratatui_ruby/src/lib.rs`: every Ruby name bound to Rust, in one file.
- Upstream clone: `doc/`, `examples/`, `test/` (upstream tests show intended use).

## Citing

Cite file paths with line numbers as the script prints them (`lib/ratatui_ruby.rb:384`,
`ext/ratatui_ruby/src/events.rs:407`), relative to the gem, and name the gem version.
