# frozen_string_literal: true

module Ratacharm
  module Components
    # Collapsible tree drawn as a flattened List (ratatui has no Tree widget).
    # Nodes are hashes: {label: "x", children: [...], value: anything} — only
    # :label is required. Selection/scroll live in a ListState over the
    # *visible* rows; expansion is keyed by label-path so it survives `nodes=`
    # refreshes.
    #
    # handle_key: up/k / down/j move; right/l expands; left/h collapses or
    # jumps to the parent; enter toggles a branch, Result.selected(node) on a
    # leaf. handle_mouse: pane-local click selects the row and toggles a branch.
    #
    # ponytail: expansion keyed by label-path — duplicate sibling labels share
    # state; add an explicit :id key to nodes if that ever matters.
    class Tree < Component
      COLLAPSED = "▸ " # ▸
      EXPANDED = "▾ "  # ▾
      LEAF = "  "
      INDENT = "  "

      def initialize(nodes:, **assigns)
        super(**assigns)
        @nodes = nodes
        @expanded = Set.new
        @state = RatatuiRuby::ListState.new(nodes.empty? ? nil : 0)
      end

      attr_reader :nodes, :state

      def nodes=(nodes)
        @nodes = nodes
        clamp
      end

      # Visible rows in draw order: {node:, path:, depth:}.
      def rows
        flatten(nodes, [], 0)
      end

      def selected_index
        @state.selected
      end

      def selected_node
        row = selected_index && rows[selected_index]
        row && row[:node]
      end

      def expanded?(path)
        @expanded.include?(path)
      end

      def handle_key(event)
        case Charming.key_of(event)
        when :up, :k then move(-1)
        when :down, :j then move(+1)
        when :right, :l then expand_selected
        when :left, :h then collapse_or_parent
        when :enter then activate
        end
      end

      # Expands every branch (e.g. data that arrives pre-expanded).
      def expand_all!(nodes = @nodes, prefix = [])
        nodes.each do |node|
          next unless branch?(node)

          path = prefix + [node[:label]]
          @expanded.add(path)
          expand_all!(node[:children], path)
        end
        self
      end

      def handle_mouse(event)
        return move(event.button_name == :scroll_up ? -1 : +1) if event.respond_to?(:scroll?) && event.scroll?
        return nil unless event.respond_to?(:click?) && event.click?

        index = @state.offset + event.y
        return nil if index >= rows.length

        @state.select(index)
        row = rows[index]
        toggle(row[:path]) if branch?(row[:node])
        Result.handled
      end

      def draw(frame, area)
        visible = rows
        frame.render_stateful_widget(
          RatatuiRuby::Widgets::List.new(
            items: visible.map { |row| row_label(row) },
            highlight_symbol: "> ",
            **focus_kwargs(:highlight_style)
          ),
          area,
          @state
        )
        draw_scrollbar(frame, area, visible.length) if visible.length > area.height
      end

      private

      # Visual scrollbar on the right edge when the visible rows overflow the
      # pane; position comes from the ListState offset ratatui computed on the
      # last draw.
      def draw_scrollbar(frame, area, total)
        frame.render_widget(
          RatatuiRuby::Widgets::Scrollbar.new(
            content_length: total, position: @state.offset,
            **focus_kwargs(:thumb_style)
          ),
          RatatuiRuby::Layout::Rect.new(
            x: area.x + area.width - 1, y: area.y, width: 1, height: area.height
          )
        )
      end

      def flatten(nodes, prefix, depth, out = [])
        nodes.each do |node|
          path = prefix + [node[:label]]
          out << {node: node, path: path, depth: depth}
          flatten(node[:children], path, depth + 1, out) if branch?(node) && expanded?(path)
        end
        out
      end

      def branch?(node)
        node[:children]&.any?
      end

      def row_label(row)
        arrow = if branch?(row[:node])
          expanded?(row[:path]) ? EXPANDED : COLLAPSED
        else
          LEAF
        end
        INDENT * row[:depth] + arrow + row[:node][:label].to_s
      end

      # Collapsing only removes rows *below* the toggled one, so the selection
      # index stays on the same row; clamp covers shrinking past the end.
      def toggle(path)
        expanded?(path) ? @expanded.delete(path) : @expanded.add(path)
        clamp
        Result.handled
      end

      def activate
        row = selected_index && rows[selected_index]
        return nil unless row

        return toggle(row[:path]) if branch?(row[:node])

        Result.selected(row[:node])
      end

      def expand_selected
        row = selected_index && rows[selected_index]
        return nil unless row && branch?(row[:node])

        @expanded.add(row[:path])
        Result.handled
      end

      def collapse_or_parent
        row = selected_index && rows[selected_index]
        return nil unless row

        return toggle(row[:path]) if branch?(row[:node]) && expanded?(row[:path])

        parent = rows.index { |other| other[:path] == row[:path][0..-2] }
        @state.select(parent) if parent
        Result.handled
      end

      def move(delta)
        visible = rows
        return Result.handled if visible.empty?

        current = selected_index || 0
        @state.select((current + delta).clamp(0, visible.length - 1))
        Result.handled
      end

      def clamp
        visible = rows
        return @state.select(nil) if visible.empty?

        current = selected_index
        return @state.select(0) unless current # nodes arrived: select the first

        @state.select(current.clamp(0, visible.length - 1))
      end
    end
  end
end
