# frozen_string_literal: true

# Charming loads its Generators constants via Zeitwerk; requiring "charming"
# (done in lib/ratacharm.rb) is enough to subclass them.
module Ratacharm
  # Ratacharm's generators are Charming's generators with ratatui templates.
  # TemplateOverrides resolves template paths against Ratacharm's own templates
  # first and falls back to Charming's — so only the files that differ
  # (view layer, executable, app chrome) live here.
  module Generators
    TEMPLATES_DIR = File.expand_path("generators/templates", __dir__)

    module TemplateOverrides
      private

      def template_file(relative_path)
        local = File.join(TEMPLATES_DIR, relative_path)
        File.exist?(local) ? local : super
      end
    end

    # A view directory makes a module inside the app's (app/views/ratacharm/ is
    # Demo::Ratacharm), which hides the top-level constant of that name from the
    # generated code (application.rb calls File.expand_path): the app cannot
    # load or draw. The app's loader reads app/views/version/ as its VERSION.
    # A model (app/models/file.rb) defines the same constant, as a class.
    module ModuleNameCheck
      HIDDEN = %w[Charming File Ratacharm RatatuiRuby].freeze
      # The app's loader reads these directories and lib/APP/ into the app's
      # namespace (templates/app/root_file.template).
      APP_DIRS = %w[app/models app/state app/components app/views app/controllers].freeze

      def initialize(...)
        super
        reason =
          if name.snake_name == "version" then "would clash with the app's VERSION"
          elsif HIDDEN.include?(name.class_name) then "would hide #{name.class_name} from the generated code"
          elsif (path = clashing_path) then "would clash with #{path}"
          end
        raise Charming::Generators::Error, "Invalid name: #{name.snake_name} #{reason}; choose another name" if reason
      end

      private

      # A file NAME.rb (app/models/task.rb, lib/demo/application.rb) makes the
      # constant a class: the generated view opens it as a module.
      def clashing_path
        ["lib/#{app_name.snake_name}", *APP_DIRS].map { |dir| File.join(dir, "#{name.snake_name}.rb") }
          .find { |path| File.exist?(File.join(destination, path)) }
      end
    end

    # An ACTION of `generate view` or `generate controller` becomes a file name
    # (app/views/NAME/ACTION_view.rb), a method and a class name: `../x` wrote
    # outside the app, `edit-item` wrote Ruby that does not parse. Charming's CLI
    # passes every argument but --force on, so a mistyped option is an ACTION too.
    module ActionNameCheck
      def initialize(name, args, ...)
        super
        invalid = args.grep_v(Charming::Generators::Name::VALID_NAME).first
        raise Charming::Generators::Error, "Invalid action: #{invalid} (use snake_case, starting with a letter)" if invalid
      end
    end
  end
end

require_relative "generators/app_generator"
require_relative "generators/screen_generator"
require_relative "generators/component_generator"
require_relative "generators/view_generator"
require_relative "generators/controller_generator"
require_relative "generators/model_generator"
require_relative "generators/layout_generator"
