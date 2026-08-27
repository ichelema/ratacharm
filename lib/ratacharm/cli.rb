# frozen_string_literal: true

require_relative "../ratacharm"
require_relative "generators"

module Ratacharm
  # CLI for the `ratacharm` executable: `new NAME` and `generate screen NAME`.
  # Other generator types (model, component, …) still come from `charming` —
  # they are view-agnostic where reusable.
  class CLI
    def initialize(out: $stdout, err: $stderr, pwd: Dir.pwd)
      @out = out
      @err = err
      @pwd = pwd
    end

    def call(argv)
      command, *args = argv
      case command
      when "new" then new_app(args)
      when "generate", "g" then generate(args)
      else usage
      end
    rescue Charming::Generators::Error => e
      @err.puts e.message
      1
    end

    private

    def new_app(args)
      force = args.delete("--force") ? true : false
      name = args.shift
      raise Charming::Generators::Error, "Usage: ratacharm new NAME" unless name && args.empty?

      Generators::AppGenerator.new(name, out: @out, destination: @pwd, force: force).generate
      0
    end

    def generate(args)
      force = args.delete("--force") ? true : false
      type, name, *rest = args
      unless type == "screen" && name
        raise Charming::Generators::Error,
          "Usage: ratacharm generate screen NAME (for models/components use `charming generate`)"
      end

      Generators::ScreenGenerator.new(name, rest, out: @out, destination: @pwd, force: force).generate
      0
    end

    def usage
      @err.puts <<~USAGE
        Usage:
          ratacharm new NAME [--force]
          ratacharm generate screen NAME [--force]
      USAGE
      1
    end
  end
end
