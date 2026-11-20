# frozen_string_literal: true

module Ratacharm
  module Generators
    # `ratacharm generate controller NAME [ACTIONS]`: Charming's generator whose
    # actions draw the matching Ratacharm view (`generate view NAME ACTION`), so
    # it refuses the names and actions `generate view` refuses.
    class ControllerGenerator < Charming::Generators::ControllerGenerator
      include ModuleNameCheck
      include ActionNameCheck

      private

      def action_method(action)
        "    def #{action}\n" \
          "      draw #{name.class_name}::#{Charming::Internal::Inflections.camelize(action)}View.new\n" \
          "    end\n"
      end
    end
  end
end
