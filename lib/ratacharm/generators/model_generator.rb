# frozen_string_literal: true

module Ratacharm
  module Generators
    # `ratacharm generate model NAME [name:type ...]`: Charming's generator that
    # refuses the constants ModuleNameCheck refuses (file, version, ratacharm…)
    # and the name of a screen's views. The model's class shares the app's
    # namespace with the module of those views.
    class ModelGenerator < Charming::Generators::ModelGenerator
      include ModuleNameCheck

      private

      # The views of a screen (app/views/note/, or note_2/ for note2) open the
      # model's class as a module, a generated NoteController draws
      # Note::ShowView, and of two files of one constant (app/views/note.rb,
      # lib/demo/application.rb) the loader reads one. The model's own
      # app/models/NAME.rb is no clash: --force rewrites it.
      def clashing_path
        Dir.glob("app/views/*/", base: destination).sort.find { |path| same_constant?(path) } ||
          constant_files.reject { |path| own_model?(path) }.first ||
          Dir.glob("app/controllers/*.rb", base: destination).sort.find { |path| same_constant?(path, "#{name.class_name}Controller") }
      end

      # The same file, also under another case on Windows (TASK.rb), in the
      # model's directory: a link from lib/demo/task.rb is another app file. Not
      # ApplicationRecord, the base of every model: --force would rewrite it as
      # `class ApplicationRecord < ApplicationRecord`.
      def own_model?(path)
        name.class_name != "ApplicationRecord" && File.dirname(path) == File.dirname(model_path) &&
          File.identical?(File.join(destination, path), File.join(destination, model_path))
      end
    end
  end
end
