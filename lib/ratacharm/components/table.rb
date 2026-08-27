# frozen_string_literal: true

module Ratacharm
  module Components
    # Selectable table on ratatui's stateful Table widget — List's twin for
    # rows of cells. Declare in a `slot` so TableState survives events; refresh
    # data with `rows=`.
    #
    # handle_key: up/k / down/j move, enter → Result.selected(row).
    # handle_mouse: pane-local click selects the clicked row (offset- and
    # header-aware).
    class Table < Component
      def initialize(rows:, header: nil, widths: nil, **assigns)
        super(**assigns)
        @rows = rows
        @header = header
        @widths = widths
        @state = RatatuiRuby::TableState.new(rows.empty? ? nil : 0)
      end

      attr_reader :rows, :state

      def rows=(rows)
        @rows = rows
        clamp
      end

      def selected_index
        @state.selected
      end

      def selected_row
        selected_index && rows[selected_index]
      end

      def handle_key(event)
        case Charming.key_of(event)
        when :up, :k then move(-1)
        when :down, :j then move(+1)
        when :enter
          return nil unless selected_row

          Result.selected(selected_row)
        end
      end

      def handle_mouse(event)
        return nil unless event.respond_to?(:click?) && event.click?

        index = @state.offset + event.y - header_rows
        return nil if index.negative? || index >= rows.length

        @state.select(index)
        Result.handled
      end

      def draw(frame, area)
        widget = {rows: rows, highlight_symbol: "> ", **focus_kwargs(:row_highlight_style)}
        widget[:header] = @header if @header
        widget[:widths] = @widths if @widths
        frame.render_stateful_widget(RatatuiRuby::Widgets::Table.new(**widget), area, @state)
      end

      private

      # The header occupies one row above the data rows.
      def header_rows
        @header ? 1 : 0
      end

      # TableState navigation is optimistic like ListState — clamp ourselves.
      def move(delta)
        return Result.handled if rows.empty?

        current = selected_index || 0
        @state.select((current + delta).clamp(0, rows.length - 1))
        Result.handled
      end

      def clamp
        return @state.select(nil) if rows.empty?

        current = selected_index
        @state.select(current.clamp(0, rows.length - 1)) if current
      end
    end
  end
end
