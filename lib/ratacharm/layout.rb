# frozen_string_literal: true

module Ratacharm
  # Charming's `layout` DSL for Ratacharm views: `layout AppLayout` in a
  # controller wraps every `draw` in AppLayout, a subclass of this class. The
  # layout gets Charming's layout assigns (the view's own, `content` — the
  # view —, `screen` and `controller`) and draws the shared chrome; super
  # draws the content in #content_area, and the content's panes move there.
  # A layout pane named after a controller slot gets the slot's component as
  # an assign, focus flag and theme included:
  #
  #   class AppLayout < Ratacharm::Layout
  #     def panes(area) = {sidebar: split(area).first, **super}
  #     def content_area(area) = split(area).last
  #
  #     def draw(frame, area)
  #       sidebar.draw(frame, split(area).first)
  #       super
  #     end
  #
  #     private
  #
  #     def split(area) = RatatuiRuby::Layout::Layout.split(area, direction: :horizontal,
  #       constraints: [RatatuiRuby::Layout::Constraint.length(22), RatatuiRuby::Layout::Constraint.fill(1)])
  #   end
  #
  # Charming's string layouts keep wrapping `render`; `draw` skips them.
  class Layout < View
    # The app's theme, also with a slot named theme in a pane: that assign is the
    # slot's component, which the layout reads with controller.component_for(:theme).
    def theme = assigns[:theme].is_a?(Charming::UI::Theme) ? super : @app_theme

    # Never a negative content_area (tall chrome): Layout.split in the view rejects it.
    def draw(frame, area)
      content.draw(frame, Component.visible_area(content_area(area)))
    end

    # Where the screen's view goes: the whole area unless overridden.
    def content_area(area) = area

    def panes(area)
      content.respond_to?(:panes) ? content.panes(Component.visible_area(content_area(area))) : {}
    end
  end
end
