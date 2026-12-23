# frozen_string_literal: true

module Ratacharm
  module Components
    # Current page over a collection, drawn as a compact indicator: dots
    # ("○ ● ○", the default) or `format: :arabic` ("2/3"). Pages are 0-based;
    # an empty collection still has one page. Slice the collection for a List
    # or Table with `page_items`; `page=` and `total=` clamp the page. Dots
    # suit a few pages: past the pane's width the current dot is cut off, so
    # use :arabic when there may be many.
    #
    # handle_key: left/h / right/l turn the page → Result.changed(page), or
    # Result.handled at the first/last page.
    # handle_mouse: a click on a dot (dots format) turns to that page, same
    # Results; gaps and the arabic format return nil.
    #
    # Result.changed needs no handler: Charming re-renders with the default
    # action, so the next show reads the new page.
    #
    #   slot(:pager) { Ratacharm::Components::Paginator.new(total: entries.size, per_page: 10) }
    #
    #   def show = draw(ShowView.new(pager: pager, rows: pager.page_items(entries)))
    #
    # The indicator takes the focus style while focused.
    class Paginator < Component
      ACTIVE_DOT = "●"
      INACTIVE_DOT = "○"
      GAP = " "

      def initialize(total:, per_page:, page: 0, format: :dots, **assigns)
        super(**assigns)
        @total = [total.to_i, 0].max
        @per_page = [per_page.to_i, 1].max
        @format = format
        self.page = page
      end

      attr_reader :page, :per_page, :total

      def page=(page)
        @page = page.to_i.clamp(0, page_count - 1)
      end

      def total=(total)
        @total = [total.to_i, 0].max
        self.page = page
      end

      # The number of pages, at least 1.
      def page_count
        [(total.to_f / per_page).ceil, 1].max
      end
      alias_method :pages, :page_count

      def page_items(items)
        items[page * per_page, per_page] || []
      end

      # Advances one page, clamped at the last. Returns self.
      def next_page
        self.page = page + 1
        self
      end

      # Steps back one page, clamped at the first. Returns self.
      def prev_page
        self.page = page - 1
        self
      end

      def handle_key(event)
        case Charming.key_of(event)
        when :left, :h then turn { prev_page }
        when :right, :l then turn { next_page }
        end
      end

      def handle_mouse(event)
        return nil unless @format == :dots && event.respond_to?(:click?) && event.click? && event.y.zero?

        index, column = event.x.divmod(RatatuiRuby::Text.width(INACTIVE_DOT + GAP))
        return nil unless column.zero? && index < page_count

        turn { self.page = index }
      end

      def draw(frame, area)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: indicator, **focus_kwargs), area)
      end

      private

      def indicator
        return "#{page + 1}/#{page_count}" if @format == :arabic

        Array.new(page_count) { |index| (index == page) ? ACTIVE_DOT : INACTIVE_DOT }.join(GAP)
      end

      # Result.changed(page) when the block moved the page, Result.handled otherwise.
      def turn
        before = page
        yield
        (page == before) ? Result.handled : Result.changed(page)
      end
    end
  end
end
