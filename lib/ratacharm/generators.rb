# frozen_string_literal: true

require "prism"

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
    # ApplicationRecord (--database) inherits ActiveRecord::Base inside the app.
    module ModuleNameCheck
      HIDDEN = %w[ActiveRecord Charming File Ratacharm RatatuiRuby].freeze
      # The app's loader inflection (templates/app/root_file.template).
      INFLECTOR = Zeitwerk::Inflector.new.tap { |inflector| inflector.inflect("version" => "VERSION") }

      def initialize(...)
        super
        reason =
          if name.snake_name == "version" then "would clash with the app's VERSION"
          elsif HIDDEN.include?(name.class_name) then "would hide #{name.class_name} from the generated code"
          elsif (path = clashing_path || derived_clash_path) then "would clash with #{path.scrub}"
          end
        raise Charming::Generators::Error, "Invalid name: #{name.snake_name} #{reason}; choose another name" if reason
      end

      private

      # The app's loader reads lib/APP/ and the app/ directories into the app's
      # namespace (templates/app/root_file.template). A file there that names the
      # same constant (app/models/task.rb, or task2.rb for task_2) makes it a
      # class, which the generated view opens as a module. A file that opens the
      # constant as a module is an explicit namespace, not a clash.
      def clashing_path
        constant_files.find { |path| !namespace_module?(path) }
      end

      # The other classes the generator writes (NAMEState, NAMEController), each
      # with its file.
      def derived_constants = {}

      # A file that takes the constant of such a class, or a directory whose
      # files open it as a module. The generator's own file is no clash, unless
      # it declares a module; once it exists, a directory of its name holds what
      # the class nests (HomeState::Filter).
      def derived_clash_path
        derived_constants.filter_map { |constant, own|
          constant_files(constant).find { |path| !own_file?(path, own) || namespace_module?(path, constant) } ||
            (constant_dirs(constant).first unless File.exist?(File.join(destination, own)))
        }.first
      end

      def constant_files(constant = name.class_name)
        Dir.glob("{lib/#{app_name.snake_name},app/*}/*.rb", base: destination).sort.select { |path| same_constant?(path, constant) }
      end

      # The loader ignores a directory without Ruby files.
      def constant_dirs(constant)
        Dir.glob("{lib/#{app_name.snake_name},app/*}/*/", base: destination).sort.select do |path|
          same_constant?(path, constant) && Dir.glob("**/*.rb", base: File.join(destination, path)).any?
        end
      end

      # Inflected as the loader does: API_client.rb is ApiClient, version.rb is
      # VERSION. A file name that is not UTF-8 is compared as bytes.
      def same_constant?(path, constant = name.class_name)
        base = File.basename(path, ".rb")
        base = base.b unless base.valid_encoding?
        INFLECTOR.camelize(base, nil) == constant
      end

      # The same file, also under another case on Windows (TASK.rb), in the
      # generator's own directory: a link from another directory is another app
      # file.
      def own_file?(path, own)
        File.dirname(path) == File.dirname(own) && File.identical?(File.join(destination, path), File.join(destination, own))
      end

      # True when the file declares the app's constant as a module, in plain
      # nested modules (`module Demo; module Home`) or as `module Demo::Home`.
      # Prism parses the file without running it. Anything else is taken for a
      # class: an assignment, a syntax error, a path it cannot read.
      def namespace_module?(path, constant = name.class_name)
        result = Prism.parse_file(File.join(destination, path))
        result.success? && module_in?(result.value.statements, [app_name.class_name, constant])
      rescue SystemCallError
        false
      end

      def module_in?(body, parts)
        return true if parts.empty?
        return false unless body.is_a?(Prism::StatementsNode)

        body.body.grep(Prism::ModuleNode).any? do |node|
          declared = node.constant_path.slice.split("::")
          parts.first(declared.size) == declared && module_in?(node.body, parts.drop(declared.size))
        end
      end
    end

    # Charming's generate writes each file as it goes, so a refusal halfway
    # leaves the app half generated. Screen and model generators check each
    # target here, queue the write, and run the queue in order once every check
    # passed. The path and content Charming passes in are used as they are.
    module DeferredWrites
      def generate
        @writes = []
        super
        @writes.each(&:call)
      ensure
        @writes = nil
      end

      private

      def create_file(path, content, executable: false)
        absolute_path = File.join(destination, path)
        raise Charming::Generators::Error, "File already exists: #{path}" if File.exist?(absolute_path) && !force?

        writable =
          if File.exist?(absolute_path)
            File.file?(absolute_path) && File.writable?(absolute_path)
          else
            ancestor = File.dirname(absolute_path)
            ancestor = File.dirname(ancestor) until File.exist?(ancestor)
            File.directory?(ancestor) && File.writable?(ancestor)
          end
        raise Charming::Generators::Error, "Could not write #{path}" unless writable

        @writes << -> { super(path, content, executable: executable) }
      end

      def insert_before_end(path, content, label, end_line)
        relative = relative_path(path)
        raise Charming::Generators::Error, "Missing file: #{relative}" unless File.exist?(path)

        current =
          begin
            File.read(path)
          rescue SystemCallError
            raise Charming::Generators::Error, "Could not update #{relative}"
          end
        return if current.include?(content)

        insertion_index(current.lines, path, end_line)
        raise Charming::Generators::Error, "Could not update #{relative}" unless File.file?(path) && File.writable?(path)

        @writes << -> { super(path, content, label, end_line) }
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
