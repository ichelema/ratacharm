# frozen_string_literal: true

module Ratacharm
  module Generators
    # `ratacharm new NAME`: Charming's app skeleton minus the string-view layout,
    # with ratacharm wiring (executable, root file, ApplicationController, Gemfile,
    # spec_helper with Ratacharm::TestHelper).
    class AppGenerator < Charming::Generators::AppGenerator
      include TemplateOverrides

      ROOT = File.expand_path("../../..", __dir__)

      private

      # Same skeleton without app/views/layouts — Ratacharm views draw widgets,
      # they are not wrapped in a string layout. The layout was the only file in
      # app/views, and Zeitwerk refuses a missing root directory: keep it.
      def file_templates
        super.map do |path, template, executable|
          (template == "app/layout.template") ? ["app/views/.keep", "app/keep.template", false] : [path, template, executable]
        end
      end

      # The app codes against both APIs. Keeping the "charming" line also lets
      # Charming's `db:install` add its dependencies (it inserts after that line).
      def gemspec_dependencies
        "\n  spec.add_dependency \"charming\"\n  spec.add_dependency \"ratacharm\"#{database_dependencies}\n"
      end

      def gemspec_attributes
        super.sub("A Charming terminal user interface.", "A Ratacharm terminal user interface.")
      end

      def database_setup
        super.sub("charming db:setup", "ratacharm db:setup")
      end

      def app_template_tokens
        super.merge(local_gems: local_gems)
      end

      # Gems running from a checkout (outside every Gem path) get a `path:` entry,
      # so the new app bundles against the same code — ratacharm is not on
      # rubygems.org yet.
      def local_gems
        roots = {"ratacharm" => ROOT, "charming" => Gem.loaded_specs["charming"]&.full_gem_path}
        lines = roots.filter_map do |gem, root|
          %(gem "#{gem}", path: #{root.inspect}) if root && Gem.path.none? { |dir| root.start_with?(File.join(dir, "")) }
        end
        lines.empty? ? "" : "\n# Local checkouts this app was generated from.\n#{lines.join("\n")}\n"
      end
    end
  end
end
