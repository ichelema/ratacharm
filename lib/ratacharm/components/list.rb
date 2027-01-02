# frozen_string_literal: true

module Ratacharm
  module Components
    # Selectable vertical list on ratatui's stateful List widget. The ListState
    # lives for the component's lifetime (declare it in a Charming `slot` so
    # selection survives events); items refresh via `items=` on each show.
    #
    # `label:` maps an item to what its row shows (default: the item): a
    # String, its tabs expanded, or a styled ratatui ListItem/Line/Span, drawn
    # as it is. Charming's options: `selected_index:` (clamped), `keymap: nil`
    # turns the j/k letters off (custom keymap hashes are not supported), and
    # `filter:` / filter= narrow the items with Charming's FuzzyMatcher on the
    # text of the labels, best match first. items, the selection, clicks and
    # enter then work on the filtered view; items= takes the full list.
    #
    # handle_key: up/k / down/j move, page up/down jump the pane height less
    # one row (PAGE before the first draw), home/end, enter →
    # Result.selected(item).
    # handle_mouse: pane-local click selects the clicked row (offset-aware).
    # The highlight paints with the focus style while focused, else
    # `highlight_style:` or the theme's :selected.
    class List < Component
      Result = Charming::Components::Result
      PAGE = 10
      VIM_KEYS = {k: :up, j: :down}.freeze
      STYLED = [RatatuiRuby::Widgets::ListItem, RatatuiRuby::Text::Line, RatatuiRuby::Text::Span].freeze

      # ratatui keeps an offset the rows no longer fill (items shrank, the pane
      # grew), hiding items above blank rows: this moves it back to the last
      # one they fill. ListState has no setter for it, so ratatui finds it from
      # 0 (select(nil)) by drawing as many blank rows, the last one selected:
      # without a symbol they leave the cells as they are. An empty *area* draws
      # nothing, so there the offset waits for the next draw. Call it right before
      # the draw on the same *area*. Shared with Select, Form::Multiselect and
      # Tree, which draw *count* one-line rows through a ListState too.
      def self.rewind(frame, area, state, count)
        return if area.empty? || state.offset <= [count - area.height, 0].max

        index = state.selected
        state.select(nil)
        state.select_last
        blank = RatatuiRuby::Widgets::List.new(items: Array.new(count, ""), highlight_symbol: nil)
        frame.render_stateful_widget(blank, area, state)
        state.select(index)
      end

      def initialize(items:, selected_index: 0, label: :itself.to_proc, highlight_style: nil, activate_on_click: false,
        keymap: :vim, filter: nil, **assigns)
        super(**assigns)
        @label = label || :to_s.to_proc # nil reads as to_s, as in Charming
        @highlight_style = highlight_style
        @activate_on_click = activate_on_click
        @keymap = keymap
        @filter = filter
        @state = RatatuiRuby::ListState.new(nil)
        @source = items
        refresh(selected_index)
      end

      attr_reader :items, :filter, :state

      def items=(items)
        @source = items
        refresh
      end

      def filter=(query)
        @filter = query
        refresh
      end

      def selected_index
        @state.selected
      end

      def selected_item
        selected_index && items[selected_index]
      end

      def handle_key(event)
        key = Charming.key_of(event)
        key = VIM_KEYS.fetch(key, key) if @keymap == :vim
        case key
        when :up then move(-1)
        when :down then move(+1)
        when :page_up then move(-page)
        when :page_down then move(+page)
        when :home then move(-items.length)
        when :end then move(+items.length)
        when :enter
          return nil unless selected_item

          Result.selected(selected_item)
        end
      end

      # Pane-local click: y counts rows from the pane top; offset is the scroll
      # position ratatui computed on the last draw. The wheel moves the
      # selection by one row. With activate_on_click a click also activates
      # the item (→ on_select), like a nav menu.
      def handle_mouse(event)
        return move((event.button_name == :scroll_up) ? -1 : +1) if event.respond_to?(:scroll?) && event.scroll?
        return nil unless left_click?(event)
        return nil if event.y.negative? # above the rows (Sidebar's title)

        index = @state.offset + event.y
        return nil if index >= items.length

        @state.select(index)
        return Result.selected(selected_item) if @activate_on_click && selected_item

        Result.handled
      end

      def draw(frame, area)
        @height = area.height
        List.rewind(frame, area, state, items.length)
        frame.render_stateful_widget(
          RatatuiRuby::Widgets::List.new(
            items: items.each_with_index.map { |item, index| row(item, index) },
            highlight_symbol: "> ",
            highlight_style: focused ? focus_style : (@highlight_style || theme_style(:selected))
          ),
          area,
          @state
        )
      end

      private

      def page = @height ? [@height - 1, 1].max : PAGE

      # select_next is optimistic (can run past the end — ratatui reclamps only
      # at the next draw), so clamp indices ourselves.
      def move(delta)
        return Result.handled if items.empty?

        current = selected_index || 0
        @state.select((current + delta).clamp(0, items.length - 1))
        Result.handled
      end

      # Shown items: the source, fuzzy-filtered (each with its source index).
      # The selection keeps its index, clamped; items arriving select the first.
      def refresh(index = selected_index)
        if filter.to_s.empty?
          @items, @source_indices = @source, nil
        else
          pairs = Charming::Components::FuzzyMatcher.filter(Ansi.utf8(filter), @source.each_with_index.to_a) { |(item, _)| Ansi.plain(@label.call(item)) }
          @items, @source_indices = pairs.map(&:first), pairs.map(&:last)
        end
        @state.select(items.empty? ? nil : (index || 0).clamp(0, items.length - 1))
      end

      # The index in the full list (items=) of shown row *index*.
      def source_index(index) = @source_indices ? @source_indices[index] : index

      # The row shown for *item* (at shown *index*): its label. ratatui drops
      # "\t" from cells; expanding only labels that have one keeps long lists
      # fast: every row is rebuilt on every frame.
      def row(item, _index)
        label = @label.call(item)
        case label
        when *STYLED then label
        else
          text = Ansi.utf8(label.to_s)
          text.include?("\t") ? Ansi.expand_tabs(text, 0).first : text
        end
      end
    end
  end
end
