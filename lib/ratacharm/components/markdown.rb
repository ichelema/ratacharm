# frozen_string_literal: true

require_relative "viewport"

module Ratacharm
  module Components
    # CommonMark/GFM source (headings, emphasis, lists, quotes, tables,
    # syntax-highlighted code) rendered by Charming's Markdown renderer with
    # the component's Charming theme, its ANSI styling turned into ratatui
    # spans. It wraps at `width:` columns, or at the pane width when nil;
    # the rendered lines are cached until the content, the width or the theme
    # change. The content may be any object (via to_s), read as UTF-8 text;
    # tabs expand to CommonMark's 4-column stops (ratatui cells drop them).
    #
    # Scrolls like Viewport: up/k / down/j by a line, page up/down by the pane
    # height less one line, home/end, the wheel by Viewport::WHEEL lines —
    # all Result.handled. The scroll stops at the last screenful and re-clamps
    # on every draw, so a taller or wider pane never leaves it past the end;
    # content= shows the new document from the top. Other keys and clicks:
    # nil. No focus indicator of its own: frame it in a Block for one.
    #
    # `hyperlinks: true` makes Charming emit OSC 8 links, which ratatui cells
    # cannot carry: the escapes are dropped and the URL with them. The default
    # (false) shows "text <url>" instead.
    #
    #   slot(:readme) { Ratacharm::Components::Markdown.new(content: File.read("README.md")) }
    #   # view: readme.draw(frame, panes(area)[:readme])
    class Markdown < Component
      def initialize(content:, width: nil, syntax_highlighting: true, style: :dark, base_url: nil,
        hyperlinks: false, **assigns)
        super(**assigns)
        @content = content
        @width = width
        @options = {syntax_highlighting: syntax_highlighting, style: style, base_url: base_url, hyperlinks: hyperlinks}
        @offset = @max_offset = @height = 0
      end

      attr_reader :content, :offset

      def content=(content)
        @content = content
        @offset = 0
      end

      def handle_key(event)
        case Charming.key_of(event)
        when :up, :k then scroll_by(-1)
        when :down, :j then scroll_by(+1)
        when :page_up then scroll_by(-page)
        when :page_down then scroll_by(+page)
        when :home then scroll_to(0)
        when :end then scroll_to(@max_offset)
        end
      end

      def handle_mouse(event)
        return nil unless event.scroll?

        scroll_by((event.button_name == :scroll_up) ? -Viewport::WHEEL : +Viewport::WHEEL)
      end

      def draw(frame, area)
        text = lines(@width || area.width)
        @height = area.height
        @max_offset = [text.length - area.height, 0].max
        @offset = @offset.clamp(0, @max_offset)
        # Only the visible slice crosses into ratatui (whose scroll offset is a u16).
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: text[@offset, area.height]), area)
      end

      private

      def scroll_by(delta) = scroll_to(@offset + delta)

      # Before the first draw nothing scrolls (no lines yet), so no PAGE fallback.
      def page = [@height - 1, 1].max

      # Clamped against the last draw's lines and pane height.
      def scroll_to(offset)
        @offset = offset.clamp(0, @max_offset)
        Result.handled
      end

      # The key holds a copy of the content: a String edited in place must not hit the cache.
      def lines(width)
        key = [content.dup, width, theme]
        return @lines if key == @key

        @key = key
        @lines = Ansi.text(Charming::Markdown::Renderer.new(content: source, width: width, theme: theme, **@options).render)
      end

      # Commonmarker raises on anything but valid UTF-8 (nil and Symbols are US-ASCII,
      # File.binread and HTTP bodies binary, Latin-1 is transcoded), and ratatui cells
      # drop tabs: they become spaces at CommonMark's 4-column stops, which leaves the
      # block structure as parsed.
      def source
        Ansi.utf8(content.to_s).encode(Encoding::UTF_8, invalid: :replace, undef: :replace)
          .gsub(/([^\t\n]*)\t/) { "#{$1}#{" " * (4 - $1.length % 4)}" }
      end
    end
  end
end
