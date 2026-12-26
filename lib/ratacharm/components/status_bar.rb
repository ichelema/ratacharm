# frozen_string_literal: true

module Ratacharm
  module Components
    # The classic bottom bar: one row with left-, center- and right-aligned
    # segments (mode, key hints, app state), filled with the theme's :footer
    # style (reversed without a theme). Segments are Strings — ANSI styling
    # becomes cell styles, so Charming-styled snippets keep their colors — or
    # callables returning one, re-read on every draw. Charming's StatusBar lays
    # out the row, so segments sit where Charming puts them: where they collide
    # the right one wins over the center, the center over the left, and a wide
    # character cut at the boundary becomes a space. A tab goes to the next
    # 8-column stop, counted from the start of its segment.
    #
    # `hints:` fills the center when no center is given: [key, description]
    # pairs drawn as "key description" (a callable may return nil for none).
    # Anything yielding pairs works, so a controller's
    # `self.class.key_bindings` gives an automatic hint line.
    #
    #   StatusBar.new(left: -> { mode.upcase }, right: "main", hints: [["q", "quit"], ["?", "help"]])
    #
    # Display only: no keys, no mouse. It draws on the first row of its area.
    # Built in a view, pass it the view's `theme:`; passed as a view assign it
    # gets the app theme from ControllerHelpers#draw.
    class StatusBar < Component
      FALLBACK = {modifiers: [:reversed]}.freeze
      # Every escape, one cut off included; the group is an SGR.
      ESCAPES = /#{Ansi::SGR_SPLIT}|#{Ansi::OTHER_ESCAPES}|\e/

      def initialize(left: "", center: "", right: "", hints: nil, **assigns)
        super(**assigns)
        @left = left
        @center = center
        @right = right
        @hints = hints
      end

      def focusable? = false

      def draw(frame, area)
        row = RatatuiRuby::Layout::Rect.new(x: area.x, y: area.y, width: area.width, height: [area.height, 1].min)
        # Layered ratatui paragraphs would let a wide character hide the first cell of the
        # segment drawn over it; an empty Style leaves the bar style to ratatui.
        segments = Charming::Components::StatusBar.new(
          width: row.width, left: segment(@left), center: segment(@center), right: segment(@right),
          hints: (resolve(@hints) || nil)&.map { |key, description| [expanded(key), expanded(description)] }, # false: no hints, like nil
          style: Charming::UI::Style.new
        ).render
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: Ansi.text(segments), style: theme_style(:footer, FALLBACK)), row)
      end

      private

      def resolve(value) = value.respond_to?(:call) ? value.call : value

      def segment(value) = expanded(resolve(value))

      # Charming measures the segments and raises on byte reads: they read as UTF-8
      # first. It takes a tab as one column, and Ansi.text would then push the rest
      # of the row out: the tabs are spaces already, their stops counted without the
      # escapes. Of these only the SGRs are left: Charming counts some of the others
      # as text, and one cut off would take the spaces next to it as its end. It
      # counts an SGR with ":" as text too: each one is written again with ";".
      def expanded(value)
        Ansi.utf8(value.to_s).gsub(ESCAPES) { semicolons($1) if $1 }.split("\t", -1).reduce do |left, right|
          "#{left}#{" " * (8 - Ansi.width(Ansi.strip(left)) % 8)}#{right}"
        end.to_s
      end

      def semicolons(sgr) = Ansi.sgr_lists(sgr[2..-2]).map { |codes| "\e[#{codes.join(";")}m" }.join
    end
  end
end
