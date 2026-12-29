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
    # in Charming), page_up/page_down move by the visible rows (by fewer when
    # rows of mixed heights would go by unseen), home/end jump, enter →
    # Result.selected(row).
    # handle_mouse: a click on a row selects it (offset- and header-aware), a
    # click on the header's label line toggles the sort of the column under
    # it, the wheel moves the selection.
    #
    # Sorting follows Charming's Table: `sort_by!(column, direction: :asc)` and
    # `toggle_sort(column)` take a header label or a 0-based index, compare
    # numeric-looking cells as numbers and mark the header with ▲/▼. Styled
    # cells and labels (Span, Line, Cell, Paragraph) count as their text. `rows=`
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
        when :page_up then page(-1)
        when :page_down then page(+1)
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
        @columns = split_columns
        rewind
        drawn = rows.map { |row| row.is_a?(RatatuiRuby::Widgets::Row) ? row : cells(row).map { |cell| Ansi.utf8(cell) } }
        index = [selected_index, drawn.length - 1].min if selected_index && drawn.any?
        drawn[index] = trim(drawn[index]) if index
        widget = {
          rows: drawn,
          widths: @columns.map(&:width), highlight_symbol: HIGHLIGHT_SYMBOL, **selection_kwargs(:row_highlight_style)
        }
        widget[:header] = drawn_header if @header
        table = RatatuiRuby::Widgets::Table.new(**widget)
        offset = @state.offset
        frame.render_stateful_widget(table, area, @state)
        frame.render_stateful_widget(table, area, @state) if rows_left_out?(offset)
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

        row_height(row) + row.top_margin.to_i + row.bottom_margin.to_i
      end

      # The same without the margins.
      def row_height(row) = (row.height if row.is_a?(RatatuiRuby::Widgets::Row)) || 1

      # The selected row without the lines of its bottom margin that never fit
      # the pane: ratatui counts them when it scrolls down to it, and goes past a
      # row that fits without them.
      def trim(row)
        return row unless row.is_a?(RatatuiRuby::Widgets::Row)

        spare = body_height - row_height(row) - row.top_margin.to_i
        (0...row.bottom_margin.to_i).cover?(spare) ? row.with(bottom_margin: spare) : row
      end

      def lines(range) = rows[range].sum { |row| line_count(row) }

      def header_lines
        @header ? line_count(@header) : 0
      end

      # The lines left to the rows at the last draw (none before the first).
      def body_height = (@area&.height || 0) - header_lines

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
        top = @header.is_a?(RatatuiRuby::Widgets::Row) ? @header.top_margin.to_i : 0
        column = (top...top + row_height(@header)).cover?(y) && column_at(x)
        return nil unless column

        toggle_sort(column)
        Result.handled
      end

      # Column drawn under pane-local x (widths may outnumber the columns).
      def column_at(x) = @columns&.first(column_count)&.index { |column| column.contains?(x, 0) }

      # The columns as ratatui's Table splits its area: the highlight column when
      # a row is selected, then the widths (default: equal Lengths) with 1-cell
      # gaps. draw hands them to ratatui as Lengths that fit, for header_click:
      # over widths that do not, ratatui may split the same area in another way
      # on each run. Layout.split has no spacing argument, and gaps given as
      # segments shrink with the others: they come out of the area first.
      def split_columns
        widths = @widths.to_a
        if widths.empty?
          count = column_count # walks every row
          widths = Array.new(count, @area.width / [count, 1].max)
        end
        left = (selected_index && rows.any?) ? [RatatuiRuby::Text.width(HIGHLIGHT_SYMBOL), @area.width].min : 0
        whole = @area.width - left
        room = [whole - widths.length + 1, 0].max
        area = RatatuiRuby::Layout::Rect.new(x: left, width: room, height: 1)
        columns = RatatuiRuby::Layout::Layout.split(area, direction: :horizontal, constraints: shares(widths, whole, room))
        # Layout.split drops a width it cannot read (negative, nil, a Float).
        raise ArgumentError, "invalid widths: #{widths.inspect}" unless columns.length == widths.length

        columns.each_with_index.map { |column, gaps| column.with(x: column.x + gaps) }
      end

      # The widths as constraints on *room*, the area without its gaps, where a
      # Percentage or a Ratio stays a share of the *whole* area. ratatui keeps a
      # Percentage before a Ratio: beside one it is a Length (the cells rounded
      # off go to the next Percentage), and the Ratios get nothing where the
      # other widths alone do not fit.
      def shares(widths, whole, room)
        constraint = RatatuiRuby::Layout::Constraint
        ratios = widths.any? { |width| width in {type: :ratio} }
        full = ratios && firm(widths, whole) > room
        percent = 0
        widths.map do |width|
          case width
          in Integer then constraint.length(width)
          in {type: :percentage, value: 0.. => value} if ratios && !full
            start = (percent * whole).fdiv(100).round
            percent += value
            constraint.length((percent * whole).fdiv(100).round - start)
          in {type: :percentage, value: 0.. => value} then constraint.ratio(value * whole, 100 * room)
          in {type: :ratio, value: [0.., 0..]} if full then constraint.length(0)
          in {type: :ratio, value: [0.. => part, 0.. => total]}
            terms = [part * whole, total * room]
            constraint.ratio(*terms.map { |term| term / (terms.max / (2**32 - 1) + 1) }) # ratatui reads 32 bits
          else width # a negative share too, for Layout.split to drop
          end
        end
      end

      # The cells ratatui gives to the widths before a Ratio gets any.
      def firm(widths, whole)
        widths.sum do |width|
          case width
          in Integer then width
          in {type: :length | :min, value:} then value
          in {type: :percentage, value:} then (value * whole).fdiv(100)
          else 0
          end
        end
      end

      # ratatui's column count: the widest of the header and the rows.
      def column_count
        [@header, *rows].compact.map { |row| cells(row).length }.max || 0
      end

      def column_index(column)
        return column if column.is_a?(Integer) && column.between?(0, column_count - 1)

        labels = cells(@header).map { |label| Ansi.plain(label) }
        labels.index(Ansi.plain(column)) || raise(ArgumentError, "unknown column: #{column.inspect} (columns: #{labels.join(", ")})")
      end

      def sort_rows
        sorted = @rows.sort_by { |row| sort_key(row) }
        @rows = (@sort_direction == :desc) ? sorted.reverse : sorted
      end

      # [0, number] for numeric-looking cells, [1, text] otherwise, so mixed columns still sort.
      def sort_key(row)
        cell = Ansi.plain(cells(row)[@sort_column])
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

      # A page moves the selection by the rows drawn whole, or by fewer when the
      # rows drawn after it would leave a gap to these: with rows of mixed heights
      # the ones in the gap would go by unseen.
      def page(step)
        return Result.handled if rows.empty?

        index = (selected_index || 0).clamp(0, rows.length - 1)
        first, stop = window(@state.offset, index)
        target = (index + step * [stop - first, 1].max).clamp(0, rows.length - 1)
        target -= step until (target - index).abs <= 1 || window(first, target).then { |top, bottom| top <= stop && bottom >= first }
        clamp(target)
        Result.handled
      end

      # The rows a draw shows whole with row *index* selected, scrolled at
      # *offset*: the first one, and the one after the last. As ratatui counts
      # them (Table::visible_rows), after rewind: it scrolls down to the selected
      # row when its lines, margins aside, do not fit below the rows above it.
      def window(offset, index)
        first = short?(offset) ? 0 : [offset, index].min
        first = top_for(index) if lines(first...index) + row_height(rows[index]) > body_height
        count = whole_rows(first)
        count = [count, 1].min if first > index # one row past a selected one taller than the pane
        [first, first + count]
      end

      # The first row of the window that ends with row *index*; the row after it
      # when not even row *index* fits.
      def top_for(index)
        room = body_height - line_count(trim(rows[index]))
        return index + 1 if room.negative?

        first = index
        first -= 1 while first.positive? && (room -= line_count(rows[first - 1])) >= 0
        first
      end

      # How many rows from *first* on fit whole (the last one's bottom margin may be cut).
      def whole_rows(first)
        room = body_height
        rows.drop(first).take_while do |row|
          room -= line_count(row)
          room + (row.is_a?(RatatuiRuby::Widgets::Row) ? row.bottom_margin.to_i : 0) >= 0
        end.size
      end

      # Under a row it scrolled down to, ratatui adds a single row, even with room
      # for more: drawn again from there, the table shows them all. Not when it
      # scrolled past the selected row: the second draw would start from that one,
      # over the first.
      def rows_left_out?(offset)
        first = @state.offset
        first > offset && first <= selected_index && rows.length > selected_index + 2 && lines(first..selected_index + 1) < body_height
      end

      # Whether the rows from *offset* on no longer fill the pane.
      def short?(offset)
        room = body_height
        offset.positive? && room.positive? && rows.drop(offset).all? { |row| (room -= line_count(row)).positive? }
      end

      # ratatui keeps an offset the rows no longer fill (they shrank, the pane
      # grew), hiding rows above blank lines: select(nil) zeroes it and ratatui
      # scrolls back just enough to show the selection.
      def rewind
        return unless short?(@state.offset)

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
