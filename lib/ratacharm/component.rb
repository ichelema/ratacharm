# frozen_string_literal: true

module Ratacharm
  # Base class for interactive Ratacharm components: a View that also answers
  # Charming's dispatch protocol. `handle_key`/`handle_mouse` (and `handle_paste`
  # where text is accepted) return a Charming::Components::Result, or nil when
  # unhandled — exactly like Charming components — while drawing happens
  # immediate-mode via #draw(frame, area).
  #
  # Styling follows the application's Charming theme once the app registers one
  # (`theme :dark, built_in: "tokyonight"`): ControllerHelpers#draw hands it over
  # as `app_theme`; `theme:` pins a theme per component. Without a theme
  # components keep ratatui's terminal-default look plus FOCUS_STYLE.
  class Component < View
    Result = Charming::Components::Result

    # Focus indicator without a theme; with one, the theme's :title token (what
    # Charming uses for focused panes). Each component applies it where it reads
    # best (style, highlight_style, border_style, thumb_style). ControllerHelpers#draw
    # syncs `focused` from the controller's focus ring (assign name == slot name).
    FOCUS_STYLE = {fg: :yellow, modifiers: [:bold]}.freeze

    # View math on a tiny terminal (`area.height - 4`, `area.width - 30`) gives
    # negative sizes and origins, which ratatui's native Rect methods reject:
    # every component's draw gets the part of the area at non-negative
    # coordinates instead (empty when nothing is left).
    module NonNegativeArea
      def draw(frame, area)
        return super if area.x >= 0 && area.y >= 0 && area.width >= 0 && area.height >= 0

        x = [area.x, 0].max
        y = [area.y, 0].max
        super(frame, area.with(x: x, y: y, width: [area.right - x, 0].max, height: [area.bottom - y, 0].max))
      end
    end

    def self.inherited(subclass)
      super
      subclass.prepend(NonNegativeArea)
    end

    attr_accessor :focused
    attr_writer :app_theme

    def initialize(theme: nil, **assigns)
      super(**assigns)
      @theme = theme
    end

    # The Charming theme this component paints with (pinned, else the app's), or nil.
    def theme
      @theme || @app_theme
    end

    def handle_key(_event)
      nil
    end

    def handle_mouse(_event)
      nil
    end

    # False keeps the component off the Tab stops (the implicit focus ring and the
    # panes' focus slots): display-only components, and overlays that take the
    # focus through a pushed scope instead — on the ring they would take keys while
    # hidden.
    def focusable?
      true
    end

    private

    def focus_style
      theme_style(:title, FOCUS_STYLE)
    end

    # Splat into widget kwargs: {} when unfocused keeps the widget's defaults.
    def focus_kwargs(key = :style)
      focused ? {key => focus_style} : {}
    end

    # The selected row or tab: the focus style while focused, else the
    # theme's :selected (as Charming's Table and TabBar); without a theme {}
    # keeps the widget's default.
    def selection_kwargs(key)
      style = focused ? focus_style : theme_style(:selected)
      style ? {key => style} : {}
    end

    # Printable text for text-capturing components: one non-control char typed
    # without ctrl/alt. Unbound chords still reach the focused component further
    # down Charming's key ladder — they must not type.
    def character_event?(event)
      char = event.respond_to?(:char) && event.char
      return false unless char && char.length == 1 && !char.match?(/[[:cntrl:]]/)

      !(event.respond_to?(:ctrl) && event.ctrl) && !(event.respond_to?(:alt) && event.alt)
    end
  end
end
