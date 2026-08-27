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
    # The controller MUST call `register_transmit` inside the dispatch (e.g.
    # at the top of `show`) — Charming collects escapes only there.
    # Terminals without graphics support (per Source#supports_graphics?) get
    # the `fallback:` text. Phase 1 upstream: Kitty and Ghostty.
    class Image < Component
      KITTY = Charming::Image::Protocol::Kitty

      def initialize(source:, rows:, cols:, fallback: "", **assigns)
        super(**assigns)
        @source = source
        @rows = rows
        @cols = cols
        @fallback = fallback
      end

      attr_reader :source, :rows, :cols

      # One-time out-of-band transmission; call during a dispatch.
      def register_transmit
        return unless source.supports_graphics? && !source.transmitted?

        Charming::Escape.register(source.transmit(rows: rows, cols: cols))
        source.mark_transmitted
      end

      # The placeholder block as [cells, fg-hex] per row: each cell is the
      # placeholder code point + row/column diacritics; the foreground hex is
      # the exact 24-bit image id (never theme-converted).
      def placeholder_rows
        fg = format("#%06x", source.image_id & 0xFFFFFF)
        Array.new(rows) do |row|
          cells = Array.new(cols) { |col| KITTY::PLACEHOLDER + KITTY::DIACRITICS[row] + KITTY::DIACRITICS[col] }.join
          [cells, fg]
        end
      end

      def draw(frame, area)
        unless source.supports_graphics?
          frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: @fallback.to_s, wrap: true), area)
          return
        end

        placeholder_rows.each_with_index do |(cells, fg), row|
          break if row >= area.height

          frame.render_widget(
            RatatuiRuby::Widgets::Paragraph.new(text: cells, style: {fg: fg}),
            RatatuiRuby::Layout::Rect.new(
              x: area.x, y: area.y + row, width: [cols, area.width].min, height: 1
            )
          )
        end
      end
    end
  end
end
