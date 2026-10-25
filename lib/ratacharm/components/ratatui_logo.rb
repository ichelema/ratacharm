# frozen_string_literal: true

module Ratacharm
  module Components
    # The Ratatui wordmark on ratatui's RatatuiLogo widget: two rows of block
    # characters in the text's own colors (RatatuiRuby always draws ratatui's
    # small logo and takes no options). Display only: no keys, no mouse, no
    # Result, no Tab stop, and no state, so views draw it inline without a
    # slot. `width` and `height` give its natural size; smaller areas clip it.
    #
    #   logo = Ratacharm::Components::RatatuiLogo.new
    #   size = [logo.width, logo.height].map { |cells| RatatuiRuby::Layout::Constraint.length(cells) }
    #   logo.draw(frame, area.centered(*size))
    class RatatuiLogo < Component
      def width = 27

      def height = 2

      def focusable? = false

      def draw(frame, area)
        frame.render_widget(RatatuiRuby::Widgets::RatatuiLogo.new, area)
      end
    end
  end
end
