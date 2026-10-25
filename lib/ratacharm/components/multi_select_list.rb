# frozen_string_literal: true

require_relative "list"

module Ratacharm
  module Components
    # A List with a checkbox per row, mirroring Charming's MultiSelectList: rows
    # read "[x] label" / "[ ] label" behind List's "> " highlight. Navigation is
    # List's (up/k, down/j, page up/down, home/end, the wheel); space toggles the
    # highlighted item, never past `max_selections:` (nil = no cap), and enter →
    # Result.submitted(selected_items), the checked items in list order (even
    # none). A click moves the highlight to the clicked row and toggles it.
    # Toggles and moves return Result.handled.
    #
    # `selected_indices:` seeds the checks, dropping out-of-range ones;
    # selected_indices lists them in toggle order, as indices into the full
    # items, so the checks stay on their items while List's `filter:` narrows
    # the rows. items= keeps the checks that still point inside the new items.
    # Rows are List's (`label:`, tabs, styled labels), and so is the highlight.
    #
    #   slot(:langs) { Ratacharm::Components::MultiSelectList.new(items: %w[ruby rust go], max_selections: 2) }
    #   on_submit :langs, :chosen # chosen(items)
    class MultiSelectList < List
      def initialize(items:, selected_indices: [], max_selections: nil, **options)
        super(items: items, **options)
        @selected_indices = selected_indices.to_a.map(&:to_i).uniq.select { |index| index.between?(0, items.length - 1) }
        @max_selections = max_selections
      end

      attr_reader :selected_indices

      def items=(items)
        super
        @selected_indices = selected_indices.select { |index| index < items.length }
      end

      def selected_items
        selected_indices.sort.map { |index| @source[index] }
      end

      def handle_key(event)
        case Charming.key_of(event)
        when :space then toggle
        when :enter then Result.submitted(selected_items)
        else super
        end
      end

      def handle_mouse(event)
        result = super
        (result && event.click?) ? toggle : result
      end

      private

      # List's row behind its checkbox; a styled label keeps its spans.
      def row(item, index)
        boxed(selected_indices.include?(source_index(index)) ? "[x] " : "[ ] ", super)
      end

      def boxed(box, label)
        case label
        when RatatuiRuby::Widgets::ListItem then label.with(content: boxed(box, label.content))
        when RatatuiRuby::Text::Line then label.with(spans: [RatatuiRuby::Text::Span.new(content: box), *label.spans])
        when RatatuiRuby::Text::Span then RatatuiRuby::Text::Line.new(spans: [RatatuiRuby::Text::Span.new(content: box), label])
        else box + label.to_s
        end
      end

      def toggle
        index = selected_index && source_index(selected_index)
        if selected_indices.include?(index)
          selected_indices.delete(index)
        elsif index && (@max_selections.nil? || selected_indices.length < @max_selections)
          selected_indices << index
        end
        Result.handled
      end
    end
  end
end
