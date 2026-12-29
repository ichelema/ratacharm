# Changelog

All notable changes to ratacharm are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the versions follow
[Semantic Versioning](https://semver.org/).

## [Unreleased]

### Changed

- When the focused pane leaves the screen and no new Tab stop comes with the same draw, the focus goes back to the pane that had it before, if that pane stayed on the screen, instead of the first pane (ICH-371).
- The `:key` of a Tree row whose node has no `:id` is no longer the Array of labels from the root: pass `expanded?` a node's `:id` or the `:key` of a row in `rows`, as `expanded?(["src"])` now answers `false` (ICH-207).
- The `nodes:` of a Tree and the `children:` of a node are read with `Array()`, as in Charming: an object with `each` but no `to_a` is now taken as one node, not as a list of nodes, and most often raises `NoMethodError` or `TypeError`. Include `Enumerable` in it, or pass its Array (ICH-391).
- A Tree node that contains itself no longer raises `SystemStackError`: `Tree.new` and `nodes=` never return and use up the memory. Keep cycles out of `nodes:` (ICH-207).

### Fixed

- `ratacharm generate screen`, `generate view` and `generate controller` accept a name whose module an app file declares, such as `app/views/home.rb` with only `module Demo; module Home`: an explicit namespace is no longer taken for a class (ICH-574).
- `ratacharm generate screen game` exits with 1 when another file or directory of the app takes `GameState` or `GameController` (`app/models/game_state.rb`, `app/views/game_state/`), and `generate controller` when one takes its controller class, instead of writing a class the app does not load (ICH-575).
- `ratacharm generate controller` refuses an action named like a method the controller inherits, such as `initialize`, `dispatch`, `send`, `open` or a method or slot of the app's `ApplicationController`: it replaced that method (ICH-563).
- `ratacharm generate screen` and `generate model` no longer leave files behind when they exit with 1 for a file that exists or that they cannot write or update: they check every file before they write the first one (ICH-824).
- An error whose message and backtrace are in encodings that do not mix shows Charming's error screen instead of closing the app, and the log gets both with their original bytes: a message read as bytes in an app under a folder that is not ASCII, a UTF-8 message or an Errno there in a C locale, a UTF-16 message anywhere. So does an error whose class name is not ASCII in a source that is not UTF-8 (ICH-641).
- An app suspended while Charming's error screen shows draws it again when it resumes, instead of an empty screen until a key. The error screen also centers itself again after a resize; in `run_app` such a resize now records a frame (ICH-807).
- `Charming::Audio::Player#stop` no longer sends a signal to a sound that `playing?` found finished: its process id could already belong to another process (ICH-828).
- `page_down` and `page_up` in a Table with rows of mixed heights no longer go past a row without showing it, and right after a `rows=` that shrinks the table they move by a page instead of one row (ICH-200).
- A Table that scrolls down to a row shows at once all the rows that fit below it, not with the next draw (ICH-200).
- A Table scrolled down to a `Row` that fits the pane without its `bottom_margin` shows that row, not the one after it (ICH-200).
- A click on the header of a Table sorts the column drawn under it with any `widths:`, and nothing on a blank cell past the columns: with the default widths in a pane of 6, 7 or 9 cells it sorted the column beside. Where `widths:` mix Percentage and Ratio, the edge of a column may move by one cell (ICH-200).
- A Table with a `widths:` entry ratatui cannot read (negative, nil, a Float) raises an `ArgumentError` that shows the widths, instead of a `RangeError` or "wrong number of arguments" (ICH-200).
- The `filter:` of a List or MultiSelectList and the sort of a Table compare a styled label (`Line`, `Span`, `ListItem`, `Cell`, `Paragraph`) by the text it shows: the filter "Span" no longer finds every styled row, styled numbers sort as numbers, and a cell that is only a `Style` sorts as the empty text it shows. `sort_by!` and `toggle_sort` also find a styled header label by its text (ICH-206).
- A plain View framed by a `Block` or given a pane, and a Charming component without `handle_key` (such as `Badge`), are no longer Tab stops: Tab goes straight to the next component that takes keys. An empty slot stays a stop, and on a screen where no pane takes keys (a Toast aside) the panes keep their stop, so the keys do not reach a slot without a pane (ICH-408).
- `Block#height` no longer raises when the child has no Integer `height`: it returns the frame rows alone (ICH-205).
- A Toast dismissed with a click or with escape that stays on screen with the next notice hands the focus back to the pane that had it before (ICH-767).
- A Toast dismissed with a click, with escape or by a timer while it had the focus no longer sends the focus to the first pane: when no new Tab stop comes with the same draw, the keys typed next reach the pane that had the focus before, if that pane stayed on the screen (ICH-371).
- Out-of-band escapes registered while a view draws now reach the terminal right after the frame: a Charming `Image` inside an `Embed` shows on Kitty and Ghostty, and a bell, title or notification registered in a draw goes out with every frame that registers it (ICH-372).
- When the terminal cannot start because stdout is not writable (`/dev/full`, a closed pipe, a closed stdout), at launch or on resume after a suspend, the shell gets back its echo, line editing and ctrl+c, and the app exits with the original `RatatuiRuby::Error::Terminal` instead of going on without a terminal (ICH-373).
- Without `mouse_motion :all` the terminal no longer reports every mouse move, at launch and after a resume: a key held with `coalesce_input true` acts once while the mouse moves, and quitting while the mouse moves leaves no mouse reports in the shell's input (ICH-375).
- After a resize back to the same size, or a SIGCONT, the next frame writes the whole screen again: what another program wrote on it (a background job, a warning on stderr) no longer stays (ICH-376).
- A view or component that does not define `draw` (a typo such as `drow`) shows Charming's error screen with the `NotImplementedError` and its message when it is drawn, instead of closing the app (ICH-377).
- The last progress a task reports shows before its `on_task` action runs, even when the result arrives right behind it and the action quits or takes long (ICH-211).
- A `Timer` ticked by fractions of a second (0.1, 1/3, 1/60) expires on the tick that reaches its duration, not one tick later (ICH-211).
- An `ActivityIndicator` with wide glyphs in `chars:` (CJK, emoji) keeps its width: the label and its ellipsis are no longer cut (ICH-211).
- A `Stopwatch` ticked by fractions of a second (0.1, 1/3, 1/60) shows each second on the tick that reaches it, not one tick later (ICH-813).
- Components, `Markdown` included, follow the terminal's background and color level when they change after the first draw: after `Charming::UI::Background.assume = :light` an `AdaptiveColor` takes its light variant, as in Charming. A view that builds its theme at every draw no longer keeps every theme in memory (ICH-379).
- A `Progressbar` with a `gradient:` paints the colors of Charming's color level (256 colors, 16 colors or none) instead of always 24-bit ones, which came out wrong on terminals without them (ICH-403).
- With `NO_COLOR` set, a Charming `Image` inside an `Embed` shows its `fallback:` text instead of empty cells on Kitty and Ghostty (ICH-768).
- A generated app packaged as a gem starts before its first component or view: its root file no longer raises `Zeitwerk::Error` on the `app/components` or `app/views` directory the package leaves out. In an app generated before, register the two directories only when they exist (ICH-380).
- `ratacharm generate` and `ratacharm db:install` run in a directory that is not the root of an app (no `config/routes.rb` or no `app/controllers/application_controller.rb`), such as ratacharm's own checkout, exit with 1 and write nothing, instead of leaving files there (ICH-381).
- The errors of `ratacharm` suggest `ratacharm` commands (``Run `ratacharm db:install sqlite3` first``) and name a Ratacharm app root, not Charming's (ICH-382).
- The Quick start and the files of a new app no longer ask for a `root "home#show"` route, which listed Home twice in the sidebar of `ratacharm generate layout`: the app opens on the first screen in `config/routes.rb` (ICH-385).
- A Form field with a `help:` that is not a String (a Symbol, a number, any object) draws its `to_s`, as in Charming, instead of showing the error screen; so do the `help:` of a Modal and the `placeholder:` of a TextInput, TextArea, Autocomplete or Palette. An Array given to one of these options, to the `title:` of a Sidebar or to the `label:` of a Button is one line per element, and a Symbol, a number or a String read as bytes in it no longer goes missing. A `help:`, a `title:` and a one-row pane show the first line only: an Array that starts with a Symbol or a number now shows that, not the text after it (ICH-388).
- A Sidebar with a Symbol or a number as its `title:` draws it instead of showing the error screen (ICH-389).
- Enter goes on from a Select without options in a Form: it moves to the next field, or submits from the last one with `nil` for the Select, as in Charming. Space on it now reaches a `key "space"` binding of the app (ICH-392).
- A closed Select keeps the style of a `ListItem` label, as its open list does (ICH-393).
- A TextInput or TextArea without the focus shows a value as wide as its pane whole, such as an inactive field of a Form, instead of cutting its first character (ICH-396).
- A Tree with `nodes: nil`, or `tree.nodes = nil`, is an empty tree, as in Charming, instead of raising `NoMethodError` (ICH-391).
- A Viewport with `follow: true` follows new lines again when a taller pane or a shorter content brings its last line back in view, instead of staying where the user had scrolled (ICH-399).
- Control characters (NUL, carriage return, backspace) in a Viewport no longer count as columns: `wrap: true` shows no blank rows for them, and the horizontal scroll stops at the end of the visible text. A tab after one reaches its 8-column stop, also in the other components that expand tabs (ICH-401).
- A Viewport reaches the columns of a line past 65,535, with the horizontal scroll and with `wrap: true` (ICH-208).
- A ratatui `Line` aligned right or center scrolls sideways and wraps in a Viewport like any other line, instead of repeating its first columns on every wrapped row (ICH-208).
- A Tree thousands of levels deep (10,000 and more) draws and moves instead of raising `SystemStackError` (ICH-207).
- Two sibling nodes of a Tree with the same label and no `:id` open and close on their own. After a `nodes=` that adds, removes or reorders such siblings the open state stays with the position: give them an `:id` to keep it with the node (ICH-207).
- The folders open below a Tree node with an `:id` stay open when that node changes its label (ICH-207).
- A Chart with a single value or a constant series from 2**53 on (a timestamp in nanoseconds, 1e17) draws its points and its cursor, between two different labels, instead of an empty plot: there the axis is widened by about 1% of the value on each side, not by 1, so that the labels stay short (ICH-405).
- A Chart shows values under 1 with four significant digits, on the axes and in the readout: 0.0012 no longer reads as "0", nor -0.004 as "-0". 0.125 reads "0.125", it was "0.13" (ICH-406).
- A Chart with an `x_bounds:` or `y_bounds:` value that is NaN, infinite or 1e300 or more in size takes the default bound on that side instead of showing the error screen. When that is not past the other bound, as in `[5, Float::INFINITY]` over values from 1 to 3, the axis goes from 5 to 6 (ICH-201).
- The bars of a Chart whose `y_bounds:` start past 2**53 are no longer joined by a line along the axis (ICH-201).
- A ratatui `Widgets::Canvas` or `Widgets::Chart` that a view draws with a bound of 1e300 or more in size no longer hangs the app until SIGKILL: the canvas shows its background only, the chart its axes only. So do NaN and infinite bounds, and bounds in reverse order, which hung on a NaN coordinate (ICH-584).
- A tab in the text of a Modal, HelpOverlay, EmptyState, Toast or Palette and in the title of a Block shows as spaces up to the next 8-column stop, as in a List, instead of going missing: "Go", a tab and "home" no longer read "Gohome". So does one in the `help:` of a Form, the `title:` of a Sidebar, the `label:` of a Button and the `placeholder:` of a TextInput, TextArea, Autocomplete or Palette. A tab that starts a line of a Modal's message still does not show: ratatui trims the lines it wraps (ICH-409).
- A Toast is as wide as its text: a tab or the carriage return of a CRLF line no longer leaves an empty column (ICH-409).
- A tab in a segment or a hint of a StatusBar no longer pushes the right segment out of the row. The tab stops count from the start of the segment, or of the hint's key or description (ICH-409).
- An escape that is not a color in a segment or a hint of a StatusBar, such as the `\e(B` of `tput sgr0` or one cut off, no longer moves the right segment or takes the text after it (ICH-409).
- A tab in a Select's label shows as spaces up to the next 8-column stop, on the field and in the open list. A line break in a String label shows as a space, and one at its end does not show: the closed field cut the label there and lost its arrow. A `ListItem` label whose content is a Symbol or a number shows in the open list too, not only on the field (ICH-203).
- A tab in a Tabs title given as a ratatui `Line` or `Span` shows as spaces up to the next 8-column stop, and a click after it selects the title under the mouse. So does a click after a title with a line break or another control character (ICH-203).
- A ratatui `Line` with `spans: nil` is an empty title of Tabs, and an empty label of a Select, instead of raising `NoMethodError` (ICH-203).
- ANSI colors and underline styles written with colons, such as `\e[38:5:196m`, `\e[58:2::255:0:0m` and `\e[4:3m`, show wherever ANSI text does, instead of going missing with the other codes of their sequence: `\e[1;4:3m` is bold and underlined. Every underline style shows as a plain underline (ICH-714).
- The `label:` of a Timer, Stopwatch, Spinner, Audio, Gauge, LineGauge or Progressbar shows its ANSI colors, such as those of a Charming `Style#render`, instead of their codes (`[38;2;255;0;0mtea[0m`). ratatui takes one style for the label of a Gauge, LineGauge or Progressbar: one in several colors shows without them. The label of a Gauge in the color of its bar shows inverted where the bar is full. A tab in these labels shows as spaces up to the next 8-column stop, instead of going missing (ICH-407).
- The `label:` of a Badge, the items and the separator of a Breadcrumbs and the `message:` of a Toast show their ANSI colors instead of their codes. `Badge#width`, the clicks on a Breadcrumbs and the box of a Toast count only the text that shows, and `Badge#label` returns that text (ICH-204).
