# frozen_string_literal: true

module Ratacharm
  module Components
    # Multi-field form composing the other input components. Fields are hashes:
    #
    #   {name: :title, label: "Title", input: TextInput.new, required: true,
    #    validate: ->(v) { "too short" if v.length < 3 }, help: "3+ characters"}
    #   {name: :notes, input: TextArea.new, rows: 3}               # label "Notes"
    #   {name: :terms, label: "I accept", input: Form::Confirm.new, required: true}
    #   {name: :tags, input: Form::Multiselect.new(options: %w[ruby rust], max_selections: 1)}
    #   {note: "Static text: never focused, validated, or submitted"}
    #
    # `input` is any Ratacharm component with a value: TextInput, TextArea
    # (sized with rows:), Select (its selected_option), Autocomplete (the
    # picked suggestion), Form::Confirm, Form::Multiselect. An input with
    # neither `value` nor `selected_option` (Calendar, Button…) raises
    # ArgumentError. The form hands its focus and theme to the inputs.
    # `label` defaults to the humanized name (:first_name → "First name");
    # `help` adds a muted line under the input.
    #
    # The form is ONE slot. Like Charming's Form it captures text: printable
    # keys and tab reach it before key bindings and the focus ring. It routes
    # keys, mouse, and pastes to the active field; tab/shift-tab move between
    # fields whatever the field (up/down too when the field doesn't use them),
    # skipping notes. Moving off a field closes its open Select.
    #
    # Submit: ctrl+s anywhere, or enter walking past the last field (a field
    # answering submitted/selected, or ignoring enter, advances; a submitted
    # value, by key or click, becomes the field's value). Validation
    # runs on submit: a required value must not be blank (nil, whitespace,
    # empty, false); `validate` follows Charming's contract — nil/true valid,
    # false "invalid", an Array of messages, anything else one message — and
    # gets the value the form submits: a picked Select option or Autocomplete
    # suggestion as the app gave it, maybe not valid UTF-8 (scrub it before a
    # regex, which raises ArgumentError on invalid bytes). Errors
    # (comma-joined) show next to the labels and the form stays open (Result.handled); on
    # success → Result.submitted({name => value}). Escape → Result.cancelled
    # (unless the active field consumes it, e.g. an open Select); so does a
    # field answering cancelled (an Autocomplete's escape).
    #
    # Wire with: on_submit :form_slot, :save / on_cancel :form_slot, :close.
    # Give the pane with `rect(at)` (the form's x, y and width): it grows while
    # a Select is open, and the options go above the field when the screen has no
    # room for them below. A pane from `height` keeps them below. The form clips
    # itself to the area it gets, and covers all of it while open.
    class Form < Component
      INPUT_INDENT = 2

      def initialize(fields:, **assigns)
        super(**assigns)
        # field_value reads value or selected_option: without either the form only fails on submit.
        fields.each do |field|
          input = field[:input]
          next if input.nil? || input.respond_to?(:value) || input.respond_to?(:selected_option)

          raise ArgumentError, "form field #{field[:name].inspect}: #{input.class} has no value " \
            "(fields take TextInput, TextArea, Select, Autocomplete, Form::Confirm, Form::Multiselect)"
        end
        @fields = fields
        @active = focusable_indices.first || 0
        @errors = {}
        @form_top = 0 # pane-local row the fields start on, as last drawn
        @list_rows = nil # pane-local rows of the options above the active field and of the field, as last drawn
      end

      attr_reader :fields, :errors

      def active_index
        @active
      end

      # True while the active field's dropdown (a Select) is open: the form
      # then grows past its closed height, over what lies below.
      def open?
        active_input.respond_to?(:open?) && active_input.open?
      end

      def values
        fields.filter_map { |field| [field[:name], field_value(field[:input])] if field[:input] }.to_h
      end

      # Pane height for the view: per field its label, input rows, help line,
      # spacer. An open Select counts its options, listed below the field.
      def height
        fields.sum { |field| field_height(field) }
      end

      # The pane for a form at *at* (its x, y and width): `height` rows, or,
      # when the screen has no room for the open Select's options below the
      # field and more room above (Component.dropdown), the rows of the closed
      # form, plus those the options need past its top. They cover the rows above
      # the field, so no field moves, and the pane ends where the closed one does
      # (at the field at least). The draw of that pane, and the clicks after it,
      # follow the side this picks. The screen comes from the controller to a
      # view's assigns: without it the options stay below.
      def rect(at)
        if open? && @screen_area
          first = [at.y, @screen_area.y].max # a form above the screen draws from its first row
          field_row = at.with(y: first + input_top, height: 1)
          list = Component.rect_above(active_input, field_row, @screen_area)
        end
        return at.with(height: height) unless list

        top = [first, list.y].min
        closed = fields.sum { |field| field_height(field, above: true) }
        bottom = [at.y + closed, field_row.bottom].max
        Component::DropdownAbove.new(x: at.x, y: top, width: at.width, height: bottom - top, field_y: field_row.y)
      end

      def captures_text?
        true
      end

      def handle_key(event)
        key = Charming.key_of(event)
        return submit if key == :s && event.respond_to?(:ctrl) && event.ctrl
        return move_focus((event.respond_to?(:shift) && event.shift) ? -1 : +1) if key == :tab

        result = take(active_input, active_input&.handle_key(event))
        return advance_or_submit if result && (result.submitted? || result.selected?)
        return result if result&.cancelled?
        return Result.handled if result

        case key
        when :down then move_focus(+1)
        when :up then move_focus(-1)
        when :escape then Result.cancelled
        when :enter then advance_or_submit
        end
      end

      def handle_paste(event)
        input = active_input
        input.handle_paste(event) if input.respond_to?(:handle_paste)
        Result.handled
      end

      # Pane-local click: activates the clicked field and forwards the event
      # input-local (label and help rows just activate). The wheel scrolls the
      # field under the pointer without moving the focus.
      def handle_mouse(event)
        return nil unless event.respond_to?(:click?)
        return nil unless event.click? || event.scroll?

        index, row = field_at(event.y)
        return nil unless index

        input = fields[index][:input]
        local = event.with(x: [event.x - INPUT_INDENT, 0].max, y: row || 0)
        return input.handle_mouse(local) if event.scroll?

        activate(index)
        take(input, input.handle_mouse(local)) if row
        Result.handled
      end

      def draw(frame, area)
        Component.cover(frame, area, theme_style(:text)) if open?
        above = open? && area.is_a?(Component::DropdownAbove) # one from before the list closed is a plain pane
        @form_top = 0
        @list_rows = nil
        if above
          field_row = area.field_y - area.y
          @form_top = field_row - input_top
          @list_rows = [field_row - active_input.height + 1, 0].max..field_row
        end
        top = area.y + @form_top
        fields.each_with_index do |field, index|
          active = focused && index == @active
          if field[:input]
            field[:input].focused = active
            field[:input].app_theme = theme
          end
          draw_field(frame, area, field, top, active) if top < area.bottom
          top += field_height(field, above: above)
        end
        draw_list_above(frame, area) if above
      end

      private

      def active_input
        fields.dig(@active, :input)
      end

      def focusable_indices
        fields.each_index.select { |index| fields[index][:input] }
      end

      def move_focus(direction)
        indices = focusable_indices
        return nil if indices.empty?

        activate(indices[((indices.index(@active) || 0) + direction) % indices.length])
      end

      def advance_or_submit
        return submit if @active == focusable_indices.last

        move_focus(+1)
      end

      # A submitted value becomes the field's own: an Autocomplete submits the
      # picked suggestion, while its value is the typed text.
      def take(input, result)
        input.value = result.value if result&.submitted? && input.respond_to?(:value=) && !same?(input.value, result.value)
        result
      end

      # == takes an ASCII name read in a C locale (US-ASCII) for the same typed
      # UTF-8 text: the encoding tells the picked suggestion apart.
      def same?(value, other)
        return value == other unless value.is_a?(String) && other.is_a?(String)

        value == other && value.encoding == other.encoding
      end

      # An open Select must not outlive the focus on its field.
      def activate(index)
        close_dropdowns unless index == @active
        @active = index
        Result.handled
      end

      def close_dropdowns
        fields.each do |field|
          input = field[:input]
          input.close if input.respond_to?(:open?) && input.open?
        end
      end

      def submit
        close_dropdowns
        @errors = fields.each_with_object({}) do |field, errors|
          messages = field_errors(field)
          errors[field[:name]] = messages.join(", ") unless messages.empty?
        end
        # Like Charming's focus_first_error: the user lands on what needs fixing.
        invalid = fields.index { |field| @errors.key?(field[:name]) }
        return activate(invalid) if invalid

        Result.submitted(values)
      end

      # A blank required field skips its validator.
      def field_errors(field)
        return [] unless field[:input]

        value = field_value(field[:input])
        return ["required"] if field[:required] && blank?(value)

        case (result = field[:validate]&.call(value))
        when nil, true then []
        when false then ["invalid"]
        when Array then result.map { |message| Ansi.utf8(message.to_s) }
        else [Ansi.utf8(result.to_s)]
        end
      end

      # Charming's blank (nil, whitespace, empty collections), plus false: a
      # required Confirm must be checked. Text reads as UTF-8 (Ansi.utf8): strip
      # raises on a Latin-1 file name picked in a Select or an Autocomplete.
      def blank?(value)
        return true if value.nil? || value == false
        return Ansi.utf8(value).strip.empty? if value.is_a?(String)

        value.respond_to?(:empty?) && value.empty?
      end

      def field_value(input)
        input.respond_to?(:value) ? input.value : input.selected_option
      end

      # Rows from the form's top to the active field's input: the fields before
      # it, and its label.
      def input_top
        fields.first(@active).sum { |field| field_height(field) } + 1
      end

      # Label, input rows, help line, spacer; a note: its lines and the spacer.
      def field_height(field, above: false)
        return [field[:note].to_s.lines.length, 1].max + 1 unless field[:input]

        input_rows(field, above: above) + (field[:help] ? 3 : 2)
      end

      # *above*: the options of an open input lie over the rows above it, and it
      # keeps the rows it has while closed.
      def input_rows(field, above: false)
        input = field[:input]
        if input.respond_to?(:open?) && input.open?
          above ? field[:rows] || 1 : input.height
        else
          field[:rows] || (input.respond_to?(:height) ? input.height : 1)
        end
      end

      # Pane-local row → [field index, input-local row or nil on the label and
      # help rows]; nil on notes, spacers, and past the last field. Options listed
      # above their field, as last drawn, take their rows from the fields they cover.
      def field_at(y)
        return [@active, y - @list_rows.begin] if @list_rows&.cover?(y)

        top = @form_top
        fields.each_with_index do |field, index|
          row = y - top
          top += field_height(field, above: @list_rows)
          next if y >= top
          return nil if row.negative? || y == top - 1 || !field[:input]
          return [index, nil] if @list_rows && index == @active # its own row is in @list_rows, any more (rows:) are blank

          return [index, (row - 1 if row.between?(1, input_rows(field)))]
        end
        nil
      end

      # The active field's input in its own DropdownAbove, over the whole width
      # of the rows it takes: no letter of the labels under it shows beside it.
      def draw_list_above(frame, area)
        rows = Component.visible_area(area.with(y: area.y + @list_rows.begin, height: @list_rows.size), area)
        Component.cover(frame, rows, theme_style(:text))
        pane = rows.with(x: area.x + INPUT_INDENT, width: [area.width - INPUT_INDENT, 0].max)
        active_input.draw(frame, pane) unless pane.empty?
      end

      def draw_field(frame, area, field, top, active)
        input = field[:input]
        return paint(frame, Ansi.utf8(field[:note].to_s), clip(area, area.x, top, area.width, field_height(field) - 1)) unless input

        paint(frame, label_line(field, active), clip(area, area.x, top, area.width, 1))
        above = @list_rows && input.equal?(active_input) # draw_list_above draws it, over the fields before it
        rows = input_rows(field, above: above)
        rect = clip(area, area.x + INPUT_INDENT, top + 1, area.width - INPUT_INDENT, rows)
        input.draw(frame, rect) if rect && !above
        return unless field[:help]

        help = clip(area, area.x + INPUT_INDENT, top + 1 + rows, area.width - INPUT_INDENT, 1)
        paint(frame, Ansi.paragraph_text(field[:help]), help, theme_style(:muted, {fg: :dark_gray}))
      end

      def paint(frame, text, rect, style = nil)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: text, style: style), rect) if rect
      end

      # The part of a field's rect inside the form's area, or nil: the form never
      # paints outside its pane nor hands an input a negative width.
      def clip(area, x, y, width, height)
        rect = RatatuiRuby::Layout::Rect.new(x: x, y: y, width: [width, 0].max, height: height).intersection(area)
        rect unless rect.nil? || rect.empty?
      end

      def label_line(field, active)
        label = Ansi.utf8("#{field[:label] || Charming::Internal::Inflections.humanize(Ansi.utf8(field[:name]))}#{" *" if field[:required]}")
        spans = [RatatuiRuby::Text::Span.new(content: label, style: (focus_style if active))]
        error = errors[field[:name]]
        spans << RatatuiRuby::Text::Span.new(content: "  ✗ #{error}", style: theme_style(:warn, {fg: :yellow})) if error
        RatatuiRuby::Text::Line.new(spans: spans)
      end
    end

    # The field inputs Charming's Form has and the other components don't.
    class Form
      # Boolean input, like Charming's Form::Confirm: "[x]" or "[ ]". Space or a
      # click toggles, y/right checks, n/left unchecks. A required Confirm must
      # be checked.
      class Confirm < Component
        attr_accessor :value

        def initialize(value: false, **assigns)
          super(**assigns)
          @value = value
        end

        def handle_key(event)
          case Charming.key_of(event)
          when :space then self.value = !value
          when :y, :right then self.value = true
          when :n, :left then self.value = false
          else return nil
          end
          Result.handled
        end

        def handle_mouse(event)
          return nil unless event.respond_to?(:click?) && event.click?

          self.value = !value
          Result.handled
        end

        def draw(frame, area)
          frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: value ? "[x]" : "[ ]", **focus_kwargs), area)
        end
      end

      # Multiple choice, like Charming's Form::Multiselect: one "[x] option"
      # row per option. up/down (k/j), home/end and the wheel move, space or a
      # click toggles (at most max_selections checked); enter is left to the Form.
      # value: the checked options in option order. height: one row per
      # option; a field given fewer rows scrolls.
      class Multiselect < Component
        def initialize(options:, selected_indices: [], max_selections: nil, label: :to_s.to_proc, **assigns)
          super(**assigns)
          @options = options
          @checked = selected_indices.map(&:to_i).uniq.select { |index| index.between?(0, options.length - 1) }
          @max_selections = max_selections
          @label = label
          @state = RatatuiRuby::ListState.new(options.empty? ? nil : 0)
        end

        attr_reader :options

        def value
          @checked.sort.map { |index| options[index] }
        end

        def height
          options.length
        end

        def handle_key(event)
          case Charming.key_of(event)
          when :space then toggle(@state.selected)
          when :up, :k then highlight(@state.selected.to_i - 1)
          when :down, :j then highlight(@state.selected.to_i + 1)
          when :home then highlight(0)
          when :end then highlight(options.length - 1)
          end
        end

        # Pane-local click toggles the option under the pointer (scroll-aware).
        def handle_mouse(event)
          return highlight(@state.selected.to_i + ((event.button_name == :scroll_up) ? -1 : 1)) if event.respond_to?(:scroll?) && event.scroll?
          return nil unless event.respond_to?(:click?) && event.click?

          index = @state.offset + event.y
          return nil if index >= options.length

          highlight(index)
          toggle(index)
        end

        def draw(frame, area)
          items = options.each_with_index.map do |option, index|
            "#{@checked.include?(index) ? "[x]" : "[ ]"} #{Ansi.utf8(@label.call(option).to_s)}"
          end
          List.rewind(@state, options.length, area.height)
          frame.render_stateful_widget(
            RatatuiRuby::Widgets::List.new(items: items, highlight_symbol: "> ", **focus_kwargs(:highlight_style)),
            area, @state
          )
        end

        private

        def highlight(index)
          @state.select(index.clamp(0, options.length - 1)) unless options.empty?
          Result.handled
        end

        def toggle(index)
          if @checked.include?(index)
            @checked.delete(index)
          elsif index && (@max_selections.nil? || @checked.length < @max_selections)
            @checked << index
          end
          Result.handled
        end
      end
    end
  end
end
