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
    # negative sizes and origins, which ratatui's native Rect methods reject,
    # and a pane may reach past the screen, where nothing is drawn: every
    # component's draw gets the part of its area on the screen (see
    # .visible_area), so it measures and lays out what ratatui shows.
    module VisibleArea
      def draw(frame, area)
        super(frame, Component.visible_area(area, frame.area))
      end
    end

    def self.inherited(subclass)
      super
      subclass.prepend(VisibleArea)
    end

    # The part of *area* at non-negative coordinates and, given *screen* (a
    # frame's area, at the origin), on it: the origin moves in, the far edges
    # stay. Always a Rect: empty, on the edge the area left from, when nothing
    # is left. Pane rects (ControllerHelpers) and a Layout's content_area go
    # through it too, so the mouse and the views get the area components draw in.
    # A class method: an instance method would shadow a `visible_area:` assign.
    def self.visible_area(area, screen = nil)
      x = area.x.clamp(0..screen&.right)
      y = area.y.clamp(0..screen&.bottom)
      area.with(x: x, y: y, width: area.right.clamp(x..screen&.right) - x, height: area.bottom.clamp(y..screen&.bottom) - y)
    end

    # A pane with its list above its field, the field on its last row
    # (Component.dropdown). A Rect, so it clips and draws like one, and
    # clipping keeps the class (Data#with); a pane of the same size from
    # anywhere else is a plain Rect, with the field on top. *field_y* is the
    # field's screen row (the last row unless given, as a Form or a Block has
    # rows below it): clipping keeps it too, so a screen that cuts the field
    # off hides it rather than moving it up.
    class DropdownAbove < RatatuiRuby::Layout::Rect
      attr_reader :field_y

      def initialize(field_y: nil, **rect)
        @field_y = field_y || rect[:y] + rect[:height] - 1
        super(**rect)
      end

      def with(**changes) = self.class.new(field_y: field_y, **to_h, **changes)
    end

    # The pane of a one-row *field* (its x, y and width) with *rows* listed
    # beside it, as an open dropdown: the rows below the field; above it when
    # the *screen* has fewer rows below the field than *rows* and more above
    # than below, as many as fit there (a DropdownAbove). Without a screen,
    # or with the field past its last row, the rows stay below.
    def self.dropdown(field, rows, screen = nil)
      return field.with(height: 1 + rows) unless screen

      below = screen.bottom - field.y - 1
      above = field.y - screen.y
      return field.with(height: 1 + rows) unless below >= 0 && below < rows && above > below

      shown = [rows, above].min
      DropdownAbove.new(x: field.x, y: field.y - shown, width: field.width, height: 1 + shown)
    end

    # The pane *component* gives for *field* on *screen* when it lists above
    # it (a DropdownAbove, from its own `rect`); nil when it lists below, or has
    # no `rect` that takes a field. For a component that holds another (Form,
    # Block): the controller hands the screen to the outer one only.
    def self.rect_above(component, field, screen)
      return unless screen && component.is_a?(Component) && component.respond_to?(:rect) && component.method(:rect).arity == 1

      component.screen_area = screen
      pane = component.rect(field)
      pane if pane.is_a?(DropdownAbove)
    end

    # Paints over what lies under *area*, then its *style* (the theme's text
    # background, as View#paint_background) so it leaves no hole; a style
    # without a background takes the one the view laid (cleared_background).
    # An open Form or Block grows over the panes around it and takes the mouse
    # on its whole pane (ControllerHelpers): they cover it, so no cell shows a
    # pane the clicks never reach. A class method, as visible_area.
    def self.cover(frame, area, style)
      frame.render_widget(RatatuiRuby::Widgets::Clear.new, area)
      background = cleared_background(frame, style)
      style = style ? style.with(bg: background&.bg) : background
      frame.render_widget(RatatuiRuby::Widgets::Block.new(style: style, borders: []), area) if style
    end

    # The style that paints back, over cells a dropdown cleared, the
    # background they had: the component's *text* style's (its theme's :text),
    # else the one the view laid under the frame (ClippedFrame#background).
    # Only the background, so the rows drawn on it look as they do elsewhere;
    # nil without either. A class method, as cover.
    def self.cleared_background(frame, text)
      laid = frame.background if frame.respond_to?(:background)
      background = text&.bg || (laid.bg if laid.is_a?(RatatuiRuby::Style::Style))
      RatatuiRuby::Style::Style.new(bg: background) if background
    end

    attr_accessor :focused
    attr_writer :app_theme
    # The screen's area, from ControllerHelpers#draw before it reads the view's
    # panes: a component that computes its own pane (Toast#rect) clips to it.
    attr_writer :screen_area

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

    # Whether a framed or paned *component* is a Tab stop. One that does not say
    # (a plain View, a Charming one) takes keys when it has handle_key.
    def self.tab_stop?(component)
      component.respond_to?(:focusable?) ? component.focusable? : component.respond_to?(:handle_key)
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

    # A press of the left button: Charming's click? is true for the middle and
    # the right one too, which must not choose anything.
    def left_click?(event)
      event.respond_to?(:click?) && event.click? && event.button_name == :left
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
