# frozen_string_literal: true

module Ratacharm
  module Components
    # The classic `?` help screen, like Charming's HelpOverlay: key bindings
    # as a two-column cheat sheet (key, description) in a centered box. Build
    # it from a controller class, whose action names read as descriptions
    # ("open_palette" → "Open palette"), or from explicit entries:
    #
    #   HelpOverlay.for_controller(HomeController)
    #   HelpOverlay.new(bindings: {"q" => "Quit", "ctrl+p" => "Command palette"})
    #
    # Any key → Result.cancelled, and captures_text? is true: a typed letter
    # closes the overlay instead of firing that letter's binding underneath.
    # While its scope is open it receives every click in screen coordinates:
    # any click → Result.cancelled too; the wheel, motion and release → nil.
    # It is no Tab stop (focusable? is false): pair it with Charming's modal
    # focus scope so keys reach it at all:
    #
    #   key "?", :open_help            # focus.push_scope([:help], origin: :modal), then show
    #   on_cancel :help, :close_help   # focus.pop_scope, then show
    #   slot(:help) { Ratacharm::Components::HelpOverlay.for_controller(self.class) }
    #
    # Draw it LAST in the view (over everything) with the full screen area:
    # assign `help: (help if focus.focused?(:help))`, then `help&.draw(frame, area)`.
    # It centers itself, `width:` columns wide and one row per binding plus
    # the border tall, never past the area, and clears its backdrop. Theme
    # tokens: :info for keys (cyan without a theme), :text for descriptions,
    # :modal (box), :title, and :border — the focus style while focused, i.e. open.
    class HelpOverlay < Component
      DEFAULT_TITLE = "Keyboard Shortcuts"
      DEFAULT_WIDTH = 44
      # Charming's two spaces between the key column and the descriptions.
      COLUMN_SPACING = 2

      def self.for_controller(controller_class, title: DEFAULT_TITLE, **assigns)
        bindings = controller_class.key_bindings.transform_values { |action| action.to_s.tr("_", " ").capitalize }
        new(bindings: bindings, title: title, **assigns)
      end

      # *bindings* maps key names (symbols or strings) to descriptions.
      def initialize(bindings:, title: DEFAULT_TITLE, width: DEFAULT_WIDTH, **assigns)
        super(**assigns)
        @bindings = bindings
        @title = title
        @width = width
      end

      def captures_text?
        true
      end

      # Reached through its pushed focus scope only.
      def focusable? = false

      def handle_key(_event)
        Result.cancelled
      end

      def handle_mouse(event)
        Result.cancelled if event.click?
      end

      def draw(frame, area)
        rows = [@bindings.size, 1].max # the "No key bindings" line
        rect = area.centered(RatatuiRuby::Layout::Constraint.length(@width), RatatuiRuby::Layout::Constraint.length(rows + 2))
        block = RatatuiRuby::Widgets::Block.new(
          title: Ansi.expand_row(@title), borders: [:all], border_type: :rounded, padding: [1, 1, 0, 0],
          style: theme_style(:modal), title_style: theme_style(:title),
          border_style: focused ? focus_style : theme_style(:border)
        )
        frame.render_widget(RatatuiRuby::Widgets::Clear.new, rect)
        frame.render_widget(block, rect)
        frame.render_widget(cheat_sheet, block.inner(rect))
      end

      private

      def cheat_sheet
        if @bindings.empty?
          return RatatuiRuby::Widgets::Paragraph.new(text: "No key bindings", style: theme_style(:muted, {fg: :dark_gray}))
        end

        key_style = theme_style(:info, {fg: :cyan})
        RatatuiRuby::Widgets::Table.new(
          rows: @bindings.map { |key, description| [RatatuiRuby::Widgets::Cell.new(content: cell(key), style: key_style), cell(description)] },
          widths: [@bindings.keys.map { |key| RatatuiRuby::Text.width(cell(key)) }.max, RatatuiRuby::Layout::Constraint.fill(1)],
          column_spacing: COLUMN_SPACING, style: theme_style(:text)
        )
      end

      def cell(text) = Ansi.expand_rows(text.to_s)
    end
  end
end
