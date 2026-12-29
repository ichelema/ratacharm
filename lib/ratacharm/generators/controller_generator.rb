# frozen_string_literal: true

module Ratacharm
  module Generators
    # `ratacharm generate controller NAME [ACTIONS]`: Charming's generator whose
    # actions draw the matching Ratacharm view (`generate view NAME ACTION`), so
    # it refuses the names and actions `generate view` refuses.
    class ControllerGenerator < Charming::Generators::ControllerGenerator
      include ModuleNameCheck
      include ActionNameCheck

      # The calls that define the methods they name.
      DEFINERS = %i[
        alias_method attr attr_accessor attr_reader def_delegator def_delegators def_instance_delegator
        def_instance_delegators define_method delegate instance_delegate slot
      ].freeze
      # What Charming's libraries add to every object of a running app: not loaded
      # here.
      RUNTIME_METHODS = %w[deep_dup presence to_json to_param to_query to_yaml try].freeze

      # The action is a method of the controller: `def initialize` or `def
      # dispatch` would replace the one Charming calls. Every controller has its
      # own show, which generate writes when no action is named.
      def initialize(name, args, **options)
        super
        (args - ["show"]).each do |action|
          reason =
            if RUNTIME_METHODS.include?(action) then "a method ActiveSupport, json or psych adds to every object of a running app"
            elsif (owner = method_owner(action)) then "#{owner}##{action}, a method of every controller"
            end
          raise Charming::Generators::Error, "Invalid action: #{action} is #{reason}; choose another name" if reason
        end
      end

      private

      def derived_constants = {name.controller_class_name => app_path("app", "controllers")}

      # What a generated controller inherits: the methods the app's
      # ApplicationController defines and those of a new one (Shell declares a slot
      # on it), private ones included (Kernel's open and select too).
      def method_owner(action)
        return "ApplicationController" if application_controller_methods.include?(action)

        base = Class.new(Charming::Controller) { include ControllerHelpers, Shell }
        return unless base.method_defined?(action) || base.private_method_defined?(action)

        base.instance_method(action).owner.name || "ApplicationController"
      end

      # The methods ApplicationController defines (go_to and the sidebar slot, from
      # `generate layout`), read without running the app.
      def application_controller_methods
        file = File.join(destination, "app", "controllers", "application_controller.rb")
        controller_bodies(Prism.parse_file(file).value).flat_map { |body| defined_methods(body) }
      rescue SystemCallError
        []
      end

      def controller_bodies(node)
        return [node.body].compact if node.is_a?(Prism::ClassNode) && node.name == :ApplicationController

        node.compact_child_nodes.flat_map { |child| controller_bodies(child) }
      end

      # A def, an alias or a call that defines methods, also in an `if` or as an
      # argument (`private def x`). Not those of a class inside.
      def defined_methods(node)
        case node
        when Prism::ClassNode, Prism::ModuleNode, Prism::SingletonClassNode then return []
        when Prism::DefNode then return node.receiver ? [] : [node.name.to_s]
        when Prism::AliasMethodNode then names = literals(node.new_name)
        when Prism::CallNode then names = named_methods(node)
        end
        names.to_a + node.compact_child_nodes.flat_map { |child| defined_methods(child) }
      end

      def named_methods(call)
        return [] unless DEFINERS.include?(call.name)

        args = call.arguments&.arguments.to_a
        # Forwardable's `delegate %i[title size] => :@list`; after a name, the hash
        # has options (ActiveSupport's `delegate :title, to: :list`).
        args = args.first.elements.grep(Prism::AssocNode).map(&:key) if args.one? && args.first.is_a?(Prism::KeywordHashNode)
        names = args.flat_map { |arg| literals(arg) }
        # `def_delegator :@list, :size, :count` defines count alone.
        call.name.end_with?("delegator") ? names.last(1) : names
      end

      def literals(node)
        case node
        when Prism::SymbolNode, Prism::StringNode then [node.unescaped]
        when Prism::ArrayNode, Prism::SplatNode then node.compact_child_nodes.flat_map { |child| literals(child) }
        else []
        end
      end

      def action_method(action)
        "    def #{action}\n" \
          "      draw #{name.class_name}::#{Charming::Internal::Inflections.camelize(action)}View.new\n" \
          "    end\n"
      end
    end
  end
end
