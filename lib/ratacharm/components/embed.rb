# frozen_string_literal: true

module Ratacharm
  module Components
    # Hosts any Charming component (or Charming view) in a Ratacharm view: its
    # ANSI `render` becomes styled ratatui text, clipped to the pane (never
    # wrapped). handle_key, handle_mouse (pane-local: the render starts at the
    # pane's top-left), handle_paste and captures_text? go to the component,
    # its Results bubble unchanged (wire on_select/on_submit on the Embed's
    # slot), and every other public method it has (tick, value, selected_item,
    # items=) is delegated, so the controller drives the Embed like the
    # original. Assigns given to the Embed still read as assigns first.
    # Charming components draw no focus: frame the Embed in a Block for a
    # focus border.
    #
    # Charming components paint theme tokens (Badge, List, TabBar) and cannot
    # render without a theme. Unless the component brought its own `theme:`,
    # every draw hands it the Embed's theme (pinned or the app's), else
    # Charming's default theme, as Charming's own render pipeline would.
    # Themed parts built ahead of the render (a Charming Form's fields, the
    # List inside Filepicker or CommandPalette) need `theme:` from the caller.
    #
    #   slot(:spinner) { Ratacharm::Components::Embed.new(Charming::Components::Spinner.new(style: :dots, label: "loading")) }
    #   timer :spin, every: 0.1, action: :spin
    #   def spin = spinner.tick && show
    class Embed < Component
      def initialize(component, **assigns)
        super(**assigns)
        @component = component
      end

      attr_reader :component

      def captures_text?
        component.respond_to?(:captures_text?) && component.captures_text?
      end

      def handle_key(event)
        forward(:handle_key, event)
      end

      def handle_mouse(event)
        forward(:handle_mouse, event)
      end

      def handle_paste(event)
        forward(:handle_paste, event)
      end

      # Charming components define handle_key only when they take keys.
      def focusable? = component.respond_to?(:handle_key)

      def draw(frame, area)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: Ansi.text(themed_render)), area)
      end

      private

      def forward(name, event)
        component.public_send(name, event) if component.respond_to?(name)
      end

      # Charming::View#theme reads this private hash, where Charming's render
      # pipeline puts `theme:`. The theme is lent for this render only: left
      # in place, a later Embed around the same component would take it for
      # the component's own and stop following the app's theme.
      def themed_render
        their = component.send(:assigns)
        lent = !their[:theme]
        their[:theme] = theme || Charming::UI::Theme.default if lent
        component.render
      ensure
        their[:theme] = nil if lent
      end

      def respond_to_missing?(name, include_private = false)
        super || component.respond_to?(name)
      end

      def method_missing(name, ...)
        return super if assigns.key?(name) || !component.respond_to?(name)

        component.public_send(name, ...)
      end
    end
  end
end
