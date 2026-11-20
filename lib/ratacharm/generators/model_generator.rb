# frozen_string_literal: true

module Ratacharm
  module Generators
    # `ratacharm generate model NAME [name:type ...]`: Charming's generator with
    # the names `generate screen` refuses. The model's class shares the app's
    # namespace with the module of a screen's views.
    class ModelGenerator < Charming::Generators::ModelGenerator
      include ModuleNameCheck

      private

      # The views of a screen (app/views/note/) open the model's class as a
      # module. The model's own app/models/NAME.rb is no clash: --force rewrites it.
      def clashing_path
        path = File.join("app", "views", name.snake_name)
        "#{path}/" if Dir.exist?(File.join(destination, path))
      end
    end
  end
end
