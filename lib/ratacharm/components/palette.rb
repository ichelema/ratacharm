# frozen_string_literal: true

module Ratacharm
  module Components
    # Command palette overlay, mirroring Charming's CommandPalette in its
    # CommandPaletteModal chrome: a query TextInput over the commands ranked by
    # Charming's FuzzyMatcher (subsequence matches, contiguous runs and word
    # starts first). Commands are {label:, value:} hashes; labels of any type
    # are shown and matched via to_s, byte reads read as UTF-8 (Ansi.utf8): the
    # command handed back is the app's own. The Shell concern builds them from
    # its `command` DSL and runs the value.
    #
    # Keys: typing, paste, left/right, backspace/delete edit the query (an edit
    # puts the highlight back on the best match); up/down/home/end move the
    # highlight; enter → Result.selected(command); escape → Result.cancelled;
    # everything else is swallowed (Result.handled) while open.
    #
    # Mouse: as an overlay it receives screen coordinates. A click on a command
    # runs it, a click on the query moves the cursor, the wheel moves the
    # highlight; every other click is swallowed.
    #
    # The list shows up to `height:` commands (default: as many as fit) and
    # scrolls to keep the highlight in view. Draw it LAST with the full screen
    # area (like Modal); pair with focus.push_scope([:palette], origin: :palette)
    # for a slot(:palette). Shell does both sides with its own slot,
    # :ratacharm_palette: that name is Shell's, never an app's.
    class Palette < Component
      WIDTH = Charming::Components::CommandPaletteModal::DEFAULT_WIDTH
      TITLE = Charming::Components::CommandPaletteModal::DEFAULT_TITLE
      HELP = Charming::Components::CommandPaletteModal::DEFAULT_HELP
      PROMPT = "> "

      def initialize(commands:, placeholder: "Search commands", height: nil, **assigns)
        super(**assigns)
        @state = RatatuiRuby::ListState.new(nil) # scroll offset of the last draw
        reset(commands: commands, placeholder: placeholder, height: height)
      end

      attr_reader :commands

      # An empty query with the highlight on the first command. commands:,
      # placeholder: and height: swap the contents (Shell's theme picker).
      def reset(commands: @commands, placeholder: @placeholder, height: @height)
        @commands = commands
        @placeholder = placeholder
        @height = height
        @input = TextInput.new(placeholder: placeholder)
        @highlight = 0
      end

      def query
        @input.value
      end

      def filtered
        return commands if query.empty?

        Charming::Components::FuzzyMatcher.filter(query, commands) { |command| Ansi.utf8(command[:label].to_s) }
      end

      def captures_text?
        true
      end

      # Reached through its pushed focus scope only.
      def focusable?
        false
      end

      def handle_key(event)
        case Charming.key_of(event)
        when :escape then Result.cancelled
        when :up then move(@highlight - 1)
        when :down then move(@highlight + 1)
        when :home then move(0)
        when :end then move(filtered.length - 1)
        when :enter then run(@highlight)
        else edit { @input.handle_key(event) }
        end
      end

      def handle_paste(event)
        edit { @input.handle_paste(event) }
      end

      def handle_mouse(event)
        return move(@highlight + ((event.button_name == :scroll_up) ? -1 : 1)) if event.scroll?
        return nil unless event.click?
        return Result.handled unless event.button_name == :left
        return @input.handle_mouse(event.with(x: event.x - @query_area.x)) if @query_area&.contains?(event.x, event.y)
        return run(@state.offset + event.y - @list_area.y) if @list_area&.contains?(event.x, event.y)

        Result.handled
      end

      def draw(frame, area)
        rows = filtered
        shown = [rows.length, 1].max # "No commands found" takes a row too
        shown = [shown, @height].min if @height
        rect = centered(area, [WIDTH, area.width].min, [shown + 4, area.height].min)
        block = RatatuiRuby::Widgets::Block.new(
          title: TITLE, borders: [:all], border_type: :rounded,
          style: theme_style(:modal), border_style: theme_style(:border), title_style: theme_style(:title)
        )
        inner = block.inner(rect)
        frame.render_widget(RatatuiRuby::Widgets::Clear.new, rect)
        frame.render_widget(block, rect)
        draw_query(frame, slice(inner, 0, 1))
        draw_rows(frame, rows, slice(inner, 1, inner.height - 2))
        frame.render_widget(muted(HELP), slice(inner, inner.height - 1, 1)) if inner.height > 1
      end

      private

      def move(index)
        @highlight = index.clamp(0, [filtered.length - 1, 0].max)
        Result.handled
      end

      def run(index)
        command = filtered[index]
        command ? Result.selected(command) : Result.handled
      end

      def edit
        before = query
        result = yield
        @highlight = 0 unless query == before
        result || Result.handled # swallow while open, like Modal
      end

      def draw_query(frame, row)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: PROMPT), row)
        prompt = RatatuiRuby::Text.width(PROMPT)
        @query_area = RatatuiRuby::Layout::Rect.new(x: row.x + prompt, y: row.y, width: [row.width - prompt, 0].max, height: row.height)
        @input.focused = focused
        @input.app_theme = theme
        @input.draw(frame, @query_area)
      end

      # Clicks map through the ListState offset ratatui leaves after this draw.
      def draw_rows(frame, rows, list)
        @list_area = list
        if rows.empty?
          frame.render_widget(muted("No commands found"), list)
        else
          @state.select(@highlight)
          frame.render_stateful_widget(
            RatatuiRuby::Widgets::List.new(
              items: rows.map { |command| Ansi.expand_row(command[:label].to_s) },
              highlight_symbol: "▸ ", highlight_style: theme_style(:selected)
            ),
            list, @state
          )
        end
      end

      def muted(text)
        RatatuiRuby::Widgets::Paragraph.new(text: text, style: theme_style(:muted, {fg: :dark_gray}))
      end

      # *count* rows of *rect* from row *top*, never past its bottom.
      def slice(rect, top, count)
        RatatuiRuby::Layout::Rect.new(x: rect.x, y: rect.y + top, width: rect.width, height: count.clamp(0, [rect.height - top, 0].max))
      end

      def centered(area, width, height)
        RatatuiRuby::Layout::Rect.new(
          x: area.x + (area.width - width) / 2,
          y: area.y + (area.height - height) / 2,
          width: width, height: height
        )
      end
    end
  end
end
