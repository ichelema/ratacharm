# frozen_string_literal: true

module Ratacharm
  module Components
    # Multi-field form composing the other input components. Fields are hashes:
    #
    #   {name: :title, label: "Title", input: TextInput.new, required: true,
    #    validate: ->(v) { "too short" if v.length < 3 }, rows: 1}
    #
    # `input` is any Ratacharm component with a value (TextInput, TextArea via
    # rows:, Select via selected_option). The form is ONE slot: it routes keys,
    # mouse, and pastes to the active field, tab/shift-tab (and up/down when the
    # field doesn't use them) move between fields.
    #
    # Submit: ctrl+s anywhere, or enter walking past the last field (a field
    # answering submitted/selected advances). Validation runs on submit —
    # errors show next to the labels and the form stays open (Result.handled);
    # on success → Result.submitted({name => value}). Escape → Result.cancelled
    # (unless the active field consumes it, e.g. an open Select).
    #
    # Wire with: on_submit :form_slot, :save / on_cancel :form_slot, :close.
    # Size the pane with `form.height` (grows while a Select is open).
    class Form < Component
      INPUT_INDENT = 2

      def initialize(fields:, **assigns)
        super(**assigns)
        @fields = fields
        @active = 0
        @errors = {}
      end

      attr_reader :fields, :errors

      def active_index
        @active
      end

      def values
        fields.to_h { |field| [field[:name], field_value(field[:input])] }
      end

      # Pane height for the view: label + input rows + spacer per field.
      def height
        fields.sum { |field| input_rows(field) + 2 }
      end

      def captures_text?
        input = active_input
        input.respond_to?(:captures_text?) && input.captures_text?
      end

      def handle_key(event)
        return submit if event.respond_to?(:ctrl) && event.ctrl && Charming.key_of(event) == :s

        result = active_input.handle_key(event)
        return advance_or_submit if result && (result.submitted? || result.selected?)
        return Result.handled if result

        case Charming.key_of(event)
        when :tab then event.shift ? focus_prev : focus_next
        when :down then focus_next
        when :up then focus_prev
        when :escape then Result.cancelled
        when :enter then submit
        end
      end

      def handle_paste(event)
        active_input.handle_paste(event) if active_input.respond_to?(:handle_paste)
        Result.handled
      end

      # Pane-local click: activates the clicked field and forwards the event
      # field-local (label row just activates).
      def handle_mouse(event)
        return nil unless event.respond_to?(:click?) && event.click?

        hit = field_at(event.y)
        return nil unless hit

        index, local_y = hit
        @active = index
        return Result.handled unless local_y

        fields[index][:input].handle_mouse(
          event.with(x: [event.x - INPUT_INDENT, 0].max, y: local_y)
        )
        Result.handled
      end

      def draw(frame, area)
        y = area.y
        fields.each_with_index do |field, index|
          active = focused && index == @active
          field[:input].focused = active
          frame.render_widget(
            RatatuiRuby::Widgets::Paragraph.new(
              text: field_label(field), **(active ? {style: FOCUS_STYLE} : {})
            ),
            RatatuiRuby::Layout::Rect.new(x: area.x, y: y, width: area.width, height: 1)
          )
          rows = input_rows(field)
          field[:input].draw(
            frame,
            RatatuiRuby::Layout::Rect.new(
              x: area.x + INPUT_INDENT, y: y + 1,
              width: area.width - INPUT_INDENT, height: rows
            )
          )
          y += rows + 2
        end
      end

      private

      def active_input
        fields[@active][:input]
      end

      def input_rows(field)
        input = field[:input]
        return 1 + input.options.length if input.respond_to?(:open?) && input.open?

        field[:rows] || 1
      end

      # Pane-local row → [field_index, input-local row or nil for the label].
      def field_at(y)
        offset = 0
        fields.each_with_index do |field, index|
          rows = input_rows(field)
          return [index, nil] if y == offset
          return [index, y - offset - 1] if y.between?(offset + 1, offset + rows)

          offset += rows + 2
        end
        nil
      end

      def field_label(field)
        label = +"#{field[:label] || field[:name]}#{" *" if field[:required]}"
        error = errors[field[:name]]
        label << "  ✗ #{error}" if error
        label
      end

      def field_value(input)
        input.respond_to?(:value) ? input.value : input.selected_option
      end

      def advance_or_submit
        return submit if @active == fields.length - 1

        focus_next
      end

      def focus_next
        @active = (@active + 1) % fields.length
        Result.handled
      end

      def focus_prev
        @active = (@active - 1) % fields.length
        Result.handled
      end

      def submit
        @errors = validate_all
        return Result.handled unless @errors.empty?

        Result.submitted(values)
      end

      def validate_all
        fields.each_with_object({}) do |field, errors|
          value = field_value(field[:input])
          if field[:required] && value.to_s.strip.empty?
            errors[field[:name]] = "required"
          elsif field[:validate] && (message = field[:validate].call(value))
            errors[field[:name]] = message
          end
        end
      end
    end
  end
end
