# frozen_string_literal: true

module Ratacharm
  module Components
    # Selectable table on ratatui's stateful Table widget — List's twin for
    # rows of cells. Declare in a `slot` so TableState survives events; refresh
    # data with `rows=`. Rows are Arrays of cells, Hashes (their values) or
    # Strings (one cell), as in Charming's Table, or ratatui Rows (any height);
    # `selected_row` returns the row as given.
    #
    # handle_key: up/k / down/j move (`keymap: nil` turns the letters off, as
    # in Charming), page_up/page_down move by the visible rows, home/end jump,
    # enter → Result.selected(row).
    # handle_mouse: a click on a row selects it (offset- and header-aware), a
    # click on the header's label line toggles the sort of the column under
    # it, the wheel moves the selection.
    #
    # Sorting follows Charming's Table: `sort_by!(column, direction: :asc)` and
    # `toggle_sort(column)` take a header label or a 0-based index, compare
    # numeric-looking cells as numbers and mark the header with ▲/▼. `rows=`
    # keeps the active sort; the selection keeps its index.
    #
    #   slot(:files) { Ratacharm::Components::Table.new(rows: [], header: ["name", "size"]) }
    #   on_select :files, :open
    class Table < Component
      HIGHLIGHT_SYMBOL = "> "
      VIM_KEYS = {k: :up, j: :down}.freeze

      def initialize(rows: [], header: nil, widths: nil, selected_index: 0, keymap: :vim, **assigns)
        super(**assigns)
        @rows = rows
        @header = header
        @widths = widths
        @keymap = keymap
        @state = RatatuiRuby::TableState.new(nil)
        clamp(selected_index.to_i)
      end

      attr_reader :rows, :state

      def rows=(rows)
        @rows = rows
        sort_rows if @sort_column
        clamp(selected_index || 0) # rows arrived after an empty start: select the first
      end

      def selected_index
        @state.selected
      end

      def selected_row
        selected_index && rows[selected_index]
      end

      def sort_by!(column, direction: :asc)
        @sort_column = column_index(column)
        @sort_direction = direction
        sort_rows
        self
      end

      # Same column again flips the direction; another column sorts ascending.
      def toggle_sort(column)
        flipping = @sort_column == column_index(column) && @sort_direction == :asc
        sort_by!(column, direction: flipping ? :desc : :asc)
      end

      def handle_key(event)
        key = Charming.key_of(event)
        key = VIM_KEYS.fetch(key, key) if @keymap == :vim
        case key
        when :up then move(-1)
        when :down then move(+1)
        when :page_up then move(-page)
        when :page_down then move(+page)
        when :home then move(-rows.length)
        when :end then move(+rows.length)
        when :enter
          return nil unless selected_row

          Result.selected(selected_row)
        end
      end

      def handle_mouse(event)
        return move((event.button_name == :scroll_up) ? -1 : +1) if event.respond_to?(:scroll?) && event.scroll?
        return nil unless event.respond_to?(:click?) && event.click?
        return header_click(event.x, event.y) if event.y < header_lines

        index = row_at(event.y - header_lines)
        return nil unless index

        @state.select(index)
        Result.handled
      end

      def draw(frame, area)
        @area = area
        rewind(area.height - header_lines)
        widget = {
          rows: rows.map { |row| row.is_a?(RatatuiRuby::Widgets::Row) ? row : cells(row).map { |cell| Ansi.utf8(cell) } },
          highlight_symbol: HIGHLIGHT_SYMBOL, **selection_kwargs(:row_highlight_style)
        }
        widget[:header] = drawn_header if @header
        widget[:widths] = @widths if @widths
        frame.render_stateful_widget(RatatuiRuby::Widgets::Table.new(**widget), area, @state)
      end

      private

      # Cells of a row or of the header, as Charming's Table reads them.
      def cells(row)
        case row
        when Hash then row.values
        when RatatuiRuby::Widgets::Row then row.cells
        else Array(row)
        end
      end

      # Lines a row takes: ratatui Rows can be taller and have margins.
      def line_count(row)
        return 1 unless row.is_a?(RatatuiRuby::Widgets::Row)

        (row.height || 1) + row.top_margin.to_i + row.bottom_margin.to_i
      end

      def header_lines
        @header ? line_count(@header) : 0
      end

      # Walks the drawn rows from the scroll offset to the one covering line y.
      def row_at(y)
        (@state.offset...rows.length).each do |index|
          y -= line_count(rows[index])
          return index if y.negative?
        end
        nil
      end

      # Only the label lines sort: a header Row's margins are blank.
      def header_click(x, y)
        top, height = @header.is_a?(RatatuiRuby::Widgets::Row) ? [@header.top_margin.to_i, @header.height || 1] : [0, 1]
        column = @area && (top...top + height).cover?(y) && column_at(x)
        return nil unless column

        toggle_sort(column)
        Result.handled
      end

      # Column under pane-local x, split as ratatui's Table splits it: the
      # highlight column when a row is selected, then the widths (default:
      # equal Lengths) with 1-cell gaps. Layout.split has no spacing argument,
      # so the gaps go in as Length(1) segments.
      # ponytail: Percentage widths that overflow a pane a few cells wide split differently, so a header click there can miss its column; read ratatui's column rects if RatatuiRuby exposes them.
      def column_at(x)
        count = column_count
        width = [@area.width, 0].max
        gap = RatatuiRuby::Layout::Constraint.length(1)
        constraints = (@widths || Array.new(count, width / [count, 1].max)).flat_map do |constraint|
          [constraint.is_a?(Integer) ? RatatuiRuby::Layout::Constraint.length(constraint) : constraint, gap]
        end
        selection = selected_index ? RatatuiRuby::Text.width(HIGHLIGHT_SYMBOL) : 0
        area = RatatuiRuby::Layout::Rect.new(x: [selection, width].min, width: [width - selection, 0].max, height: 1)
        columns = RatatuiRuby::Layout::Layout.split(area, direction: :horizontal, constraints: constraints[0...-1]).each_slice(2)
        columns.first(count).index { |column, _gap| column.contains?(x, 0) }
      end

      # ratatui's column count: the widest of the header and the rows.
      def column_count
        [@header, *rows].compact.map { |row| cells(row).length }.max || 0
      end

      def column_index(column)
        return column if column.is_a?(Integer) && column.between?(0, column_count - 1)

        labels = cells(@header).map { |label| Ansi.utf8(label.to_s) }
        labels.index(Ansi.utf8(column.to_s)) || raise(ArgumentError, "unknown column: #{column.inspect} (columns: #{labels.join(", ")})")
      end

      def sort_rows
        sorted = @rows.sort_by { |row| sort_key(row) }
        @rows = (@sort_direction == :desc) ? sorted.reverse : sorted
      end

      # [0, number] for numeric-looking cells, [1, text] otherwise, so mixed columns still sort.
      # ponytail: styled cells (Span, Line, Cell) sort by their inspect text; read their content if styled tables need sorting.
      def sort_key(row)
        cell = Ansi.utf8(cells(row)[@sort_column].to_s)
        cell.match?(/\A-?\d+(\.\d+)?\z/) ? [0, cell.to_f] : [1, cell]
      end

      # The header as drawn: the sorted column's label gets ▲ (ascending) or ▼.
      # Styled labels (ratatui's Data objects) stay as they are.
      def drawn_header
        marker = (@sort_direction == :desc) ? "▼" : "▲"
        labels = cells(@header).each_with_index.map do |label, index|
          label = Ansi.utf8(label)
          (index == @sort_column && !label.is_a?(Data)) ? "#{label} #{marker}" : label
        end
        @header.is_a?(RatatuiRuby::Widgets::Row) ? @header.with(cells: labels) : labels
      end

      # Rows per page: those drawn whole under the header at the last draw,
      # from the scroll offset (the last one's bottom margin may be cut).
      # ponytail: with rows of mixed heights page_down can still pass over a row ratatui cannot fit beside the new selection; mirror ratatui's window math if such tables need exact paging.
      def page
        room = (@area&.height || 0) - header_lines
        whole = rows.drop(@state.offset).take_while do |row|
          room -= line_count(row)
          room + (row.is_a?(RatatuiRuby::Widgets::Row) ? row.bottom_margin.to_i : 0) >= 0
        end
        [whole.size, 1].max
      end

      # ratatui keeps an offset the rows no longer fill (they shrank, the pane
      # grew), hiding rows above blank lines: select(nil) zeroes it and ratatui
      # scrolls back just enough to show the selection.
      def rewind(height)
        offset = @state.offset
        return if offset.zero? || rows.drop(offset).sum { |row| line_count(row) } >= height

        index = selected_index
        @state.select(nil)
        @state.select(index)
      end

      # TableState navigation is optimistic like ListState — clamp ourselves.
      def move(delta)
        return Result.handled if rows.empty?

        clamp((selected_index || 0) + delta)
        Result.handled
      end

      def clamp(index)
        @state.select(rows.empty? ? nil : index.clamp(0, rows.length - 1))
      end
    end
  end
end
