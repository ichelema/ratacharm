# frozen_string_literal: true

module Ratacharm
  module Generators
    # `ratacharm generate controller NAME [ACTIONS]`: Charming's generator whose
    # actions draw the matching Ratacharm view (`generate view NAME ACTION`), so
    # it refuses the names and actions `generate view` refuses.
    class ControllerGenerator < Charming::Generators::ControllerGenerator
      include ModuleNameCheck
      include ActionNameCheck

      # The action is a method of the controller: `def initialize` or `def
      # dispatch` would replace the one Charming calls.
      def initialize(name, args, **options)
        super
        args.each do |action|
          next unless (owner = method_owner(action))

          raise Charming::Generators::Error,
            "Invalid action: #{action} is #{owner}##{action}, a method of every controller; choose another name"
        end
      end

      private

      def derived_constants = {name.controller_class_name => app_path("app", "controllers")}

      # What a generated controller inherits, in lookup order: the methods of the
      # app's ApplicationController, of its mixins and of Charming's controller,
      # private ones included (Kernel's open and select too).
      def method_owner(action)
        return "ApplicationController" if application_controller_methods.include?(action.to_sym)

        [Ratacharm::Shell, Ratacharm::ControllerHelpers, Charming::Controller]
          .find { |mod| mod.method_defined?(action) || mod.private_method_defined?(action) }&.instance_method(action)&.owner
      end

      # The methods ApplicationController defines (go_to, from `generate layout`),
      # read without running the app.
      def application_controller_methods
        app = Prism.parse_file(File.join(destination, "app", "controllers", "application_controller.rb")).value
        controller = app.breadth_first_search { |node| node.is_a?(Prism::ClassNode) && node.name == :ApplicationController }
        nodes = controller&.body&.compact_child_nodes.to_a
        # In `private def x` the def is an argument of a call.
        nodes += nodes.grep(Prism::CallNode).flat_map { |call| call.arguments&.arguments.to_a }
        nodes.grep(Prism::DefNode).reject(&:receiver).map(&:name)
      rescue SystemCallError
        []
      end

      def action_method(action)
        "    def #{action}\n" \
          "      draw #{name.class_name}::#{Charming::Internal::Inflections.camelize(action)}View.new\n" \
          "    end\n"
      end
    end
  end
end
