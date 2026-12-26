# frozen_string_literal: true

module Ratacharm
  module Components
    # Notification box anchored to a corner of its area — :top_right (the
    # default), :top_left, :bottom_right or :bottom_left. A rounded border
    # colored by `kind` frames the message with one column of padding each
    # side: :info (the default, and the fallback for unknown kinds), :success,
    # :warn, :error. The theme's token of the same name colors the border when
    # the theme has one (:info, :warn), else cyan / green / yellow / red. The
    # box hugs the message; `width:` fixes the text width instead (Charming's
    # meaning: longer lines are clipped, the box adds 4 columns). ANSI styling
    # in the message becomes cell styles, so Charming-styled messages keep
    # their colors. A callable message shows a live value; `message=`/`kind=`
    # reuse one slot for every notification.
    #
    # Draw it LAST with the full screen area: it clears its own backdrop.
    # Showing and expiring it is the app's job, as in Charming (e.g. a timer
    # that clears the notice). Register `rect(area)` as its pane, listed last
    # so it wins over the panes underneath: a click on the box, or escape
    # while it has focus (the pane joins the focus ring), → Result.cancelled.
    # When its pane leaves while focused, the focus goes back to the pane
    # that had it before, if that pane stayed on the screen and no new Tab
    # stop comes with the same draw; otherwise to the first pane
    # (ControllerHelpers, README). Dismissed but still on the screen with the
    # next notice, it hands the focus back to that pane too.
    # Give `rect` the area the draw gets: the pane is the drawn box, also
    # where that area reaches past the screen (a layout's wide content_area).
    # The border takes the focus style while focused.
    #
    #   slot(:toast) { Ratacharm::Components::Toast.new(message: -> { @notice }, kind: :success) }
    #   on_cancel :toast, :dismiss
    #
    #   def dismiss
    #     @notice = nil
    #     show
    #   end
    #
    #   # in the view
    #   def panes(area) = notice ? {list: list_rect(area), toast: toast.rect(area)} : {list: list_rect(area)}
    #
    #   def draw(frame, area)
    #     list.draw(frame, list_rect(area))
    #     toast.draw(frame, area) if notice
    #   end
    class Toast < Component
      ACCENTS = {info: {fg: :cyan}, success: {fg: :green}, warn: {fg: :yellow}, error: {fg: :red}}.freeze
      # Horizontal / vertical factor of the free space before the box.
      ANCHORS = {top_left: [0, 0], top_right: [1, 0], bottom_left: [0, 1], bottom_right: [1, 1]}.freeze
      CHROME = 4 # border and padding columns around the text

      def initialize(message:, kind: :info, width: nil, anchor: :top_right, **assigns)
        raise ArgumentError, "unknown anchor: #{anchor.inspect}" unless ANCHORS.key?(anchor)

        super(**assigns)
        @message = message
        self.kind = kind
        @width = width
        @anchor = anchor
      end

      attr_reader :kind
      attr_writer :message

      def message
        Ansi.utf8((@message.respond_to?(:call) ? @message.call : @message).to_s)
      end

      def kind=(kind)
        @kind = ACCENTS.key?(kind) ? kind : :info
      end

      # The box inside *area*: at the anchored corner of its visible part
      # (Component.visible_area, as the draw gets it), clipped to that part.
      def rect(area) = anchored(Component.visible_area(area, @screen_area))

      def handle_key(event)
        Result.cancelled if Charming.key_of(event) == :escape
      end

      # A Toast with a pane is drawn over the panes underneath: open, like an
      # open dropdown, so ControllerHelpers keeps its target after theirs.
      def open? = true

      # The pane is the box itself: any click on it dismisses.
      def handle_mouse(event)
        Result.cancelled if event.respond_to?(:click?) && event.click?
      end

      # *area* is the frame's visible part already (Component::VisibleArea):
      # the screen the controller handed over bounds the pane only, so a frame
      # that grew before the resize event is painted at its own corner.
      def draw(frame, area)
        lines = drawn
        box = anchored(area, lines)
        frame.render_widget(RatatuiRuby::Widgets::Clear.new, box)
        frame.render_widget(
          RatatuiRuby::Widgets::Paragraph.new(
            text: lines, style: theme_style(:text),
            block: RatatuiRuby::Widgets::Block.new(border_type: :rounded, border_style: border_style, padding: [1, 1, 0, 0])
          ),
          box
        )
      end

      private

      # The message as drawn: one Line per line in its ANSI colors, the lines at
      # the end that draw nothing dropped as a terminal's last newline.
      def drawn
        lines = Ansi.text(message)
        lines.pop while lines.any? && Ansi.width(Ansi.content(lines.last)).zero?
        lines
      end

      # The box around *lines* at the anchored corner of *area*, clipped to it.
      def anchored(area, lines = drawn)
        text_width = @width || lines.map { |line| Ansi.width(Ansi.content(line)) }.max || 0
        width = [text_width + CHROME, area.width].min
        height = [lines.size + 2, area.height].min
        right, bottom = ANCHORS.fetch(@anchor)
        RatatuiRuby::Layout::Rect.new(
          x: area.x + (area.width - width) * right, y: area.y + (area.height - height) * bottom,
          width: width, height: height
        )
      end

      def border_style
        focused ? focus_style : theme_style(kind, ACCENTS.fetch(kind))
      end
    end
  end
end
