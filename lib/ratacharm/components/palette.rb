# frozen_string_literal: true

module Ratacharm
  module Components
    # Command palette overlay: type to filter, up/down move, enter runs
    # (→ Result.selected(command)), escape cancels; everything else is
    # swallowed while open. Commands are {label:, value:} hashes — the Shell
    # concern builds them from its `command` DSL and runs the value.
    #
    # Draw it LAST with the full screen area (like Modal); pair with
    # focus.push_scope([:palette], origin: :palette) — Shell does both sides.
    #
    # ponytail: keyboard-first like Charming's palette — no mouse targets, no
    # list scrolling; add them if palettes ever outgrow the box.
    class Palette < Component
      WIDTH = 44

      def initialize(commands:, **assigns)
        super(**assigns)
        @commands = commands
        reset
      end

      attr_reader :commands, :query

      def reset
        @query = +""
        @highlight = 0
      end

      def filtered
        return commands if query.empty?

        commands.select { |command| command[:label].downcase.include?(query.downcase) }
      end

      def captures_text?
        true
      end

      def handle_key(event)
        if character_event?(event)
          @query << event.char
          @highlight = 0
          return Result.handled
        end

        case Charming.key_of(event)
        when :backspace
          @query.chop!
          @highlight = 0
          Result.handled
        when :up, :k then move(-1)
        when :down, :j then move(+1)
        when :enter
          command = filtered[@highlight]
          command ? Result.selected(command) : Result.handled
        when :escape then Result.cancelled
        else Result.handled # swallow while open, like Modal
        end
      end

      def draw(frame, area)
        rows = filtered
        height = (rows.length + 3).clamp(5, area.height)
        rect = centered(area, [WIDTH, area.width].min, height)
        frame.render_widget(RatatuiRuby::Widgets::Clear.new, rect)
        frame.render_widget(
          RatatuiRuby::Widgets::Paragraph.new(
            text: body_text(rows),
            block: RatatuiRuby::Widgets::Block.new(
              title: "Commands", borders: :all, border_type: :rounded
            )
          ),
          rect
        )
      end

      private

      def body_text(rows)
        lines = ["> #{query}"]
        rows.each_with_index do |command, index|
          marker = (index == @highlight) ? "▸ " : "  "
          lines << "#{marker}#{command[:label]}"
        end
        lines << "  (no match)" if rows.empty?
        lines.join("\n")
      end

      def character_event?(event)
        event.respond_to?(:char) && event.char && event.char.length == 1 &&
          !event.char.match?(/[[:cntrl:]]/)
      end

      def move(delta)
        return Result.handled if filtered.empty?

        @highlight = (@highlight + delta).clamp(0, filtered.length - 1)
        Result.handled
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
