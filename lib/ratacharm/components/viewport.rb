# frozen_string_literal: true

module Ratacharm
  module Components
    # Scrollable text pane. `content:` is a String (one line per "\n"), an
    # Array (one line per element: Strings, split at their own "\n", or styled
    # ratatui Text::Line / Text::Span) or a single Line or Span; an object that
    # responds to render (a Charming component or view) shows its render, as in
    # Charming, anything else its to_s. ANSI colors in a String show as colors,
    # also in the Strings of an Array: a color left open goes on in the next ones.
    # Strings read as UTF-8 (U+FFFD for stray bytes), tabs expand to 8-column
    # stops. content= refreshes it and keeps the scroll position, clamped:
    # reset it with scroll_to(0) when the document changes.
    #
    # Keys, all Result.handled: up/k and down/j scroll a line, left/h and
    # right/l a column, page up/down the pane height less one line (PAGE
    # before the first draw), home goes to the top-left, end to the last
    # screenful. The wheel scrolls WHEEL lines. Clicks and other keys: nil.
    # A scrollbar takes the last column when the lines overflow a pane of 3 or
    # more rows; while focused the text takes the focus style.
    #
    # Charming's options: `wrap: true` cuts lines into pane-wide rows, no word
    # breaks (no horizontal scroll then); `follow: true` keeps the last line
    # in view as the content grows, stops when the user scrolls up and starts
    # again at the bottom (at_bottom? tells); `offset:` / `column:` set the
    # starting position; `keymap: nil` turns the h/j/k/l letters off. The pane
    # gives the size: width: and height: are not used.
    #
    #   slot(:log) { Ratacharm::Components::Viewport.new(content: "", follow: true) }
    #   # show: log.content = File.read(path); view: log.draw(frame, panes(area)[:log])
    class Viewport < Component
      PAGE = 10
      WHEEL = 3
      VIM_KEYS = {k: :up, j: :down, h: :left, l: :right}.freeze
      STYLED = [RatatuiRuby::Text::Line, RatatuiRuby::Text::Span].freeze

      def initialize(content:, offset: 0, column: 0, wrap: false, follow: false, keymap: :vim, **assigns)
        super(**assigns)
        @content = content
        @offset = offset
        @column = column
        @wrap = wrap
        @follow = @following = follow
        @keymap = keymap
        settle
      end

      attr_reader :content, :offset, :column

      def content=(content)
        @content = content
        settle
      end

      # True when the last line is in view (as of the last draw's pane size).
      def at_bottom?
        @offset >= max_offset
      end

      def handle_key(event)
        key = Charming.key_of(event)
        key = VIM_KEYS.fetch(key, key) if @keymap == :vim
        case key
        when :up then scroll_by(-1)
        when :down then scroll_by(+1)
        when :page_up then scroll_by(-page)
        when :page_down then scroll_by(+page)
        when :end then scroll_to(max_offset)
        when :left then scroll_column(-1)
        when :right then scroll_column(+1)
        when :home
          @column = 0
          scroll_to(0)
        end
      end

      def handle_mouse(event)
        return nil unless event.respond_to?(:scroll?) && event.scroll?

        scroll_by((event.button_name == :scroll_up) ? -WHEEL : +WHEEL)
      end

      # Only the rows in view reach ratatui, each cut at its first column in
      # view: ratatui scrolls by a u16, and not at all a Line aligned right or
      # center.
      def draw(frame, area)
        return if area.width.zero? || area.height.zero?

        @height = area.height
        @width = area.width
        # The scrollbar's column, when ratatui draws one: its arrows leave no
        # track below 3 rows. More lines than rows settles it without wrapping
        # the content twice.
        @width -= 1 if @height > 2 && (lines.length > @height || rows.length > @height)
        settle
        rows[@offset, @height].each_with_index do |(line, byte), y|
          byte, blank = @column.zero? ? [byte, 0] : left_edge(line)
          frame.render_widget(
            RatatuiRuby::Widgets::Paragraph.new(text: [from(line, byte)], **focus_kwargs),
            RatatuiRuby::Layout::Rect.new(x: area.x + blank, y: area.y + y, width: [@width - blank, 0].max, height: 1)
          )
        end
        draw_scrollbar(frame, area) if @width < area.width
      end

      # Public: controllers reset the scroll (e.g. when the shown document
      # changes) with scroll_to(0).
      def scroll_to(offset)
        @offset = offset.clamp(0, max_offset)
        @following = at_bottom? if @follow
        Result.handled
      end

      private

      # content_length counts scroll positions, so the thumb reaches the
      # bottom of the track on the last screenful.
      def draw_scrollbar(frame, area)
        frame.render_widget(
          RatatuiRuby::Widgets::Scrollbar.new(
            content_length: max_offset + 1, position: @offset,
            **focus_kwargs(:thumb_style)
          ),
          RatatuiRuby::Layout::Rect.new(x: area.x + @width, y: area.y, width: 1, height: area.height)
        )
      end

      def scroll_by(delta)
        scroll_to(@offset + delta)
      end

      def scroll_column(delta)
        @column = (@column + delta).clamp(0, max_column)
        Result.handled
      end

      # Back in range after the content or the pane changed, at the bottom
      # while following.
      def settle
        @offset = @following ? max_offset : @offset.clamp(0, max_offset)
        @column = @column.clamp(0, max_column) unless @column.zero?
        @following = true if @follow && at_bottom?
      end

      def page = @height ? [@height - 1, 1].max : PAGE

      # Before the first draw the pane counts as one row and one column.
      def max_offset
        [rows.length - (@height || 1), 0].max
      end

      def max_column
        return 0 if wrap?

        # Control characters only add to a measure: taking them out of the lines
        # that look wider than the widest so far is enough, and much faster.
        widest = lines.reduce(0) do |max, line|
          text = raw(line)
          (RatatuiRuby::Text.width(text) > max) ? [max, RatatuiRuby::Text.width(visible(text))].max : max
        end
        [widest - (@width || 1), 0].max
      end

      def wrap?
        @wrap && @width&.positive?
      end

      # Screen rows as [line, first byte of its plain text]: one per line, or
      # with wrap: one per pane-wide slice of each line (Charming's hard wrap).
      # Cached with the lines. Lines already wrapped at this width keep their
      # starts: a growing log measures only its new lines.
      def rows
        key = [lines, wrap? && @width]
        return @rows if key == @key

        known = (key.last == @key&.last) ? @starts : {}
        @key = key
        @starts = {}
        @rows = lines.flat_map do |line|
          next [[line, 0]] unless wrap?

          (@starts[line] ||= known[line] || wrap_starts(line)).map { |byte| [line, byte] }
        end
      end

      # Row starts of a wrapped line, in bytes. Each row takes the glyphs that
      # fit whole, so a wide glyph across the edge starts the next row: cut
      # there, ratatui would show it whole and push that row's last glyph out,
      # never shown.
      def wrap_starts(line)
        text = plain(line)
        width = RatatuiRuby::Text.width(text)
        return (0...[width, 1].max).step(@width) if width <= @width || text.ascii_only?

        x = byte = 0 # x: columns of the row so far
        text.each_grapheme_cluster.with_object([0]) do |glyph, starts|
          glyph_width = RatatuiRuby::Text.width(glyph)
          if x.positive? && x + glyph_width > @width
            starts << byte
            x = 0
          end
          x += glyph_width
          byte += glyph.bytesize
        end
      end

      # Where the horizontal scroll cuts a line: the first byte in view and the
      # columns to leave blank before it, the visible half of a wide glyph cut
      # at the left edge (ratatui would show it whole and push the row's last
      # glyph out).
      def left_edge(line)
        text = plain(line)
        return [@column, 0] if text.ascii_only?

        x = byte = 0
        text.each_grapheme_cluster do |glyph|
          break if x >= @column

          x += RatatuiRuby::Text.width(glyph)
          byte += glyph.bytesize
        end
        [byte, [x - @column, 0].max]
      end

      # A line without the first *byte* bytes of its plain text, styles kept.
      def from(line, byte)
        return shown(line) if byte.zero?

        case line
        when RatatuiRuby::Text::Line
          spans = line.spans.map do |span|
            start = byte
            byte = [byte - plain(span).bytesize, 0].max
            from(span, start)
          end
          line.with(spans: spans)
        when RatatuiRuby::Text::Span then line.with(content: plain(line).byteslice(byte..).to_s)
        else plain(line).byteslice(byte..).to_s
        end
      end

      # Cached; the cache holds a copy of the content, so a String edited in
      # place is seen, also as an Array element: those lines come from the
      # copy, so the rows cache sees the change too.
      def lines
        source = content.respond_to?(:render) ? content.render.to_s : content
        return @lines if @lines && source == @source

        @source = source.dup
        known, @ansi = @ansi, nil # a content without ANSI keeps no converted line of the one before
        @lines = case source
        when Array
          @source.map! { |line| line.is_a?(String) ? line.dup : line }
          escapes = false
          raws = @source.flat_map do |line|
            next [line] unless line.is_a?(String)

            # include? raises on UTF-16, so it is transcoded here; byte reads are left to
            # shown, which reads only the visible lines (a long log's appends stay fast).
            line = Ansi.utf8(line) unless line.encoding.ascii_compatible?
            escapes ||= line.include?("\e")
            line.include?("\n") ? line.lines(chomp: true) : [line]
          end
          escapes ? ansi(raws, known, all: false) : raws
        when *STYLED then [source]
        else
          text = source.to_s
          text = Ansi.utf8(text) unless text.encoding.ascii_compatible? # include? raises on UTF-16
          raws = text.lines(chomp: true)
          text.include?("\e") ? ansi(raws, known) : raws
        end
      end

      # Styled Lines of ANSI text. SGR state carries across lines, like a
      # terminal: each line converts once per incoming state, so a growing log
      # converts only its new lines. The lines of an Array (all: false) convert
      # only where they must, a String with an escape or under a color left
      # open: the other Strings stay Strings, read by shown when in view, and
      # Lines, Spans and other objects stay as they are, the state past them.
      def ansi(raws, known, all: true)
        known ||= {}
        @ansi = {}
        blank = state = Ansi.blank_state
        raws.map do |raw|
          convert = all || (raw.is_a?(String) && (state != blank || raw.include?("\e")))
          next raw unless convert

          # Read as UTF-8 first: Ansi.line's split raises on stray bytes, and the same
          # bytes in another encoding (a log read again as bytes) find their line.
          # ASCII lines stay as they are: they are equal, and draw, in any encoding.
          raw = Ansi.utf8(raw) unless raw.ascii_only?
          key = [raw, state]
          line, state = @ansi[key] ||= known[key] || ansi_line(raw, state)
          line
        end
      end

      # Ansi.line moves the state it gets: the incoming one stays a cache key.
      def ansi_line(raw, state)
        state = state.dup
        [Ansi.line(raw, state), state]
      end

      # ratatui drops "\t" from cells: String lines get spaces to the next
      # 8-column stop.
      def shown(line)
        case line
        when *STYLED then line
        else
          text = Ansi.utf8(line.to_s)
          text.include?("\t") ? Ansi.expand_tabs(text, 0).first : text
        end
      end

      # The text of a line as ratatui lays it out, for measuring and cutting:
      # it draws no control character, but Text.width counts a column for each.
      def plain(line) = visible(raw(line))

      def visible(text) = text.match?(/[[:cntrl:]]/) ? text.gsub(/[[:cntrl:]]/, "") : text

      def raw(line)
        case line
        when RatatuiRuby::Text::Line then line.spans.map { |span| Ansi.utf8(span.content.to_s) }.join
        when RatatuiRuby::Text::Span then Ansi.utf8(line.content.to_s)
        else shown(line)
        end
      end
    end
  end
end
