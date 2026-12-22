# frozen_string_literal: true

require "delegate"
require_relative "../ratacharm"
require_relative "generators"

module Ratacharm
  # CLI for the `ratacharm` executable: Charming's CLI with Ratacharm generators
  # for everything that touches the view layer (new, screen, component, view,
  # controller, layout). `model` is Charming's generator that also refuses the
  # constants the app's views cannot share (file, version, ratacharm…, and the
  # name of a screen's views). Migrations, `console` and `db:*` are
  # view-agnostic and stay Charming's.
  class CLI < Charming::CLI
    NEW_USAGE = "Usage: ratacharm new NAME [--database sqlite3] [--force]"

    GENERATORS = {
      "screen" => Generators::ScreenGenerator,
      "component" => Generators::ComponentGenerator,
      "view" => Generators::ViewGenerator,
      "controller" => Generators::ControllerGenerator,
      "model" => Generators::ModelGenerator,
      "layout" => Generators::LayoutGenerator
    }.freeze

    # What tells an app's root from another gem's checkout.
    APP_FILES = %w[config/routes.rb app/controllers/application_controller.rb].freeze

    # Charming's CLI and generators print their errors through err.puts, naming
    # their own executable ("Usage: charming generate screen NAME", "Run
    # `charming db:install sqlite3` first.") and "a Charming app root".
    class OwnName < SimpleDelegator
      def puts(*lines) = super(*lines.map { |line| own_name(line.to_s) })

      private

      def own_name(line)
        line.sub(/\AUsage: charming /, "Usage: ratacharm ").gsub("`charming ", "`ratacharm ").sub("Charming app root", "Ratacharm app root")
      end
    end

    private

    def err = OwnName.new(super)

    # Charming's generators and db:install take any directory with a *.gemspec
    # for an app, and find out halfway, with files already written.
    def require_app_root(what)
      return if APP_FILES.all? { |path| File.file?(File.join(pwd, path)) }

      raise Charming::Generators::Error, "Run this #{what} from a Ratacharm app root"
    end

    def generator(...)
      require_app_root("generator")
      super
    end

    def database(command, args)
      require_app_root("command") if command == "db:install"
      super
    end

    def new_app(args)
      force = args.delete("--force")
      database = extract_database(args)
      name = args.fetch(0) { raise Charming::Generators::Error, NEW_USAGE }
      raise Charming::Generators::Error, NEW_USAGE if args.length > 1

      Generators::AppGenerator.new(name, out: out, destination: pwd, force: force, database: database).generate
      0
    end

    def generator_class(type) = GENERATORS.fetch(type) { super }

    def usage(status)
      err.puts <<~USAGE
        Usage:
          ratacharm new NAME [--database sqlite3] [--force]
          ratacharm generate screen|component|view|controller|model|migration NAME [args] [--force]
          ratacharm generate layout [--style sidebar] [--force]
          ratacharm console
          ratacharm db:install sqlite3 | db:COMMAND (setup, migrate, rollback, seed, status, … as in charming)
      USAGE
      status
    end
  end
end
