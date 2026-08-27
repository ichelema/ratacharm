# frozen_string_literal: true

module Ratacharm
  # Base class for interactive Ratacharm components: a View that also answers
  # Charming's dispatch protocol. `handle_key`/`handle_mouse` return a
  # Charming::Components::Result (or nil when unhandled) — exactly like Charming
  # components — while drawing happens immediate-mode via #draw(frame, area).
  class Component < View
    Result = Charming::Components::Result

    # Shared focus indicator style; each component applies it where it reads
    # best (style, highlight_style, thumb_style). ControllerHelpers#draw syncs
    # `focused` from the controller's focus ring (assign name == slot name).
    FOCUS_STYLE = {fg: :yellow, modifiers: [:bold]}.freeze

    attr_accessor :focused

    def handle_key(_event)
      nil
    end

    def handle_mouse(_event)
      nil
    end

    private

    # Splat into widget kwargs: {} when unfocused keeps the widget's defaults.
    def focus_kwargs(key = :style)
      focused ? {key => FOCUS_STYLE} : {}
    end
  end
end
