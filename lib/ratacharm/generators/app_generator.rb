# frozen_string_literal: true

module Ratacharm
  module Generators
    # `ratacharm new NAME`: Charming's app skeleton minus the string-view layout,
    # with ratacharm wiring (executable, root file, ApplicationController, Gemfile).
    class AppGenerator < Charming::Generators::AppGenerator
      include TemplateOverrides

      private

      # Same skeleton without app/views/layouts — Ratacharm views draw widgets,
      # they are not wrapped in a string layout.
      def file_templates
        super.reject { |_path, template, _exec| template == "app/layout.template" }
      end

      # The generated app depends on ratacharm (which brings charming + ratatui_ruby).
      def gemspec_dependencies
        "\n  spec.add_dependency \"ratacharm\"#{database_dependencies}\n"
      end

      def gemspec_attributes
        super.sub("A Charming terminal user interface.", "A Ratacharm terminal user interface.")
      end
    end
  end
end
