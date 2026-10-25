# frozen_string_literal: true

module Ratacharm
  module Components
    # Ratatui's mascot, a rat at a terminal, on ratatui's RatatuiMascot
    # widget: 32 x 16 cells of half blocks in fixed indexed colors, inside an
    # optional RatatuiRuby::Widgets::Block (its one option). Display only: no
    # keys, no mouse, no Result, no Tab stop, and no state, so views draw it
    # inline without a slot. `width` and `height` give its natural size, the
    # block's borders, padding and title rows included; smaller areas clip it.
    #
    #   mascot = Ratacharm::Components::RatatuiMascot.new(block: RatatuiRuby::Widgets::Block.new(borders: [:all]))
    #   size = [mascot.width, mascot.height].map { |cells| RatatuiRuby::Layout::Constraint.length(cells) }
    #   mascot.draw(frame, area.centered(*size))
    class RatatuiMascot < Component
      def initialize(block: nil, **assigns)
        super(**assigns)
        @block = block
      end

      def width = 32 + frame_size.first

      def height = 16 + frame_size.last

      def focusable? = false

      def draw(frame, area)
        frame.render_widget(RatatuiRuby::Widgets::RatatuiMascot.new(block: @block), area)
      end

      private

      # Columns and rows the block takes, measured on a probe as large as a
      # ratatui buffer can be. Block#inner wants the borders as an array
      # (ratatui takes :all too) and forgets the row ratatui keeps for titles
      # on a side without a border.
      def frame_size
        return [0, 0] unless @block

        borders = Array(@block.borders)
        probe = RatatuiRuby::Layout::Rect.new(width: 0xFFFF, height: 0xFFFF)
        inner = @block.with(borders: borders).inner(probe)
        title_rows = title_sides.count { |side| !borders.intersect?([:all, side]) }
        [probe.width - inner.width, probe.height - inner.height + title_rows]
      end

      def title_sides
        sides = @block.titles.map { |title| (title.is_a?(Hash) && title[:position] == :bottom) ? :bottom : :top }
        sides << :top if @block.title
        sides.uniq
      end
    end
  end
end
