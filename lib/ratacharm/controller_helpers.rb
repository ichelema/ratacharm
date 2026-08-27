# frozen_string_literal: true

module Ratacharm
  # Controller mixin: `draw(view)` responds with a Ratacharm view as the body.
  # Bypasses Controller#render on purpose — Charming's render_body coerces every
  # body to a String, while the Ratacharm renderer needs the callable view intact.
  #
  # Views that define `panes(area)` (name => Rect, computed with ratatui's pure
  # Layout.split) get their panes registered as Charming render artifacts, so
  # dispatch_mouse hit-tests clicks and routes them to the matching slot's
  # component — same contract as Charming's screen_layout panes.
  module ControllerHelpers
    def draw(view)
      sync_focus(view)
      register_view_artifacts(view)
      assign_response(Charming::Response.render(view), "draw(#{view.class})")
    end

    private

    # Assign-name == slot-name convention: every Component assign picks up its
    # `focused` flag from the focus ring right before drawing, so components
    # can show a focus indicator without per-controller wiring.
    def sync_focus(view)
      view.assigns.each do |name, value|
        value.focused = (focus.current == name) if value.is_a?(Ratacharm::Component)
      end
    end

    def register_view_artifacts(view)
      return unless view.respond_to?(:panes)

      # Layout-only panes (no same-named slot/method on the controller, e.g. a
      # static :content area) are skipped — registering them as focus slots
      # raises Charming::UnknownSlot.
      panes = view.panes(screen_area).select { |name, _| respond_to?(name, true) }
      return if panes.empty?

      dispatch_render_artifacts << Charming::RenderArtifacts.new(
        focus_slots: panes.keys,
        mouse_targets: panes.map { |name, rect| mouse_target(name, rect) }
      )
    end

    def screen_area
      RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: screen.width, height: screen.height)
    end

    # Charming hit-testing wants its own Rect (cover?/inset); pane rects come
    # from ratatui's Layout.split, so convert. Panes have no border/padding of
    # their own here — inner_rect equals rect.
    def mouse_target(name, rect)
      charming_rect = Charming::Layout::Rect.new(
        x: rect.x, y: rect.y, width: rect.width, height: rect.height
      )
      {name: name, rect: charming_rect, inner_rect: charming_rect}
    end
  end
end
