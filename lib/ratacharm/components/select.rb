# frozen_string_literal: true

module Ratacharm
  module Components
    # Dropdown select. Closed it renders one row ("value ▾"); enter/space or a
    # click opens the option list right below the field. Open: up/down move the
    # highlight, enter/click pick (→ Result.selected(option), routed via
    # `on_select`), escape closes; every other key is swallowed (like Modal) so
    # controller bindings don't fire under an open dropdown.
    #
    # The view must size the pane to the open state so clicks on the options
    # hit-test correctly:
    #
    #   height: color_select.open? ? 1 + COLORS.length : 1
    #
    # ponytail: the open list draws all options with no scrolling — cap the
    # option count to the pane height; add a ListState if long lists show up.
    class Select < Component
      def initialize(options:, selected_index: 0, label: :to_s.to_proc, **assigns)
        super(**assigns)
        @options = options
        @label = label
        @selected_index = options.empty? ? nil : selected_index.clamp(0, options.length - 1)
        @open = false
        @highlight = @selected_index || 0
      end

      attr_reader :options, :selected_index

      def open?
        @open
      end

      def selected_option
        selected_index && options[selected_index]
      end

      def handle_key(event)
        open? ? handle_open_key(event) : handle_closed_key(event)
      end

      def handle_mouse(event)
        return nil unless event.respond_to?(:click?) && event.click?

        return open_dropdown unless open?

        index = event.y - 1
        return close if event.y.zero? || index >= options.length

        choose(index)
      end

      def draw(frame, area)
        field = RatatuiRuby::Layout::Rect.new(x: area.x, y: area.y, width: area.width, height: 1)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: field_text, **focus_kwargs), field)
        return unless open?

        list = RatatuiRuby::Layout::Rect.new(
          x: area.x, y: area.y + 1, width: area.width,
          height: [options.length, [area.height - 1, 0].max].min
        )
        frame.render_widget(RatatuiRuby::Widgets::Clear.new, list)
        frame.render_widget(
          RatatuiRuby::Widgets::List.new(
            items: options.map { |option| @label.call(option) },
            selected_index: @highlight, highlight_symbol: "> ", highlight_style: FOCUS_STYLE
          ),
          list
        )
      end

      private

      def handle_closed_key(event)
        case Charming.key_of(event)
        when :enter, :space then open_dropdown
        end
      end

      def handle_open_key(event)
        case Charming.key_of(event)
        when :up, :k then move(-1)
        when :down, :j then move(+1)
        when :enter then choose(@highlight)
        when :escape then close
        else Result.handled # swallow while open, like Modal
        end
      end

      def open_dropdown
        return Result.handled if options.empty?

        @open = true
        @highlight = selected_index || 0
        Result.handled
      end

      def close
        @open = false
        Result.handled
      end

      def choose(index)
        @selected_index = index
        @open = false
        Result.selected(options[index])
      end

      def move(delta)
        @highlight = (@highlight + delta).clamp(0, options.length - 1)
        Result.handled
      end

      def field_text
        label = selected_option ? @label.call(selected_option) : ""
        "#{label} #{open? ? "▴" : "▾"}"
      end
    end
  end
end
