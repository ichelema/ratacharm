# frozen_string_literal: true

require "charming"
require "ratatui_ruby"

require_relative "ratacharm/version"
require_relative "ratacharm/backend"
require_relative "ratacharm/renderer"
require_relative "ratacharm/view"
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
    RatatuiRuby.init_terminal unless RatatuiRuby.terminal_active?
    Charming::Runtime.new(application, backend: Backend.new, renderer: Renderer.new).run
  ensure
    RatatuiRuby.restore_terminal if RatatuiRuby.terminal_active?
  end
end
