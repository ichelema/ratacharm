# frozen_string_literal: true

module Ratacharm
  # Base class for interactive Ratacharm components: a View that also answers
  # Charming's dispatch protocol. `handle_key`/`handle_mouse` return a
  # Charming::Components::Result (or nil when unhandled) — exactly like Charming
  # components — while drawing happens immediate-mode via #draw(frame, area).
  class Component < View
    Result = Charming::Components::Result

    def handle_key(_event)
      nil
    end

    def handle_mouse(_event)
      nil
    end
  end
end
