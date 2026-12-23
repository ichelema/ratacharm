# frozen_string_literal: true

module Ratacharm
  module Components
    # Collapsible tree drawn as a flattened List (ratatui has no Tree widget).
    # Nodes are hashes: {label: "x", children: [...], value: anything} — only
    # :label is required; a label is text (its tabs expanded) or a styled
    # ratatui Line/Span. nodes: and children: take an Array, another Enumerable
    # or nil for none; a node must not contain itself, as the walk would never
    # end and use up the memory.
    #
    # Selection/scroll live in a ListState over the *visible* rows; expansion
    # is keyed by node[:id], else by the parent's key, the label and its
    # position among the siblings with that label, so it survives `nodes=`
    # refreshes. Charming's options: a node's `expanded: true` opens it when it
    # first appears (refreshes keep the user's toggles), `cursor_index:`
    # (clamped; also a reader) and `keymap: nil`, which turns the h/j/k/l
    # letters off (custom keymap hashes are not supported).
    #
    # handle_key: up/k / down/j move, page up/down jump the pane height less
    # one row (PAGE before the first draw), home/end; right/l expands; left/h
    # collapses or jumps to the parent; enter toggles a branch,
    # Result.selected(node) on a leaf. handle_mouse: pane-local click selects
    # the row and toggles a branch (not on the scrollbar column); the wheel
    # moves the selection.
    #
    #   slot(:files) { Ratacharm::Components::Tree.new(nodes: nodes) }
    #   on_select :files, :open
    #
    # Give siblings with the same label an :id, unique in the tree, when a
    # refresh can add, remove or reorder them: without one the expansion stays
    # with the position, not with the node.
    class Tree < Component
      COLLAPSED = "▸ " # ▸
      EXPANDED = "▾ "  # ▾
      LEAF = "  "
      INDENT = "  "
      PAGE = 10
      VIM_KEYS = {k: :up, j: :down, h: :left, l: :right}.freeze

      def initialize(nodes:, cursor_index: 0, keymap: :vim, **assigns)
        super(**assigns)
        @keymap = keymap
        @known = Set.new
        @expanded = Set.new
        @state = RatatuiRuby::ListState.new(nil)
        self.nodes = nodes
        clamp(cursor_index)
      end

      attr_reader :nodes, :state

      # Seeds only nodes the previous tree did not have: a refresh with the
      # same data must not reopen what the user closed. Keys are kept from the
      # last assignment, so nodes appended in place to the same array count too.
      def nodes=(nodes)
        all = flatten(nodes, all: true)
        all.each { |row| @expanded.add(row[:key]) if row[:node][:expanded] && !@known.include?(row[:key]) }
        @known = all.to_set { |row| row[:key] }
        @nodes = nodes
        clamp
      end

      # Visible rows in draw order: {node:, key:, depth:}, key being what
      # expanded? takes.
      def rows
        flatten(nodes)
      end

      def selected_index
        @state.selected
      end
      alias_method :cursor_index, :selected_index

      def selected_node
        row = selected_row
        row && row[:node]
      end

      def expanded?(key)
        @expanded.include?(key)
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
        when :right then expand_selected
        when :left then collapse_or_parent
        when :enter then activate
        end
      end

      # Expands every branch (e.g. data that arrives pre-expanded).
      def expand_all!
        keep_selection do
          flatten(@nodes, all: true).each { |row| @expanded.add(row[:key]) if branch?(row[:node]) }
        end
        self
      end

      def handle_mouse(event)
        return move((event.button_name == :scroll_up) ? -1 : +1) if event.respond_to?(:scroll?) && event.scroll?
        return nil unless event.respond_to?(:click?) && event.click?
        return nil if @scrollbar_x && event.x >= @scrollbar_x

        visible = rows
        index = @state.offset + event.y
        return nil if index >= visible.length

        @state.select(index)
        toggle(visible[index][:key]) if branch?(visible[index][:node])
        Result.handled
      end

      def draw(frame, area)
        visible = rows
        @height = area.height
        rewind(visible.length, area.height)
        # ratatui draws no bar without a track cell between its two arrows
        scrollbar = visible.length > area.height && area.width.positive? && area.height > 2
        list = scrollbar ? area.with(width: area.width - 1) : area
        @scrollbar_x = scrollbar ? list.width : nil # pane-local, like clicks
        max_depth = list.width / 4 # the indent takes at most half the row
        frame.render_stateful_widget(
          RatatuiRuby::Widgets::List.new(
            items: visible.map { |row| row_label(row, max_depth) },
            highlight_symbol: "> ",
            **selection_kwargs(:highlight_style)
          ),
          list,
          @state
        )
        draw_scrollbar(frame, area, visible.length) if scrollbar
      end

      private

      def selected_row
        selected_index && rows[selected_index]
      end

      def page = @height ? [@height - 1, 1].max : PAGE

      # Visual scrollbar on the right edge when the visible rows overflow the
      # pane; position comes from the ListState offset ratatui just computed.
      # Its length counts the offsets, so the thumb reaches the bottom on the
      # last row.
      def draw_scrollbar(frame, area, total)
        frame.render_widget(
          RatatuiRuby::Widgets::Scrollbar.new(
            content_length: total - area.height + 1, position: @state.offset,
            **focus_kwargs(:thumb_style)
          ),
          RatatuiRuby::Layout::Rect.new(
            x: area.x + area.width - 1, y: area.y, width: 1, height: area.height
          )
        )
      end

      # ratatui keeps an offset the rows no longer fill (a branch collapsed,
      # the pane grew), hiding rows above blank lines: select(nil) zeroes it
      # and ratatui scrolls back just enough to show the selection.
      def rewind(count, height)
        return if @state.offset <= [count - height, 0].max

        index = selected_index
        @state.select(nil)
        @state.select(index)
      end

      # The visible rows, or with all: every node. A stack, not recursion: a
      # tree thousands of levels deep overflows Ruby's.
      def flatten(nodes, all: false)
        out = []
        pending = siblings(nodes)
        while (row = pending.pop)
          out << row
          open = branch?(row[:node]) && (all || expanded?(row[:key]))
          pending.concat(siblings(row[:node][:children], row[:key].hash, row[:depth] + 1)) if open
        end
        out
      end

      # The rows of one level, last first for the stack. Without an :id the key
      # is the hash of the parent's key (nil for a root; the whole label path
      # would cost its depth at every node), a hash of the label (its ! tells
      # false from 0.0, which have the same hash in Ruby) and the position
      # among the siblings with that label.
      def siblings(nodes, parent = nil, depth = 0)
        seen = Hash.new(0)
        level = Array(nodes).map do |node|
          label = [!node[:label], node[:label]].hash
          {node: node, key: node[:id] || [parent, label, seen[label] += 1], depth: depth}
        end
        level.reverse
      end

      def branch?(node)
        node[:children]&.any?
      end

      def row_label(row, max_depth)
        arrow = if branch?(row[:node])
          expanded?(row[:key]) ? EXPANDED : COLLAPSED
        else
          LEAF
        end
        prefix = INDENT * [row[:depth], max_depth].min + arrow
        label = row[:node][:label]
        label = RatatuiRuby::Text::Line.new(spans: [label]) if label.is_a?(RatatuiRuby::Text::Span)
        return label.with(spans: [RatatuiRuby::Text::Span.new(content: prefix), *label.spans]) if label.is_a?(RatatuiRuby::Text::Line)

        text = prefix + Ansi.utf8(label.to_s)
        text.include?("\t") ? Ansi.expand_tabs(text, 0).first : text # ratatui drops "\t"
      end

      # Expansion changes can add rows above the selection (expand_all!, two
      # nodes sharing an :id): keep the selected row. Its key alone matches
      # both of those nodes, its node alone a Hash that is in the tree twice.
      def keep_selection
        kept = selected_row
        yield
        index = kept && rows.index { |row| row[:node].equal?(kept[:node]) && row[:key] == kept[:key] }
        index ? @state.select(index) : clamp
      end

      def toggle(key)
        keep_selection { expanded?(key) ? @expanded.delete(key) : @expanded.add(key) }
        Result.handled
      end

      def activate
        row = selected_row
        return nil unless row

        return toggle(row[:key]) if branch?(row[:node])

        Result.selected(row[:node])
      end

      def expand_selected
        row = selected_row
        return nil unless row && branch?(row[:node])

        keep_selection { @expanded.add(row[:key]) }
        Result.handled
      end

      # The parent is the nearest row above with a smaller depth (as in
      # Charming), so repeated labels cannot send the selection elsewhere.
      def collapse_or_parent
        visible = rows
        row = selected_index && visible[selected_index]
        return nil unless row

        return toggle(row[:key]) if branch?(row[:node]) && expanded?(row[:key])

        parent = selected_index.downto(0).find { |index| visible[index][:depth] < row[:depth] }
        @state.select(parent) if parent
        Result.handled
      end

      def move(delta)
        clamp((selected_index || 0) + delta)
        Result.handled
      end

      # ListState#select_next is optimistic, so indices are clamped here;
      # nodes arriving after an empty start select the first.
      def clamp(index = selected_index || 0)
        count = rows.length
        @state.select(count.zero? ? nil : index.clamp(0, count - 1))
      end
    end
  end
end
