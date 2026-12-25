# frozen_string_literal: true

module Ratacharm
  module Components
    # Dropdown select. Closed it renders one row ("value ▾"); enter/space or a
    # click opens the option list below the field (above it on the screen's
    # last rows, see `rect`). `label:` maps an
    # option to its text (default to_s; any object draws via to_s, its line
    # breaks as spaces, a ratatui Line/Span/ListItem keeps its style, open or
    # closed). Open:
    # up/down (k/j) move the highlight, home/end jump, the wheel scrolls;
    # enter or a click picks (→ Result.selected(option), routed via
    # `on_select`); escape or a click on the field row closes; tab closes and
    # lets the focus move on. Clicks are left clicks: the other buttons do
    # nothing, open or closed. Without options nothing opens: a click is still
    # handled, enter and space are not (nil), so in a Form enter moves on or
    # submits and space goes on to the app's key bindings (which run before a
    # Select in a slot of its own).
    #
    # While open, captures_text? is true: printable keys reach the dropdown
    # before key bindings and are swallowed ("q" can't quit under an open
    # list). Charming still runs controller bindings for the other keys
    # (escape, enter, arrows) before the focused component, so a screen that
    # binds those should check `select.open?` in the action. `close` is
    # public, for when the focus leaves another way (a Form closes its own).
    #
    # Give the pane with `rect(field)` (the field's x, y and width) so clicks
    # on the options hit-test onto the component: the list opens above the
    # field when the screen has no room for it below and more room above.
    # A pane from `height` (1 closed, 1 + options open) keeps the list below.
    # A list taller than the pane or the screen scrolls to keep the highlight
    # visible; clicks follow the scroll. Declare it in a `slot`; refresh
    # changing options with `options=`.
    #
    #   {color_select: color_select.rect(RatatuiRuby::Layout::Rect.new(x: 2, y: 2, width: 24, height: 1))}
    class Select < Component
      def initialize(options:, selected_index: 0, label: :to_s.to_proc, **assigns)
        super(**assigns)
        @label = label
        @open = false
        @state = RatatuiRuby::ListState.new(nil) # the open list's highlight and scroll offset
        @field_row = 0 # pane-local row of the field, as last drawn
        @selected_index = selected_index
        self.options = options
      end

      attr_reader :options, :selected_index

      # Keeps the selection (and an open highlight) in range; no options close the list.
      def options=(options)
        @options = options
        @selected_index = options.empty? ? nil : (selected_index || 0).clamp(0, options.length - 1)
        if options.empty?
          @open = false
        elsif open?
          @state.select(@state.selected.clamp(0, options.length - 1))
        end
      end

      def open?
        @open
      end

      def selected_option
        selected_index && options[selected_index]
      end

      # Rows the view should give the pane: the field, plus the options while open.
      def height
        open? ? 1 + options.length : 1
      end

      def captures_text?
        open?
      end

      def handle_key(event)
        open? ? handle_open_key(event) : handle_closed_key(event)
      end

      # The pane for a field at *field* (its x, y and width): the field, then
      # while open the options below it, or above it when the screen has no
      # room for them below and more room above (Component.dropdown). The
      # draw of that pane, and the clicks after it, follow the side this picks;
      # any other pane draws the field on top. The screen comes from the
      # controller to a view's assigns: without it the options stay below.
      def rect(field)
        Component.dropdown(field, open? ? options.length : 0, @screen_area)
      end

      # Pane-local, as last drawn: the field row and the options (scroll-aware).
      def handle_mouse(event)
        if open? && event.respond_to?(:scroll?) && event.scroll?
          return highlight(@state.selected + ((event.button_name == :scroll_up) ? -1 : 1))
        end
        return nil unless event.respond_to?(:click?) && event.click? && event.button_name == :left
        return open_dropdown unless open?

        index = @state.offset + event.y - (@above ? 0 : 1)
        return close if event.y == @field_row || index >= options.length

        choose(index)
      end

      # Closes the option list without picking.
      def close
        @open = false
        Result.handled
      end

      def draw(frame, area)
        @above = area.is_a?(Component::DropdownAbove) # a pane rect gave above the field, clipped or not
        @field_row = @above ? area.field_y - area.y : 0 # past the pane when the screen cut the field off
        field = RatatuiRuby::Layout::Rect.new(x: area.x, y: area.y + @field_row, width: area.width, height: (area.height - @field_row).clamp(0, 1))
        frame.render_widget(field_widget, field)
        return unless open?

        list = RatatuiRuby::Layout::Rect.new(
          x: area.x, y: area.y + (@above ? 0 : 1), width: area.width,
          height: (@above ? [@field_row, area.height].min : area.height - 1).clamp(0, options.length)
        )
        # It paints over the app's rows, above or below, and paints their background back.
        Component.cover(frame, list, theme_style(:text))
        List.rewind(@state, options.length, list.height)
        frame.render_stateful_widget(
          RatatuiRuby::Widgets::List.new(
            items: options.map { |option| option_text(option) },
            style: theme_style(:text), highlight_symbol: "> ", highlight_style: focus_style
          ),
          list, @state
        )
      end

      private

      def handle_closed_key(event)
        case Charming.key_of(event)
        when :enter, :space then open_dropdown unless options.empty?
        end
      end

      def handle_open_key(event)
        case Charming.key_of(event)
        when :up, :k then highlight(@state.selected - 1)
        when :down, :j then highlight(@state.selected + 1)
        when :home then highlight(0)
        when :end then highlight(options.length - 1)
        when :enter then choose(@state.selected)
        when :escape then close
        when :tab
          close
          nil # unhandled: the focus ring (or the Form) moves on
        else Result.handled # swallow while open, like Modal
        end
      end

      def open_dropdown
        return Result.handled if options.empty?

        @open = true
        @state.select(selected_index)
        Result.handled
      end

      def choose(index)
        @selected_index = index
        @open = false
        Result.selected(options[index])
      end

      def highlight(index)
        @state.select(index.clamp(0, options.length - 1))
        Result.handled
      end

      # The picked label, then the arrow; a styled label keeps its style, as in
      # the open list: a ListItem draws as a row of it, its style on the whole
      # row and under its content's.
      def field_widget
        label = selected_index ? option_text(selected_option) : ""
        if label.is_a?(RatatuiRuby::Widgets::ListItem)
          RatatuiRuby::Widgets::List.new(items: [label.with(content: with_arrow(label.content))], **focus_kwargs)
        else
          RatatuiRuby::Widgets::Paragraph.new(text: with_arrow(label), **focus_kwargs)
        end
      end

      def with_arrow(label)
        arrow = " #{open? ? "▴" : "▾"}"
        case label
        when RatatuiRuby::Text::Line then label.push_span(RatatuiRuby::Text::Span.new(content: arrow))
        when RatatuiRuby::Text::Span then RatatuiRuby::Text::Line.new(spans: [label, RatatuiRuby::Text::Span.new(content: arrow)])
        else "#{label}#{arrow}"
        end
      end

      # The label of *option* as the field and the open list draw it.
      def option_text(option) = label_text(@label.call(option))

      # ratatui draws text only: any label but a styled one goes through to_s,
      # read as UTF-8 (Ansi.utf8). It has one row: on the field a Paragraph would
      # cut it at a line break, arrow included, and the list would join its lines.
      # Split only then: every option is drawn again on every frame.
      def label_text(label)
        case label
        when RatatuiRuby::Widgets::ListItem
          content = label_text(label.content)
          content.equal?(label.content) ? label : label.with(content: content)
        when RatatuiRuby::Text::Line, RatatuiRuby::Text::Span then Ansi.expand_row(label)
        else
          text = Ansi.utf8(label.to_s)
          Ansi.expand_row(text.include?("\n") ? text.lines(chomp: true).join(" ") : text)
        end
      end
    end
  end
end
