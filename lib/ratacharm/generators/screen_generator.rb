# frozen_string_literal: true

require "ripper"

module Ratacharm
  module Generators
    # `ratacharm generate screen NAME`: Charming's vertical slice (state,
    # controller, view, specs, route, palette command) with a Ratacharm
    # draw-based view. The generated ApplicationController includes
    # Ratacharm::Shell, which draws the palette over every screen.
    class ScreenGenerator < Charming::Generators::ScreenGenerator
      include TemplateOverrides
      include ModuleNameCheck

      # The view reads the state through an assign named after the screen
      # (`home.title` inside draw(frame, area)), so the name cannot be a public
      # method of every object (display, hash..., and in a database app those
      # ActiveSupport adds: presence, try), a View method, private ones
      # included (theme_style), a parameter of draw, nor a keyword (case, self).
      def initialize(name, args, **options)
        super
        load_active_record
        method = self.name.snake_name.to_sym
        view_methods = Ratacharm::View::RESERVED + Ratacharm::View.instance_methods(false) + Ratacharm::View.private_instance_methods(false)
        reason =
          if view_methods.include?(method) then "a Ratacharm::View method"
          elsif Object.method_defined?(method) then "#{Object.instance_method(method).owner}##{method}, a method of every Ruby object"
          elsif %i[frame area].include?(method) then "a parameter of the view's draw(frame, area)"
          elsif Ripper.lex(method.to_s).dig(0, 1) == :on_kw then "a Ruby keyword"
          end
        raise Charming::Generators::Error, "Invalid screen name: #{method} is #{reason}; choose another name" if reason
      end

      private

      # A database app runs with ActiveRecord loaded (config/database.rb), so
      # the name check sees the methods it adds to every object.
      def load_active_record
        require "active_record" if File.exist?(File.join(destination, "config/database.rb"))
      rescue LoadError
        nil # run outside the app's bundle: check without them
      end

      # The controller draws a Ratacharm view instead of rendering a string view.
      # The view lives under the resource module (Home::ShowView), so qualify it.
      # The state accessor ends in _state: a screen named session, focus or quit
      # would otherwise replace the controller's own method.
      def controller_body
        "    def show\n" \
          "      draw #{name.class_name}::ShowView.new(#{name.snake_name}: #{name.snake_name}_state)\n" \
          "    end\n" \
          "\n" \
          "    private\n" \
          "\n" \
          "    def #{name.snake_name}_state\n" \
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

      # The controller spec checks the drawn title.
      def spec_controller = super.gsub("__TITLE__", name.class_name)
    end
  end
end
