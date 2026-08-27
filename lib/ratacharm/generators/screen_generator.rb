# frozen_string_literal: true

module Ratacharm
  module Generators
    # `ratacharm generate screen NAME`: Charming's vertical slice (state,
    # controller, view, specs, route) with a Ratacharm draw-based view and no
    # command-palette insertion (the palette is a Charming-view feature).
    class ScreenGenerator < Charming::Generators::ScreenGenerator
      include TemplateOverrides

      private

      # The controller draws a Ratacharm view instead of rendering a string view.
      # The view lives under the resource module (Home::ShowView), so qualify it.
      def controller_body
        "    def show\n" \
          "      draw #{name.class_name}::ShowView.new(#{name.snake_name}: #{name.snake_name})\n" \
          "    end\n" \
          "\n" \
          "    private\n" \
          "\n" \
          "    def #{name.snake_name}\n" \
          "      state(:#{name.snake_name}, #{name.class_name}State)\n" \
          "    end"
      end

      # The view namespace must be visible from the controller body above.
      def view
        render_template("screen/view.rb.template",
          app_class: app_name.class_name,
          resource_module: name.class_name,
          screen_name: name.snake_name)
      end

      # No command palette in Ratacharm apps (Shell::Palette is Charming-view-based).
      def insert_command = nil
    end
  end
end
