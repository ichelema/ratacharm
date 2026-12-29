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
      include DeferredWrites

      # The view reads the state through an assign named after the screen
      # (`home.title` inside draw(frame, area)), so the name cannot be one of
      # Ruby's own public methods of every object (display, hash; the view reads
      # over those a library adds, like ActiveSupport's presence), a private
      # one the view cannot read over (singleton_method_added, initialize_copy),
      # a View method, private ones included (theme_style), a parameter of
      # draw, nor a keyword (case, self). The controller's <name>_state accessor
      # cannot replace a Charming::Controller method.
      def initialize(name, args, **options)
        super
        method = self.name.snake_name.to_sym
        accessor = :"#{method}_state"
        view_methods = Ratacharm::View::RESERVED + Ratacharm::View.instance_methods(false) + Ratacharm::View.private_instance_methods(false)
        unread_private = Object.private_method_defined?(method) && !Ratacharm::View.object_private?(method)
        reason =
          if view_methods.include?(method) then "a Ratacharm::View method"
          elsif Ratacharm::View.ruby_method?(method) || unread_private then "#{Object.instance_method(method).owner}##{method}, a method of every Ruby object"
          elsif %i[frame area].include?(method) then "a parameter of the view's draw(frame, area)"
          elsif Ripper.lex(method.to_s).dig(0, 1) == :on_kw then "a Ruby keyword"
          elsif Charming::Controller.method_defined?(accessor) || Charming::Controller.private_method_defined?(accessor)
            "a name whose accessor #{accessor} would replace #{Charming::Controller.instance_method(accessor).owner}##{accessor}"
          end
        raise Charming::Generators::Error, "Invalid screen name: #{method} is #{reason}; choose another name" if reason
      end

      private

      def derived_constants
        {"#{name.class_name}State" => state_path, name.controller_class_name => controller_path}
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
