# frozen_string_literal: true

module Ratacharm
  module Components
    # Inline image on the Kitty graphics protocol, backed by a
    # Charming::Image::Source. The image bytes travel once out-of-band
    # (Backend#write_escape); the visible part is a block of Unicode
    # placeholder cells whose foreground colour encodes the image id — here
    # rebuilt as ratatui text + exact truecolour style (Charming's ANSI
    # placeholder string would not survive ratatui's cell pipeline).
    #
    # The controller should call `register_transmit` inside the dispatch (e.g.
    # at the top of `show`): the image data goes out ahead of the frame; called
    # while a view draws, it goes out right after the frame.
    # Terminals without graphics support (per Source#supports_graphics?), and
    # NO_COLOR sessions, get the `fallback:` text. Phase 1 upstream: Kitty and Ghostty.
    class Image < Component
      KITTY = Charming::Image::Protocol::Kitty

      def initialize(source:, rows:, cols:, fallback: "", **assigns)
        super(**assigns)
        KITTY.ensure_in_range!(rows, cols) # the diacritics encode at most 297 cells per side
        @source = source
        @rows = rows
        @cols = cols
        @fallback = fallback
      end

      attr_reader :source, :rows, :cols

      # One-time out-of-band transmission: ahead of the frame in a dispatch,
      # right after it in a draw.
      def register_transmit
        return unless graphics? && !source.transmitted?

        Charming::Escape.register(source.transmit(rows: rows, cols: cols))
        source.mark_transmitted
      end

      # The placeholder block as [cells, fg-hex] per row: each cell is the
      # placeholder code point + row/column diacritics; the foreground hex is
      # the exact 24-bit image id (never theme-converted). *height* and *width*
      # cut the block to the cells a pane shows.
      def placeholder_rows(height = rows, width = cols)
        fg = format("#%06x", source.image_id & 0xFFFFFF)
        Array.new([rows, height].min) do |row|
          cells = Array.new([cols, width].min) { |col| KITTY::PLACEHOLDER + KITTY::DIACRITICS[row] + KITTY::DIACRITICS[col] }.join
          [cells, fg]
        end
      end

      def focusable? = false

      def draw(frame, area)
        unless graphics?
          frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: Ansi.text(@fallback), wrap: true), area)
          return
        end

        placeholder_rows(area.height, area.width).each_with_index do |(cells, fg), row|
          frame.render_widget(
            RatatuiRuby::Widgets::Paragraph.new(text: cells, style: {fg: fg}),
            RatatuiRuby::Layout::Rect.new(
              x: area.x, y: area.y + row, width: [cols, area.width].min, height: 1
            )
          )
        end
      end

      private

      # crossterm writes no colour at all when NO_COLOR is set, so the
      # placeholders would lose the image id.
      def graphics?
        source.supports_graphics? && ENV.fetch("NO_COLOR", "").empty?
      end
    end
  end
end
