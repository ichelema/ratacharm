# frozen_string_literal: true

module Ratacharm
  module Components
    # Frames ONE child component (or plain View) with ratatui's Block: borders,
    # a title (a callable title stays live), padding. The border shows focus
    # (focus_style while focused, else the theme's :border token); the title
    # paints with :title.
    #
    # Everything else belongs to the child. handle_key, handle_paste and
    # captures_text? forward to it, so a framed TextInput still types, pastes
    # and wins printable keys over bindings. focused= and app_theme= reach it
    # too, and its Results bubble unchanged: wire on_select/on_submit/on_cancel
    # on the Block's slot. Pane-local mouse events are translated into
    # child-local coordinates; on the frame itself they do nothing (nil).
    # A child that sizes itself (Form) gives the Block a `height`: the child's
    # plus the frame rows. With a child that has no Integer height, `height` is
    # the frame rows alone, which leave the child no row: size that pane yourself.
    # Around a Select, an Autocomplete or a Form, give the pane with `rect(at)`
    # (the Block's x, y and width): the frame grows up with a list that opens
    # above its field.
    #
    #   slot(:name) { Ratacharm::Components::Block.new(child: Ratacharm::Components::TextInput.new(placeholder: "name"), title: "Name") }
    #   on_submit :name, :save
    #   # view: name.draw(frame, panes(area)[:name]) with a 3-row pane
    class Block < Component
      def initialize(child:, title: nil, borders: [:all], border_type: :rounded, padding: 0,
        title_alignment: nil, **assigns)
        super(**assigns)
        @child = child
        @title = title
        @borders = Array(borders) # ratatui takes :all too; Block#inner wants an array
        @border_type = border_type
        @padding = padding
        @title_alignment = title_alignment
      end

      attr_reader :child

      # A plain View child has no focus or app theme to take.
      def focused=(value)
        super
        child.focused = value if child.respond_to?(:focused=)
      end

      def app_theme=(theme)
        super
        child.app_theme = theme if child.respond_to?(:app_theme=)
      end

      def captures_text?
        child.respond_to?(:captures_text?) && child.captures_text?
      end

      def handle_key(event)
        forward(:handle_key, event)
      end

      def handle_paste(event)
        forward(:handle_paste, event)
      end

      # Hit-tests against the child's rect from the last draw.
      def handle_mouse(event)
        return nil unless @child_rect&.contains?(event.x, event.y)

        forward(:handle_mouse, event.with(x: event.x - @child_rect.x, y: event.y - @child_rect.y))
      end

      # The frame rows (borders, padding, title row) are measured with the same
      # rect draw gives the child, on a probe as large as a ratatui buffer can be.
      def height
        probe = RatatuiRuby::Layout::Rect.new(width: 0xFFFF, height: 0xFFFF)
        frame = probe.height - child_area(widget, probe).height
        # A View answers to every assign, and a height may want a width.
        rows = child.height if child.respond_to?(:height) && [0, -1].include?(child.method(:height).arity)
        rows.is_a?(Integer) ? rows + frame : frame
      end

      # The pane for a Block at *at* (its x, y and width): `height` rows, or,
      # when what it frames lists above its field (Component.dropdown), that
      # pane and the frame around it. The frame takes its rows from the screen
      # the child sees, so it stays whole. The screen comes from the controller
      # to a view's assigns: without it the list stays below.
      def rect(at)
        if @screen_area
          inside = child_area(widget, @screen_area)
          top = inside.y - @screen_area.y
          drawn = Component.visible_area(at, @screen_area) # a Block above the screen draws from its first row
          list = Component.rect_above(child, drawn.with(y: drawn.y + top, height: 1), inside)
        end
        return at.with(height: height) unless list

        Component::DropdownAbove.new(x: at.x, y: list.y - top, width: at.width,
          height: list.height + @screen_area.height - inside.height, field_y: list.field_y)
      end

      # A frame is a Tab stop when what it frames is one.
      def focusable? = Component.tab_stop?(child)

      # Open while what it frames is (a Select's dropdown, a Form's).
      def open? = child.respond_to?(:open?) && child.open?

      def draw(frame, area)
        above = area.is_a?(Component::DropdownAbove) # over other panes, an Autocomplete's too, which is never open?
        Component.cover(frame, area, theme_style(:text)) if open? || above
        block = widget
        frame.render_widget(block, area)
        inside = child_area(block, area)
        @child_rect = inside.offset(-area.x, -area.y) # pane-local, like mouse events
        inside = Component::DropdownAbove.new(**inside.to_h, field_y: area.field_y) if above
        # Nothing fits: spares the child, maybe a plain View, the zero-size edge case.
        child.draw(frame, inside) unless inside.empty?
      end

      private

      def widget
        RatatuiRuby::Widgets::Block.new(
          title: Ansi.expand_row(@title.respond_to?(:call) ? @title.call : @title),
          title_alignment: @title_alignment, title_style: theme_style(:title),
          borders: @borders, border_type: @border_type, padding: @padding,
          border_style: focused ? focus_style : theme_style(:border)
        )
      end

      # Block#inner ignores titles, but ratatui keeps the top row for one even
      # without a top border: skip it, or the child would paint over the title.
      def child_area(block, area)
        rect = block.inner(area)
        return rect if block.title.nil? || @borders.intersect?(%i[all top]) || rect.empty?

        RatatuiRuby::Layout::Rect.new(x: rect.x, y: rect.y + 1, width: rect.width, height: rect.height - 1)
      end

      def forward(name, event)
        child.public_send(name, event) if child.respond_to?(name)
      end
    end
  end
end
