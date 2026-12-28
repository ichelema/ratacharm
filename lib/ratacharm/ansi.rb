# frozen_string_literal: true

module Ratacharm
  # Converts ANSI-styled strings — what Charming's string views, components, error
  # screen and welcome screen produce — into ratatui text: one Text::Line per line,
  # SGR runs as styled Text::Spans. Every other escape (cursor moves, OSC titles,
  # hyperlinks) is dropped: ratatui owns the cells.
  module Ansi
    SGR_SPLIT = /(\e\[[0-9;:]*m)/
    # OSC (…BEL or …ST); DCS, APC, PM and SOS strings up to their ST, payload
    # included; any CSI (in strip the SGRs too); nF escapes (ESC ( B); two-byte
    # escapes (ESC 7, ESC c). The strings come before the two-byte escapes, which
    # take only the introducer of a string without ST: the rest of the line stays.
    OTHER_ESCAPES = /\e\][^\a\e]*(?:\a|\e\\)|\e[P_^X][^\e]*\e\\|\e\[[0-?]*[ -\/]*[@-~]|\e[ -\/]+[0-~]|\e[0-Z\\-~]/
    BASIC = %i[black red green yellow blue magenta cyan gray].freeze
    BRIGHT = %i[dark_gray light_red light_green light_yellow light_blue light_magenta light_cyan white].freeze
    MODIFIERS = {
      1 => :bold, 2 => :dim, 3 => :italic, 4 => :underlined, 5 => :slow_blink,
      6 => :rapid_blink, 7 => :reversed, 8 => :hidden, 9 => :crossed_out
    }.freeze
    RESETS = {
      21 => %i[bold], 22 => %i[bold dim], 23 => %i[italic], 24 => %i[underlined],
      25 => %i[slow_blink rapid_blink], 27 => %i[reversed], 28 => %i[hidden], 29 => %i[crossed_out]
    }.freeze
    EXTENDED = {38 => :fg, 48 => :bg, 58 => :underline_color}.freeze

    module_function

    # Array of Text::Line, ready for any widget's text: parameter. SGR state carries
    # across newlines, like a terminal.
    def text(string)
      state = blank_state
      lines = utf8(string.to_s).split("\n", -1)
      (lines.empty? ? [""] : lines).map { |line| line(line, state) }
    end

    # ratatui draws nothing for BINARY text and split raises on stray bytes:
    # byte reads (File.binread and HTTP bodies are BINARY, File.read in a C
    # locale is US-ASCII) read as UTF-8, U+FFFD where they are not. Text in
    # any other encoding (ISO-8859-1, Windows-1252, Shift_JIS, UTF-16) is
    # transcoded, U+FFFD for what has no Unicode mapping. Anything but a
    # String (nil, ratatui Lines and Spans) comes back as is.
    def utf8(string)
      return string unless string.is_a?(String)

      string = String.new(string, encoding: Encoding::UTF_8) if string.encoding == Encoding::BINARY || string.encoding == Encoding::US_ASCII
      string = transcode(string) unless string.encoding == Encoding::UTF_8
      string.valid_encoding? ? string : string.scrub
    end

    # *value* as the text of a ratatui Paragraph, which raises TypeError on a
    # Symbol or a number and skips them inside an Array: a ratatui Line or Span
    # stays as it is, anything else is its to_s, read by utf8, with its tabs
    # expanded. An Array is one line per element, without the nils.
    def paragraph_text(value)
      return value if styled?(value)
      return expand_rows(value.to_s) unless value.is_a?(Array)

      value.compact.map { |element| styled?(element) ? element : expand_row(element.to_s) }
    end

    def styled?(value) = value.is_a?(RatatuiRuby::Text::Line) || value.is_a?(RatatuiRuby::Text::Span)

    # Ruby has no table to UTF-8 from a few encodings (Windows-1258, EUC-TW,
    # MacJapanese…): their ASCII stays, every other character is U+FFFD. UTF-7
    # and ISO-2022-JP-2 are 7-bit: their text stays in its encoded form.
    def transcode(string)
      string.encode(Encoding::UTF_8, invalid: :replace, undef: :replace)
    rescue Encoding::ConverterNotFoundError
      string.each_char.map { |char| char.b.ascii_only? ? char.b : "\u{FFFD}" }.join.force_encoding(Encoding::UTF_8)
    end

    # The ratatui Style a Charming UI::Style paints on its content — read back from its
    # own render, so theme tokens resolve exactly as Charming emits them (nil when it
    # paints nothing). Borders and padding render extra rows: search them all.
    def style(charming_style)
      text(charming_style.render("x")).flat_map(&:spans).find { |span| span.content.include?("x") }&.style
    end

    # Plain text with every escape removed (for widths and hit-testing). One
    # pass over the text as it is: a pass for the SGRs first left an escape cut
    # off before one next to the text after it, and took that text with it.
    def strip(string)
      string.to_s.gsub(OTHER_ESCAPES, "")
    end

    def line(string, state)
      column = 0 if string.include?("\t")
      pieces = string.split(SGR_SPLIT).each_slice(2).map { |chunk, sgr| [chunk.gsub(OTHER_ESCAPES, "").delete("\r"), sgr] }
      whole_graphemes(pieces) unless string.ascii_only?
      spans = pieces.filter_map do |content, sgr|
        content, column = expand_tabs(content, column) if column
        span = RatatuiRuby::Text::Span.new(content: content, style: style_of(state)) unless content.empty?
        apply(sgr[2..-2], state) if sgr
        span
      end
      RatatuiRuby::Text::Line.new(spans: spans)
    end

    # A grapheme an SGR cuts ("e", SGR, U+0301) goes whole to the piece it starts
    # in, so it takes the style it starts with, as a terminal keeps a mark in the
    # cell of its letter: ratatui drops what a span starts with when it has no
    # width, and a tab stop needs the width of the whole grapheme. The graphemes
    # are those of the line's whole text: where one ends depends on what comes
    # before it (a third regional indicator starts a new flag). Offsets in bytes.
    def whole_graphemes(pieces)
      text = pieces.map(&:first).join
      starts = pieces.each_with_object([0]) { |(content, _), all| all << all.last + content.bytesize }
      # Two ASCII characters never share a grapheme: most lines stop here.
      return if starts[1...-1].all? { |at| at.zero? || at == text.bytesize || (text.getbyte(at - 1) < 128 && text.getbyte(at) < 128) }

      from = 0
      index = 1
      text.each_grapheme_cluster do |grapheme|
        to = from + grapheme.bytesize
        while starts[index] < to # the last start is the end of the text: never moved
          starts[index] = to if starts[index] > from
          index += 1
        end
        from = to
      end
      pieces.each_with_index { |piece, i| piece[0] = text.byteslice(starts[i]...starts[i + 1]) }
    end

    # ratatui drops "\t": each one becomes spaces up to the next 8-column stop,
    # like a terminal. Returns the content and the display column after it.
    def expand_tabs(content, column)
      parts = content.split(/(\t)/).map do |part|
        if part == "\t"
          part = " " * (8 - column % 8)
          column += part.length
        else
          column += width(part)
        end
        part
      end
      [parts.join, column]
    end

    # *text* for a place where ratatui draws one row (a title, a List row, a tab
    # of Tabs): a String, read by utf8, a Line or a Span with its tabs expanded.
    # A "\n" starts no new row there, so the column goes on after it, as it does
    # from a span of a Line to the next. Anything else comes back as is, and so
    # does a text without tabs: a list draws every row again on every frame. A
    # Line without spans (nil) gets an empty list of them.
    def expand_row(text)
      case text
      when String
        text = utf8(text)
        text.include?("\t") ? expand_tabs(text, 0).first : text
      when RatatuiRuby::Text::Span then expand_spans([text]).first
      when RatatuiRuby::Text::Line
        spans = expand_spans(text.spans || [])
        spans.equal?(text.spans) ? text : text.with(spans: spans)
      else text
      end
    end

    # A String for a place where ratatui draws a row per line (a Paragraph, a
    # Table cell), read by utf8: the tab stops start again on every line.
    def expand_rows(string)
      string = utf8(string)
      string.include?("\t") ? string.split("\n", -1).map { |line| expand_tabs(line, 0).first }.join("\n") : string
    end

    # *string* (any object: its to_s) as the one Line of a place where ratatui
    # draws one row, a label: in its ANSI colors, with its tabs expanded.
    def row(string) = line(utf8(string.to_s), blank_state)

    # The text of a Line of row or text as ratatui draws it, without its colors.
    def content(line) = visible(line.spans.map(&:content).join)

    # The text of a *label* without its styles, to compare it with other text:
    # what the spans of a Line, a Span, a ListItem or a Table cell (Cell,
    # Paragraph, a Style: an empty one) hold, or the to_s of anything else,
    # read by utf8.
    def plain(label)
      case label
      when RatatuiRuby::Text::Line then (label.spans || []).map { |span| span_text(span) }.join
      when RatatuiRuby::Widgets::ListItem, RatatuiRuby::Widgets::Cell then plain(label.content)
      when RatatuiRuby::Widgets::Paragraph then plain(label.text)
      when RatatuiRuby::Style::Style then ""
      else span_text(label)
      end
    end

    # The spans of a Line (ratatui takes Strings among them) with their tabs expanded.
    def expand_spans(spans)
      contents = spans.map { |span| span_text(span) }
      return spans unless contents.any? { |content| content.include?("\t") }

      column = 0
      spans.zip(contents).map do |span, content|
        content, column = expand_tabs(content, column)
        span.is_a?(RatatuiRuby::Text::Span) ? span.with(content: content) : content
      end
    end

    def span_text(span) = utf8((span.is_a?(RatatuiRuby::Text::Span) ? span.content : span).to_s)

    # The columns ratatui draws *text* on.
    def width(text) = RatatuiRuby::Text.width(visible(text))

    # The text without its control characters: Text.width counts a column for
    # each one, but ratatui draws none. Copied only when it has one, as a
    # Viewport measures every line of a log at each key.
    def visible(text) = text.match?(/[[:cntrl:]]/) ? text.gsub(/[[:cntrl:]]/, "") : text

    def blank_state = {fg: nil, bg: nil, underline_color: nil, modifiers: []}

    def style_of(state)
      return nil if state[:fg].nil? && state[:bg].nil? && state[:underline_color].nil? && state[:modifiers].empty?

      RatatuiRuby::Style::Style.new(fg: state[:fg], bg: state[:bg], underline_color: state[:underline_color], modifiers: state[:modifiers].dup)
    end

    # Applies one SGR parameter list ("1;38;5;202") to the running state.
    def apply(params, state)
      sgr_lists(params).each do |codes|
        index = 0
        while index < codes.length
          index += apply_code(codes, index, state)
        end
      end
    end

    # An SGR parameter list as lists of codes, each to apply by itself. An empty
    # parameter is 0 (ECMA-48), also the last one: "1;" is bold, then reset. A
    # parameter with sub-parameters ("4:3") is a list of its own: a 38 cut off
    # before it does not take it for its color. Slicing is slow for a long log
    # with SGRs on every line, and most have no ":".
    def sgr_lists(params)
      return [[0]] if params.empty?

      list = params.split(";", -1)
      return [list.map(&:to_i)] unless params.include?(":")

      lists = list.slice_when { |before, after| before.include?(":") || after.include?(":") }
      lists.map { |group| group.first.include?(":") ? colon_codes(group.first) : group.map(&:to_i) }.reject(&:empty?)
    end

    # The codes a parameter with ":" sub-parameters (ITU T.416) stands for: every
    # underline style is the one ratatui has, and a truecolor has a color space
    # before its components when it has more than three values. No codes for a
    # group with another meaning.
    def colon_codes(param)
      code, kind, *values = param.split(":", -1).map(&:to_i)
      case [code, kind]
      in [4, 0] then [24]
      in [4, _] then [4]
      in [38 | 48 | 58, 5] then [code, 5, values.first.to_i]
      in [38 | 48 | 58, 2]
        values.shift if values.length > 3
        [code, 2, *Array.new(3) { |index| values[index].to_i }]
      else []
      end
    end

    # Applies the code at *index*; returns how many parameters it consumed.
    def apply_code(codes, index, state)
      code = codes[index]
      case code
      when 0 then state.replace(blank_state)
      when 1..9 then state[:modifiers] |= [MODIFIERS[code]]
      when 21..29 then state[:modifiers] -= RESETS.fetch(code, [])
      when 30..37 then state[:fg] = BASIC[code - 30]
      when 39 then state[:fg] = nil
      when 40..47 then state[:bg] = BASIC[code - 40]
      when 49 then state[:bg] = nil
      when 90..97 then state[:fg] = BRIGHT[code - 90]
      when 100..107 then state[:bg] = BRIGHT[code - 100]
      when 59 then state[:underline_color] = nil
      when 38, 48, 58
        color, consumed = extended_color(codes, index)
        state[EXTENDED[code]] = color if color
        return consumed
      end
      1
    end

    # 38;5;n (indexed) or 38;2;r;g;b (truecolor) → [color, parameters consumed];
    # the same for 48 and 58. A truecolor component cut off by the end of the
    # sequence is 0. An unknown color-space selector is consumed with the
    # 38/48/58 and ignored: nil, and the color in use stays.
    def extended_color(codes, index)
      case codes[index + 1]
      when 5 then [codes[index + 2].to_i.clamp(0, 255).to_s, 3]
      when 2 then [format("#%02x%02x%02x", *Array.new(3) { |i| codes[index + 2 + i].to_i.clamp(0, 255) }), 5]
      when nil then [nil, 1]
      else [nil, 2]
      end
    end
  end
end
