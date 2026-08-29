# frozen_string_literal: true

module Ratacharm
  module Components
    # Selectable vertical list on ratatui's stateful List widget. The ListState
    # lives for the component's lifetime (declare it in a Charming `slot` so
    # selection survives events); items refresh via `items=` on each show.
    #
    # handle_key: up/k / down/j move, page up/down jump, enter →
    # Result.selected(item).
    # handle_mouse: pane-local click selects the clicked row (offset-aware).
    class List < Component
      Result = Charming::Components::Result
      PAGE = 10

      def initialize(items:, label: :to_s.to_proc, highlight_style: nil, activate_on_click: false, **assigns)
        super(**assigns)
        @items = items
        @label = label
        @highlight_style = highlight_style
        @activate_on_click = activate_on_click
        @state = RatatuiRuby::ListState.new(items.empty? ? nil : 0)
      end

      attr_reader :items, :state

      def items=(items)
        @items = items
        clamp
      end

      def selected_index
        @state.selected
      end

      def selected_item
        selected_index && items[selected_index]
      end

      def handle_key(event)
        case Charming.key_of(event)
        when :up, :k then move(-1)
        when :down, :j then move(+1)
        when :page_up then move(-PAGE)
        when :page_down then move(+PAGE)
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
        return move(event.button_name == :scroll_up ? -1 : +1) if event.respond_to?(:scroll?) && event.scroll?
        return nil unless event.respond_to?(:click?) && event.click?

        index = @state.offset + event.y
        return nil if index >= items.length

        @state.select(index)
        return Result.selected(selected_item) if @activate_on_click && selected_item

        Result.handled
      end

      def draw(frame, area)
        style = focused ? FOCUS_STYLE : @highlight_style
        frame.render_stateful_widget(
          RatatuiRuby::Widgets::List.new(
            items: items.map { |item| @label.call(item) },
            highlight_symbol: "> ",
            **(style ? {highlight_style: style} : {})
          ),
          area,
          @state
        )
      end

      private

      # select_next is optimistic (can run past the end — ratatui reclamps only
      # at the next draw), so clamp indices ourselves.
      def move(delta)
        return Result.handled if items.empty?

        current = selected_index || 0
        @state.select((current + delta).clamp(0, items.length - 1))
        Result.handled
      end

      def clamp
        return @state.select(nil) if items.empty?

        current = selected_index
        return @state.select(0) unless current # items arrived: select the first

        @state.select(current.clamp(0, items.length - 1))
      end
    end
  end
end
