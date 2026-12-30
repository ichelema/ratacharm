# frozen_string_literal: true

require "charming"
require "ratatui_ruby"

require_relative "ratacharm/version"
require_relative "ratacharm/patches"
require_relative "ratacharm/ansi"
require_relative "ratacharm/theme"
require_relative "ratacharm/backend"
require_relative "ratacharm/renderer"
require_relative "ratacharm/view"
require_relative "ratacharm/layout"
require_relative "ratacharm/component"
require_relative "ratacharm/components/list"
require_relative "ratacharm/components/button"
require_relative "ratacharm/components/table"
require_relative "ratacharm/components/viewport"
require_relative "ratacharm/components/tabs"
require_relative "ratacharm/components/text_input"
require_relative "ratacharm/components/text_area"
require_relative "ratacharm/components/modal"
require_relative "ratacharm/components/select"
require_relative "ratacharm/components/form"
require_relative "ratacharm/components/tree"
require_relative "ratacharm/components/image"
require_relative "ratacharm/components/sidebar"
require_relative "ratacharm/components/palette"
require_relative "ratacharm/components/activity_indicator"
require_relative "ratacharm/components/audio"
require_relative "ratacharm/components/autocomplete"
require_relative "ratacharm/components/badge"
require_relative "ratacharm/components/bar_chart"
require_relative "ratacharm/components/block"
require_relative "ratacharm/components/breadcrumbs"
require_relative "ratacharm/components/calendar"
require_relative "ratacharm/components/canvas"
require_relative "ratacharm/components/chart"
require_relative "ratacharm/components/embed"
require_relative "ratacharm/components/empty_state"
require_relative "ratacharm/components/filepicker"
require_relative "ratacharm/components/gauge"
require_relative "ratacharm/components/help_overlay"
require_relative "ratacharm/components/line_gauge"
require_relative "ratacharm/components/markdown"
require_relative "ratacharm/components/multi_select_list"
require_relative "ratacharm/components/paginator"
require_relative "ratacharm/components/paragraph"
require_relative "ratacharm/components/progressbar"
require_relative "ratacharm/components/ratatui_logo"
require_relative "ratacharm/components/ratatui_mascot"
require_relative "ratacharm/components/scrollbar"
require_relative "ratacharm/components/sparkline"
require_relative "ratacharm/components/spinner"
require_relative "ratacharm/components/status_bar"
require_relative "ratacharm/components/stopwatch"
require_relative "ratacharm/components/timer"
require_relative "ratacharm/components/toast"
require_relative "ratacharm/slot_names"
require_relative "ratacharm/controller_helpers"
require_relative "ratacharm/shell"

# Ratacharm: Charming's Rails-like MVC (routes, controllers, state, event loop)
# with RatatuiRuby as the rendering layer. Event-driven repaints (only on
# controller responses) drawing immediate-mode ratatui widgets.
module Ratacharm
  # Entry point, mirroring Charming.run: boots a Charming Runtime wired to the
  # RatatuiRuby backend and renderer. The terminal is restored even on crash.
  def self.run(application)
    # Runtime#initialize reads backend.size before setup_terminal runs, and
    # RatatuiRuby refuses size queries on an uninitialized terminal.
    backend = Backend.new.tap(&:enter_alt_screen)
    renderer = Renderer.new(no_color: !ENV.fetch("NO_COLOR", "").empty?)
    Charming::Runtime.new(application, backend: backend, renderer: renderer).run
  ensure
    RatatuiRuby.restore_terminal if RatatuiRuby.terminal_active?
  end
end
