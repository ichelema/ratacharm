# frozen_string_literal: true

require "spec_helper"
require "ratacharm/generators"
require "bundler"
require "open3"
require "stringio"
require "tmpdir"

RSpec.describe "ratacharm generators" do
  around do |example|
    Dir.mktmpdir("ratacharm") { |dir| @tmp = dir and example.run }
  end

  let(:out) { StringIO.new }

  def generate_app(**options)
    Ratacharm::Generators::AppGenerator.new("demo", out: out, destination: @tmp, **options).generate
    File.join(@tmp, "demo")
  end

  def read(app, path) = File.read(File.join(app, path), encoding: "UTF-8")

  # Every file and directory of the app with its bytes, to compare a refused
  # generator's work with the app it found.
  def app_tree(app)
    Dir.glob("#{app}/**/*", File::FNM_DOTMATCH).to_h do |path|
      [path, File.file?(path) ? File.binread(path) : nil]
    end
  end

  def generate_in(dir)
    FileUtils.mkdir_p(dir)
    Ratacharm::Generators::AppGenerator.new("demo", out: out, destination: dir).generate
    File.join(dir, "demo")
  end

  it "generates an app wired to Ratacharm, without the string layout" do
    app = generate_app

    expect(read(app, "exe/demo")).to include("Ratacharm.run(Demo::Application.new)")
    expect(read(app, "lib/demo.rb")).to include('require "ratacharm"')
    expect(read(app, "demo.gemspec")).to include('spec.add_dependency "charming"')
      .and include('spec.add_dependency "ratacharm"')
    expect(read(app, "app/controllers/application_controller.rb")).to include("Ratacharm::ControllerHelpers")
      .and include("include Ratacharm::Shell").and include(%(key "ctrl+p", :open_palette))
    expect(read(app, "spec/spec_helper.rb")).to include("config.include Ratacharm::TestHelper")
    expect(read(app, "config/routes.rb")).to include("ratacharm generate screen NAME")
    expect(File.exist?(File.join(app, "app/views/layouts/application_layout.rb"))).to be false
    expect(File.exist?(File.join(app, "app/views/.keep"))).to be true # Zeitwerk needs the directory
  end

  # Loads the app from the files `gem build` packages: the regular ones of the
  # gemspec's list. In a child process, which keeps Demo out of this one, and
  # without `gem build`, which asks for the pass phrase of a signing key in ~/.gem.
  def load_package(app, constant)
    script = <<~SCRIPT
      require "fileutils"
      package, constant = ARGV
      Gem::Specification.load("demo.gemspec").files.select { |path| File.file?(path) }.each do |path|
        FileUtils.mkdir_p(File.dirname(File.join(package, path)))
        FileUtils.cp(path, File.join(package, path))
      end
      require File.join(package, "lib/demo.rb")
      print Object.const_get(constant)
    SCRIPT
    lib = File.join(Ratacharm::Generators::AppGenerator::ROOT, "lib")
    output, error, status = Open3.capture3(RbConfig.ruby, "-I", lib, "-e", script, Dir.mktmpdir("package", @tmp), constant, chdir: app)
    status.success? ? output : error
  end

  # The gemspec's glob skips app/components/.keep and app/views/.keep: the
  # installed app raised Zeitwerk::Error on the directory it did not find.
  it "generates an app that loads from its packaged files, before and after the first view and component" do
    app = generate_app
    expect(load_package(app, "Demo::ApplicationController")).to eq("Demo::ApplicationController")

    Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app).generate
    expect(load_package(app, "Demo::Home::ShowView")).to eq("Demo::Home::ShowView")

    Ratacharm::Generators::ComponentGenerator.new("counter", [], out: out, destination: app).generate
    expect(load_package(app, "Demo::CounterComponent")).to eq("Demo::CounterComponent")
  end

  # A root route beside the screen's own one was a second Home row in the sidebar.
  it "guides to the first screen as the home one, without a root route" do
    app = generate_app
    readme = File.read(File.expand_path("../README.md", __dir__), encoding: "UTF-8")

    guides = [readme[/^## Quick start$.*?(?=^## )/m], read(app, "README.md"), read(app, "config/routes.rb")]
    guides.each do |guide|
      expect(guide.gsub(/\s+(# )?/, " ")).to include("opens on the first screen")
      expect(guide).not_to match(/\broot "/)
    end
    # Without a screen the app shows Charming's welcome, which suggests a root route.
    run = %r{(?:exec |exe/)(?:myapp|demo)\b}
    guides.first(2).each do |guide|
      before, after = guide.split("bundle exec ratacharm generate screen home\n", 2)
      expect(before).not_to match(run)
      expect(after).to match(run)
    end
  end

  it "points the Gemfile at the checkouts ratacharm and charming run from" do
    allow(Gem).to receive(:path).and_return([]) # charming may be an installed gem on this host
    gemfile = read(generate_app, "Gemfile")

    expect(gemfile).to include(%(gem "ratacharm", path: #{Ratacharm::Generators::AppGenerator::ROOT.inspect}))
    expect(gemfile).to include(%(gem "charming", path: #{Gem.loaded_specs["charming"].full_gem_path.inspect}))
  end

  it "leaves installed gems to the gemspec" do
    roots = [Ratacharm::Generators::AppGenerator::ROOT, Gem.loaded_specs["charming"].full_gem_path]
    allow(Gem).to receive(:path).and_return(roots.map { |root| File.dirname(root) })

    expect(read(generate_app, "Gemfile")).not_to include("path:")
  end

  it "generates a database app that points at ratacharm's db commands" do
    app = generate_app(database: "sqlite3")

    expect(read(app, "demo.gemspec")).to include('spec.add_dependency "ratacharm"')
      .and include('spec.add_dependency "activerecord"')
    expect(read(app, "README.md")).to include("bundle exec ratacharm db:setup", "bundle exec ratacharm generate layout")
    expect(File.exist?(File.join(app, "config/database.rb"))).to be true
  end

  def new_app(name) = Ratacharm::Generators::AppGenerator.new(name, out: out, destination: @tmp)

  # file and set are core classes only, socket, json and yaml are files on the
  # load path only: each one exercises a single rule.
  it "refuses an app name that is a gem of the app, a top-level constant or a library on the load path" do
    {
      "ratacharm" => "would clash with the ratacharm gem the app depends on",
      "charming" => "would clash with the charming gem the app depends on",
      "file" => "would clash with the top-level File",
      "set" => "would clash with the top-level Set",
      "monitor" => "would clash with the top-level Monitor",
      "time" => "would clash with the top-level Time",
      "logger" => "would clash with the top-level Logger",
      "timeout" => "would clash with the top-level Timeout",
      "json" => 'would hide the library of require "json"',
      "socket" => 'would hide the library of require "socket"',
      "yaml" => 'would hide the library of require "yaml"'
    }.each do |name, reason|
      expect { new_app(name) }.to raise_error(Charming::Generators::Error, "Invalid name: #{name} #{reason}; choose another name")
    end
  end

  # After `gem install ratacharm` the app's development gems need not be loaded
  # nor on the load path, and Activerecord or Sqlite3 are not their constants.
  # activesupport and activemodel (Charming's) never are: their require is
  # active_support, and the app's bundle looped between the two gems.
  it "refuses the gems the generated app declares, without looking at the load path" do
    allow($LOAD_PATH).to receive(:resolve_feature_path).and_return(nil)

    %w[activerecord sqlite3 rake activesupport activemodel].each do |name|
      expect { new_app(name) }.to raise_error(Charming::Generators::Error, /\AInvalid name: #{name} would clash with the #{name} gem/)
    end
  end

  # A CLI without bundler has neither activerecord nor the gems Ruby moved out
  # of the stdlib on its load path: active_record broke the require of
  # config/database.rb, and lib/csv.rb hid the csv gem the app adds.
  it "refuses ActiveRecord and Ruby's bundled gems, without looking at the load path" do
    allow($LOAD_PATH).to receive(:resolve_feature_path).and_return(nil)

    expect { new_app("active_record") }.to raise_error(Charming::Generators::Error, /\AInvalid name: active_record would clash with the top-level ActiveRecord/)
    %w[csv ostruct benchmark].each do |name|
      expect { new_app(name) }.to raise_error(Charming::Generators::Error, /\AInvalid name: #{name} would hide the library of require "#{name}"/)
    end
    expect { new_app("demo") }.not_to raise_error
  end

  it "generates a screen with a draw-based view, a route, and a palette command" do
    app = generate_app
    Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app).generate

    expect(read(app, "app/controllers/home_controller.rb")).to include("draw Home::ShowView.new(home: home_state)")
    expect(read(app, "app/views/home/show_view.rb")).to include("Ratacharm::View").and include("def draw(frame, area)")
    expect(read(app, "spec/controllers/home_controller_spec.rb")).to include('expect(screen_text(view)).to include("Home")')
    expect(read(app, "config/routes.rb")).to include('screen :home, "home#show"')
    expect(read(app, "app/controllers/application_controller.rb")).to include(%(command "Home" do\n      navigate :home))
  end

  it "refuses screen names the generated view cannot read" do
    app = generate_app

    # display is Ruby's in C, tap in <internal:kernel>.
    %w[display tap].each do |name|
      expect { Ratacharm::Generators::ScreenGenerator.new(name, [], out: out, destination: app) }
        .to raise_error(Charming::Generators::Error, /#{name} is Kernel##{name}, a method of every Ruby object/)
    end
    # Private methods the view does not read over (View.object_private? is
    # false): draw called them without their argument.
    {"initialize_copy" => "Kernel", "initialize_dup" => "Kernel", "initialize_clone" => "Kernel",
     "singleton_method_added" => "BasicObject", "singleton_method_removed" => "BasicObject",
     "singleton_method_undefined" => "BasicObject"}.each do |name, owner|
      expect { Ratacharm::Generators::ScreenGenerator.new(name, [], out: out, destination: app) }
        .to raise_error(Charming::Generators::Error, /#{name} is #{owner}##{name}, a method of every Ruby object/)
    end
    # panes is reserved (View::RESERVED) without being a View method.
    %w[draw theme theme_style paint_background panes].each do |name|
      expect { Ratacharm::Generators::ScreenGenerator.new(name, [], out: out, destination: app) }
        .to raise_error(Charming::Generators::Error, /#{name} is a Ratacharm::View method/)
    end
    # The view reads `name.title` inside draw(frame, area): frame.title raised,
    # and `case.title` did not even parse.
    {"frame" => "a parameter of the view's draw", "area" => "a parameter of the view's draw",
     "case" => "a Ruby keyword", "self" => "a Ruby keyword"}.each do |name, reason|
      expect { Ratacharm::Generators::ScreenGenerator.new(name, [], out: out, destination: app) }
        .to raise_error(Charming::Generators::Error, /#{name} is #{reason}/)
    end
  end

  # A library can add public methods to every object at runtime (ActiveSupport's
  # presence, once a --database app loads ActiveRecord): the view reads its
  # assign over them, so the name works whether or not the library is loaded here.
  # A gem can add them to Kernel too (module Kernel; def helper): View.new
  # refused the assign at runtime.
  it "accepts screen names a library adds to every object" do
    app = generate_app
    Object.define_method(:presence) { self } # what ActiveSupport adds
    Kernel.define_method(:gem_helper) { self }

    %w[presence gem_helper].each do |name|
      expect { Ratacharm::Generators::ScreenGenerator.new(name, [], out: out, destination: app) }.not_to raise_error
    end
  ensure
    Object.remove_method(:presence)
    Kernel.remove_method(:gem_helper)
  end

  # The view reads over Kernel's private methods (test, format), and session is
  # a Controller method the _state accessor leaves alone.
  it "accepts screen names the view reads and the controller keeps" do
    app = generate_app

    %w[home session test format].each do |name|
      expect { Ratacharm::Generators::ScreenGenerator.new(name, [], out: out, destination: app) }.not_to raise_error
    end
  end

  # The controller reads the state through a private <name>_state accessor,
  # which replaced Charming::Controller's own with_dispatch_state and component_state.
  it "refuses screen names whose state accessor replaces a controller method" do
    app = generate_app

    %w[with_dispatch component].each do |name|
      expect { Ratacharm::Generators::ScreenGenerator.new(name, [], out: out, destination: app) }
        .to raise_error(Charming::Generators::Error, /#{name} is a name whose accessor #{name}_state would replace Charming::Controller\S*##{name}_state/)
    end
  end

  # app/views/ratacharm/ defines Demo::Ratacharm, and inside `module Demo` the
  # generated code's Ratacharm::View resolves to it: the app cannot load (the
  # same for File in application.rb). The app's loader reads app/views/version/
  # as its VERSION string. A controller draws views that cannot exist. A model
  # class (app/models/file.rb) defines the same constant.
  it "refuses screen, view, controller and model names whose constant breaks the app" do
    app = generate_app

    reasons = {"ratacharm" => "would hide Ratacharm", "ratatui_ruby" => "would hide RatatuiRuby",
               "charming" => "would hide Charming", "file" => "would hide File", "active_record" => "would hide ActiveRecord",
               "version" => "would clash with the app's VERSION"}
    reasons.each do |name, reason|
      [Ratacharm::Generators::ScreenGenerator, Ratacharm::Generators::ViewGenerator, Ratacharm::Generators::ControllerGenerator,
        Ratacharm::Generators::ModelGenerator].each do |generator|
        expect { generator.new(name, [], out: out, destination: app) }
          .to raise_error(Charming::Generators::Error, /#{name} #{reason}/)
      end
    end
    expect { Ratacharm::Generators::ViewGenerator.new("home", ["file"], out: out, destination: app) }.not_to raise_error
  end

  # The app's loader reads lib/demo/ and every app/ directory into Demo: with
  # app/models/task.rb, Demo::Task is a class, and the view module of a screen,
  # view or controller named task fails with "Task is not a module". task_ and
  # task_2 name the constants of task.rb and task2.rb, api_client the loader's
  # ApiClient of API_client.rb.
  it "refuses screen, view and controller names an app class already uses" do
    app = generate_app
    generators = [Ratacharm::Generators::ScreenGenerator, Ratacharm::Generators::ViewGenerator, Ratacharm::Generators::ControllerGenerator]

    clashes = %w[app/models app/state app/components app/views app/controllers app/services lib/demo].map { |dir| ["task", "#{dir}/task.rb"] } +
      [%w[task_ app/models/task.rb], %w[task_2 app/models/task2.rb], %w[task2 app/models/task_2.rb], %w[api_client app/state/API_client.rb]]
    clashes.each do |name, path|
      FileUtils.mkdir_p(File.join(app, File.dirname(path)))
      File.write(File.join(app, path), "")
      generators.each do |generator|
        expect { generator.new(name, [], out: out, destination: app) }
          .to raise_error(Charming::Generators::Error, "Invalid name: #{name} would clash with #{path}; choose another name")
      end
      File.delete(File.join(app, path))
    end
    expect { Ratacharm::Generators::ViewGenerator.new("application", [], out: out, destination: app) }
      .to raise_error(Charming::Generators::Error, %r{application would clash with lib/demo/application\.rb})
    # The loader reads lib/demo/version.rb as VERSION, not Version; a file name
    # that is not UTF-8 names no constant of these.
    File.write(File.join(app.b, "app/state", "citt\xE0_state.rb".b), "")
    %w[home settings version_].product(generators).each do |name, generator|
      expect { generator.new(name, [], out: out, destination: app) }.not_to raise_error
    end
  end

  # A file that declares the constant as a module is an explicit namespace the
  # generated view, screen or controller reopens. Prism parses it, never runs
  # it. The app loads the namespace file beside the generated view directory.
  it "accepts an app file that opens the constant as a module, and the app loads" do
    types = %w[view screen controller]
    ["module Demo\n  module Home\n  end\nend\n", "module Demo::Home\nend\n"].each_with_index do |source, index|
      types.each do |type|
        app = generate_in(File.join(@tmp, "namespace#{index}-#{type}"))
        File.write(File.join(app, "app/views/home.rb"), source)

        generator, constant =
          case type
          when "view"
            [Ratacharm::Generators::ViewGenerator.new("home", ["edit"], out: out, destination: app), "Demo::Home::EditView"]
          when "screen"
            [Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app), "Demo::Home::ShowView"]
          when "controller"
            [Ratacharm::Generators::ControllerGenerator.new("home", [], out: out, destination: app), "Demo::HomeController"]
          end
        generator.generate

        expect(load_package(app, constant)).to eq(constant)
      end
    end
  end

  # Every file of the constant must be the module; a module beside a class is a
  # clash, at the class file.
  it "accepts the name when every app file of its constant declares the module" do
    app = generate_app
    source = "module Demo\n  module Home\n  end\nend\n"
    File.write(File.join(app, "app/components/home.rb"), "module Demo\n  module Home\n    module ShowView\n    end\n  end\nend\n")
    File.write(File.join(app, "app/state/home.rb"), source)

    expect { Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app) }.not_to raise_error

    File.write(File.join(app, "app/state/home.rb"), "class Home < Something\nend\n")
    [Ratacharm::Generators::ScreenGenerator, Ratacharm::Generators::ViewGenerator, Ratacharm::Generators::ControllerGenerator].each do |generator|
      expect { generator.new("home", [], out: out, destination: app) }
        .to raise_error(Charming::Generators::Error, "Invalid name: home would clash with app/state/home.rb; choose another name")
    end
  end

  # A class, an assignment, an empty file, a syntax error, a module reached
  # through a singleton class or a conditional, another namespace, a directory
  # named home.rb or an unreadable file: none opens the constant as the app's
  # namespace.
  it "refuses screen, view and controller names an app file declares in any other way than a module" do
    sources = {
      "class" => "module Demo\n  class Home\n  end\nend\n",
      "class path" => "class Demo::Home\nend\n",
      "class with a module in its text" => "module Demo\n  # module Home\n  class Home\n    TEXT = <<~TEXT\nmodule Demo\n  module Home\n  end\nend\n    TEXT\n  end\nend\n",
      "Class.new" => "module Demo\n  Home = Class.new\nend\n",
      "Module.new" => "module Demo\n  Home = Module.new\nend\n",
      "empty file" => "",
      "syntax error" => "module Demo\n  module Home\n",
      "empty app module" => "module Demo\nend\n",
      "singleton class" => "module Demo\n  class << self\n    module Home\n    end\n  end\nend\n",
      "conditional" => "module Demo\n  if true\n    module Home\n    end\n  end\nend\n",
      "another namespace" => "module Other\n  module Home\n  end\nend\n"
    }
    sources.each_with_index do |(label, source), index|
      app = generate_in(File.join(@tmp, "refused#{index}"))
      File.write(File.join(app, "app/views/home.rb"), source)
      [Ratacharm::Generators::ScreenGenerator, Ratacharm::Generators::ViewGenerator, Ratacharm::Generators::ControllerGenerator].each do |generator|
        expect { generator.new("home", [], out: out, destination: app) }
          .to raise_error(Charming::Generators::Error, "Invalid name: home would clash with app/views/home.rb; choose another name"), label
      end
    end
  end

  it "refuses an app file that is a directory named home.rb" do
    app = generate_app
    FileUtils.mkdir_p(File.join(app, "app/views/home.rb"))

    expect { Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app) }
      .to raise_error(Charming::Generators::Error, "Invalid name: home would clash with app/views/home.rb; choose another name")
  end

  it "refuses an unreadable app file of the name" do
    skip "root reads every file" if Process.uid.zero? || Gem.win_platform?
    app = generate_app
    path = File.join(app, "app/views/home.rb")
    File.write(path, "module Demo\n  module Home\n  end\nend\n")
    File.chmod(0o000, path)
    expect { Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app) }
      .to raise_error(Charming::Generators::Error, "Invalid name: home would clash with app/views/home.rb; choose another name")
  ensure
    File.chmod(0o644, path) if path && File.exist?(path)
  end

  # `generate screen NAME` also defines NAMEState and NAMEController, and
  # `generate controller NAME` NAMEController: an app file of those constants
  # is a clash, a module file too. The generator's own file is not.
  it "refuses screen and controller names whose derived classes an app file uses" do
    app = generate_app
    FileUtils.mkdir_p(File.join(app, "app/models"))
    File.write(File.join(app, "app/models/game_state.rb"), "class GameState < ApplicationRecord\nend\n")
    expect { Ratacharm::Generators::ScreenGenerator.new("game", [], out: out, destination: app) }
      .to raise_error(Charming::Generators::Error, "Invalid name: game would clash with app/models/game_state.rb; choose another name")

    File.write(File.join(app, "app/views/puzzle_controller.rb"), "module Demo\n  module PuzzleController\n  end\nend\n")
    expect { Ratacharm::Generators::ScreenGenerator.new("puzzle", [], out: out, destination: app) }
      .to raise_error(Charming::Generators::Error, "Invalid name: puzzle would clash with app/views/puzzle_controller.rb; choose another name")
    expect { Ratacharm::Generators::ControllerGenerator.new("puzzle", [], out: out, destination: app) }
      .to raise_error(Charming::Generators::Error, "Invalid name: puzzle would clash with app/views/puzzle_controller.rb; choose another name")
  end

  # A directory of a derived constant that holds Ruby files opens that
  # constant as a module: a clash. An empty directory is not (Zeitwerk ignores
  # it).
  it "refuses a name whose derived class directory holds Ruby files, and accepts an empty one" do
    app = generate_app
    FileUtils.mkdir_p(File.join(app, "app/views/board_state/deep"))
    expect { Ratacharm::Generators::ScreenGenerator.new("board", [], out: out, destination: app) }.not_to raise_error

    File.write(File.join(app, "app/views/board_state/deep/filter.rb"), "class Filter\nend\n")
    expect { Ratacharm::Generators::ScreenGenerator.new("board", [], out: out, destination: app) }
      .to raise_error(Charming::Generators::Error, "Invalid name: board would clash with app/views/board_state/; choose another name")

    File.delete(File.join(app, "app/views/board_state/deep/filter.rb"))
    FileUtils.mkdir_p(File.join(app, "app/views/board_controller"))
    File.write(File.join(app, "app/views/board_controller/filter.rb"), "class Filter\nend\n")
    expect { Ratacharm::Generators::ScreenGenerator.new("board", [], out: out, destination: app) }
      .to raise_error(Charming::Generators::Error, "Invalid name: board would clash with app/views/board_controller/; choose another name")
    expect { Ratacharm::Generators::ControllerGenerator.new("board", [], out: out, destination: app) }
      .to raise_error(Charming::Generators::Error, "Invalid name: board would clash with app/views/board_controller/; choose another name")

    FileUtils.mkdir_p(File.join(app, "app/state/panel_state"))
    File.write(File.join(app, "app/state/panel_state/filter.rb"), "class Filter\nend\n")
    expect { Ratacharm::Generators::ScreenGenerator.new("panel", [], out: out, destination: app) }
      .to raise_error(Charming::Generators::Error, "Invalid name: panel would clash with app/state/panel_state/; choose another name")

    FileUtils.mkdir_p(File.join(app, "lib/demo/panel_controller"))
    File.write(File.join(app, "lib/demo/panel_controller/filter.rb"), "class Filter\nend\n")
    expect { Ratacharm::Generators::ControllerGenerator.new("panel", [], out: out, destination: app) }
      .to raise_error(Charming::Generators::Error, "Invalid name: panel would clash with lib/demo/panel_controller/; choose another name")
  end

  # The screen's own state and controller files are not a clash: --force
  # rewrites them, and a directory of the state constant beside the own class
  # file is an explicit namespace with it.
  it "regenerates a screen and a controller whose own files exist, and keeps the own class beside a directory of its constant" do
    app = generate_app
    Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app).generate
    FileUtils.mkdir_p(File.join(app, "app/state/home_state"))
    File.write(File.join(app, "app/state/home_state/filter.rb"), "class HomeState\nend\n")

    expect { Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app, force: true).generate }
      .not_to raise_error
    expect { Ratacharm::Generators::ControllerGenerator.new("home", [], out: out, destination: app, force: true).generate }
      .not_to raise_error
    expect { Ratacharm::Generators::ViewGenerator.new("home", ["edit"], out: out, destination: app).generate }
      .not_to raise_error
  end

  it "refuses a screen or a controller whose own file declares the constant as a module" do
    app = generate_app
    state = File.join(app, "app/state/home_state.rb")
    File.write(state, "module Demo\n  module HomeState\n  end\nend\n")
    expect { Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app, force: true) }
      .to raise_error(Charming::Generators::Error, "Invalid name: home would clash with app/state/home_state.rb; choose another name")
    File.delete(state)

    File.write(File.join(app, "app/controllers/home_controller.rb"), "module Demo\n  module HomeController\n  end\nend\n")
    expect { Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app, force: true) }
      .to raise_error(Charming::Generators::Error, "Invalid name: home would clash with app/controllers/home_controller.rb; choose another name")
    expect { Ratacharm::Generators::ControllerGenerator.new("home", [], out: out, destination: app, force: true) }
      .to raise_error(Charming::Generators::Error, "Invalid name: home would clash with app/controllers/home_controller.rb; choose another name")
  end

  # The inverse: the model opens as a class the module of a screen's views (a
  # controller draws them), and of two files of one constant the loader reads one. Its own
  # app/models/NAME.rb is no clash, so --force regenerates the model.
  it "refuses a model named after a view module or an app file, and regenerates its own model with --force" do
    app = generate_app(database: "sqlite3")
    Ratacharm::Generators::ScreenGenerator.new("note", [], out: out, destination: app).generate
    Ratacharm::Generators::ScreenGenerator.new("note_2", [], out: out, destination: app).generate
    Ratacharm::Generators::ControllerGenerator.new("draft", [], out: out, destination: app).generate
    File.write(File.join(app, "app/views/memo.rb"), "")

    expect { Ratacharm::Generators::ModelGenerator.new("note", ["body:string"], out: out, destination: app) }
      .to raise_error(Charming::Generators::Error, "Invalid name: note would clash with app/views/note/; choose another name")
    expect { Ratacharm::Generators::ModelGenerator.new("note2", ["body:string"], out: out, destination: app) }
      .to raise_error(Charming::Generators::Error, "Invalid name: note2 would clash with app/views/note_2/; choose another name")
    expect { Ratacharm::Generators::ModelGenerator.new("draft", ["body:string"], out: out, destination: app) }
      .to raise_error(Charming::Generators::Error, "Invalid name: draft would clash with app/controllers/draft_controller.rb; choose another name")
    expect { Ratacharm::Generators::ModelGenerator.new("memo", ["body:string"], out: out, destination: app) }
      .to raise_error(Charming::Generators::Error, "Invalid name: memo would clash with app/views/memo.rb; choose another name")
    expect { Ratacharm::Generators::ModelGenerator.new("application", ["body:string"], out: out, destination: app) }
      .to raise_error(Charming::Generators::Error, %r{application would clash with lib/demo/application\.rb})
    expect { Ratacharm::Generators::ModelGenerator.new("application_record", ["body:string"], out: out, destination: app, force: true) }
      .to raise_error(Charming::Generators::Error, %r{application_record would clash with app/models/application_record\.rb})
    Ratacharm::Generators::ModelGenerator.new("task", ["title:string"], out: out, destination: app).generate
    # TASK.rb is task.rb on Windows; here a hard link makes it the same file.
    task, upper = %w[task TASK].map { |base| File.join(app, "app/models/#{base}.rb") }
    File.link(task, upper) unless File.exist?(upper)
    # A link from another directory is another app file, which --force must not rewrite.
    File.link(task, File.join(app, "lib/demo/task.rb"))
    expect { Ratacharm::Generators::ModelGenerator.new("task", ["title:string"], out: out, destination: app, force: true) }
      .to raise_error(Charming::Generators::Error, %r{task would clash with lib/demo/task\.rb})
    File.delete(File.join(app, "lib/demo/task.rb"))
    expect { Ratacharm::Generators::ModelGenerator.new("task", ["title:string"], out: out, destination: app, force: true).generate }
      .not_to raise_error
  end

  # The model generator refuses any file declaring the constant as a module,
  # its own model file with --force included: --force would rewrite a namespace
  # as a class. Its own class file, an assignment included, is regenerated.
  it "refuses a model whose own file declares the constant as a module, and regenerates its own class with --force" do
    app = generate_app(database: "sqlite3")
    model = File.join(app, "app/models/home.rb")
    File.write(model, "module Demo\n  module Home\n  end\nend\n")

    expect { Ratacharm::Generators::ModelGenerator.new("home", [], out: out, destination: app, force: true) }
      .to raise_error(Charming::Generators::Error, "Invalid name: home would clash with app/models/home.rb; choose another name")

    File.write(model, "Home = Class.new(ApplicationRecord)\n")
    expect { Ratacharm::Generators::ModelGenerator.new("home", ["title:string"], out: out, destination: app, force: true).generate }
      .not_to raise_error
    expect(read(app, "app/models/home.rb")).to include("class Home < ApplicationRecord")
  end

  # An ACTION becomes a file name (app/views/NAME/ACTION_view.rb), a method and a
  # class name: ../ wrote outside the app, edit-item, 1st and a mistyped option
  # wrote Ruby that does not parse.
  it "refuses view and controller actions that are not snake_case names" do
    app = generate_app

    %w[../../../../escaped tmp/abs /tmp/abs edit-item 1st --bogus].each do |action|
      [Ratacharm::Generators::ViewGenerator, Ratacharm::Generators::ControllerGenerator].each do |generator|
        expect { generator.new("home", [action], out: out, destination: app) }
          .to raise_error(Charming::Generators::Error, /\AInvalid action: #{Regexp.escape(action)} /)
      end
    end
    expect { Ratacharm::Generators::ControllerGenerator.new("settings", %w[show edit-item], out: out, destination: app) }
      .to raise_error(Charming::Generators::Error, /Invalid action: edit-item /)
    expect { Ratacharm::Generators::ViewGenerator.new("home", ["user_settings"], out: out, destination: app) }.not_to raise_error
  end

  # A controller action is a `def ACTION` in a class that inherits Charming's
  # controller with Ratacharm's mixins: it would replace a method every
  # controller has, Kernel's private methods included.
  it "refuses controller actions that are methods of every controller" do
    app = generate_app
    {
      "initialize" => "Charming::Controller",
      "render" => "Charming::Controller",
      "navigate" => "Charming::Controller",
      "send" => "Kernel",
      "open" => "Kernel",
      "select" => "Kernel",
      "print" => "Kernel",
      "draw" => "Ratacharm::ControllerHelpers",
      "component_for" => "Ratacharm::ControllerHelpers",
      "ratacharm_compose" => "Ratacharm::ControllerHelpers",
      "open_palette" => "Ratacharm::Shell",
      "screen_exited" => "Ratacharm::Shell"
    }.each do |action, owner|
      expect { Ratacharm::Generators::ControllerGenerator.new("settings", [action], out: out, destination: app) }
        .to raise_error(Charming::Generators::Error,
          "Invalid action: #{action} is #{owner}##{action}, a method of every controller; choose another name")
    end

    %w[show edit user_settings].each do |action|
      expect { Ratacharm::Generators::ControllerGenerator.new("settings", [action], out: out, destination: app) }.not_to raise_error
    end
  end

  # ApplicationController's own instance methods (go_to from generate layout)
  # are read with Prism, without loading the app; a missing, unreadable or
  # unparsable file defines none. `def self.x` and another class's defs are
  # not its instance methods.
  it "refuses controller actions that ApplicationController defines, read with Prism" do
    app = generate_app
    Ratacharm::Generators::LayoutGenerator.new("application", [], out: out, destination: app).generate
    expect { Ratacharm::Generators::ControllerGenerator.new("settings", ["go_to"], out: out, destination: app) }
      .to raise_error(Charming::Generators::Error,
        "Invalid action: go_to is ApplicationController#go_to, a method of every controller; choose another name")

    File.write(File.join(app, "app/controllers/application_controller.rb"), <<~RUBY)
      module Demo
        class ApplicationController < Charming::Controller
          private

          def hidden_action; end
          private def inline_action; end
          def self.class_action; end

          class Helper
            def helper_action; end
          end
        end
      end
    RUBY
    %w[hidden_action inline_action].each do |action|
      expect { Ratacharm::Generators::ControllerGenerator.new("settings", [action], out: out, destination: app) }
        .to raise_error(Charming::Generators::Error, /#{action} is ApplicationController##{action}, a method of every controller/)
    end
    %w[class_action helper_action].each do |action|
      expect { Ratacharm::Generators::ControllerGenerator.new("settings", [action], out: out, destination: app) }.not_to raise_error
    end

    File.write(File.join(app, "app/controllers/application_controller.rb"), "def (\n")
    expect { Ratacharm::Generators::ControllerGenerator.new("settings", ["go_to"], out: out, destination: app) }.not_to raise_error

    File.delete(File.join(app, "app/controllers/application_controller.rb"))
    expect { Ratacharm::Generators::ControllerGenerator.new("settings", ["go_to"], out: out, destination: app) }.not_to raise_error
  end

  # The check is the controller generator's: a view names a file, not a method.
  it "accepts reserved controller method names as view actions" do
    app = generate_app
    %w[initialize send draw open_palette].each do |action|
      expect { Ratacharm::Generators::ViewGenerator.new("home", [action], out: out, destination: app) }.not_to raise_error
    end
  end

  it "generates draw-based components, views, and controllers" do
    app = generate_app
    Ratacharm::Generators::ComponentGenerator.new("counter", [], out: out, destination: app).generate
    Ratacharm::Generators::ViewGenerator.new("home", ["edit"], out: out, destination: app).generate
    Ratacharm::Generators::ControllerGenerator.new("settings", %w[show edit], out: out, destination: app).generate

    expect(read(app, "app/components/counter_component.rb"))
      .to include("class CounterComponent < Ratacharm::Component").and include("def draw(frame, area)")
    expect(read(app, "app/views/home/edit_view.rb"))
      .to include("class EditView < Ratacharm::View").and include("def draw(frame, area)")
    expect(read(app, "app/controllers/settings_controller.rb"))
      .to include("draw Settings::ShowView.new").and include("draw Settings::EditView.new")
  end

  # Charming writes each file as it goes: a refusal halfway left the app half
  # generated. Screen and model generators check every target before writing.
  it "writes the screen files and its route and command in order" do
    app = generate_app
    out.truncate(0)
    out.rewind
    Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app).generate

    expect(out.string.lines.map(&:chomp)).to eq([
      "create app/state/home_state.rb",
      "create app/controllers/home_controller.rb",
      "create app/views/home/show_view.rb",
      "create spec/state/home_state_spec.rb",
      "create spec/controllers/home_controller_spec.rb",
      "create spec/views/home/show_view_spec.rb",
      "insert route config/routes.rb",
      "insert command app/controllers/application_controller.rb"
    ])
  end

  it "writes the model files in order" do
    app = generate_app(database: "sqlite3")
    out.truncate(0)
    out.rewind
    Ratacharm::Generators::ModelGenerator.new("home", ["title:string"], out: out, destination: app).generate

    expect(out.string.lines.map { |line| line.chomp.sub(%r{/\d{14}_}, "/TIMESTAMP_") }).to eq([
      "create app/models/home.rb",
      "create db/migrate/TIMESTAMP_create_homes.rb",
      "create spec/models/home_spec.rb"
    ])
  end

  # The view is the third file: the state and the controller were left behind.
  it "writes nothing when a screen's view already exists" do
    app = generate_app
    Ratacharm::Generators::ViewGenerator.new("home", [], out: out, destination: app).generate
    before = app_tree(app)

    expect { Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app).generate }
      .to raise_error(Charming::Generators::Error, "File already exists: app/views/home/show_view.rb")
    expect(app_tree(app)).to eq(before)
  end

  it "writes nothing when a screen's route or command cannot be inserted, even with --force" do
    {"config/routes.rb" => "Demo::Application.routes {\n}\n",
     "app/controllers/application_controller.rb" => "class Demo::ApplicationController < Charming::Controller\nend\n"}.each do |path, source|
      app = generate_in(File.join(@tmp, File.basename(path, ".rb")))
      Ratacharm::Generators::ViewGenerator.new("home", [], out: out, destination: app).generate
      File.write(File.join(app, "app/views/home/show_view.rb"), "precious\n")
      File.write(File.join(app, path), source)
      before = app_tree(app)

      expect { Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app, force: true).generate }
        .to raise_error(Charming::Generators::Error, "Could not update #{path}")
      File.delete(File.join(app, "app/views/home/show_view.rb"))
      expect { Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app).generate }
        .to raise_error(Charming::Generators::Error, "Could not update #{path}")
      expect(app_tree(app)).to eq(before.except(File.join(app, "app/views/home/show_view.rb")))
    end
  end

  it "writes nothing when the screen's ApplicationController is missing" do
    app = generate_app
    File.delete(File.join(app, "app/controllers/application_controller.rb"))
    before = app_tree(app)

    expect { Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app).generate }
      .to raise_error(Charming::Generators::Error, "Missing file: app/controllers/application_controller.rb")
    expect(app_tree(app)).to eq(before)
  end

  it "writes nothing when a model's spec file already exists" do
    app = generate_app(database: "sqlite3")
    FileUtils.mkdir_p(File.join(app, "spec/models"))
    File.write(File.join(app, "spec/models/home_spec.rb"), "precious\n")
    before = app_tree(app)

    expect { Ratacharm::Generators::ModelGenerator.new("home", ["title:string"], out: out, destination: app).generate }
      .to raise_error(Charming::Generators::Error, "File already exists: spec/models/home_spec.rb")
    expect(app_tree(app)).to eq(before)
  end

  it "writes nothing when a screen's target directory is not writable" do
    skip "root writes every directory" if Process.uid.zero? || Gem.win_platform?
    app = generate_app
    state = File.join(app, "app/state")
    File.chmod(0o555, state)
    before = app_tree(app)
    begin
      expect { Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app).generate }
        .to raise_error(Charming::Generators::Error, "Could not write app/state/home_state.rb")
    ensure
      File.chmod(0o755, state)
    end
    expect(app_tree(app)).to eq(before)
  end

  it "writes nothing when an existing screen file with --force is not writable" do
    skip "root writes every file" if Process.uid.zero? || Gem.win_platform?
    app = generate_app
    Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app).generate
    state = File.join(app, "app/state/home_state.rb")
    File.chmod(0o444, state)
    before = app_tree(app)
    begin
      expect { Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app, force: true).generate }
        .to raise_error(Charming::Generators::Error, "Could not write app/state/home_state.rb")
    ensure
      File.chmod(0o644, state)
    end
    expect(app_tree(app)).to eq(before)
  end

  it "refuses to write over a directory named as a screen target, even with --force" do
    app = generate_app
    FileUtils.mkdir_p(File.join(app, "app/state/home_state.rb"))

    expect { Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app).generate }
      .to raise_error(Charming::Generators::Error, "File already exists: app/state/home_state.rb")
    expect { Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app, force: true).generate }
      .to raise_error(Charming::Generators::Error, "Could not write app/state/home_state.rb")
  end

  it "writes nothing when a file stands where a screen's directory goes" do
    app = generate_app
    File.write(File.join(app, "app/views/home"), "")
    before = app_tree(app)

    expect { Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app).generate }
      .to raise_error(Charming::Generators::Error, "Could not write app/views/home/show_view.rb")
    expect(app_tree(app)).to eq(before)
  end

  it "writes nothing when a screen's route file is unreadable" do
    skip "root reads every file" if Process.uid.zero? || Gem.win_platform?
    app = generate_app
    routes = File.join(app, "config/routes.rb")
    before = app_tree(app)
    File.chmod(0o000, routes)
    begin
      expect { Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app).generate }
        .to raise_error(Charming::Generators::Error, "Could not update config/routes.rb")
    ensure
      File.chmod(0o644, routes)
    end
    expect(app_tree(app)).to eq(before)
  end

  it "writes nothing when a screen's route file is not writable" do
    skip "root writes every file" if Process.uid.zero? || Gem.win_platform?
    app = generate_app
    routes = File.join(app, "config/routes.rb")
    before = app_tree(app)
    File.chmod(0o444, routes)
    begin
      expect { Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app).generate }
        .to raise_error(Charming::Generators::Error, "Could not update config/routes.rb")
    ensure
      File.chmod(0o644, routes)
    end
    expect(app_tree(app)).to eq(before)
  end

  # Content already inserted is a no-op before the end line and writability
  # checks, with and without --force.
  it "adds no route or command already present, even in a read-only file without an end line" do
    skip "root writes every file" if Process.uid.zero? || Gem.win_platform?
    app = generate_app
    Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app).generate
    routes = File.join(app, "config/routes.rb")
    controller = File.join(app, "app/controllers/application_controller.rb")
    routes_content = File.read(routes).lines.reject { |line| line.chomp == "end" }.join
    controller_content = File.read(controller).lines.reject { |line| line.chomp == "  end" }.join
    File.write(routes, routes_content)
    File.write(controller, controller_content)
    generated = %w[
      app/state/home_state.rb app/controllers/home_controller.rb app/views/home/show_view.rb
      spec/state/home_state_spec.rb spec/controllers/home_controller_spec.rb spec/views/home/show_view_spec.rb
    ]
    generated.each { |path| File.delete(File.join(app, path)) }
    File.chmod(0o444, routes)
    File.chmod(0o444, controller)
    begin
      expect { Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app).generate }.not_to raise_error
    ensure
      File.chmod(0o644, routes)
      File.chmod(0o644, controller)
    end
    expect(File.read(routes)).to eq(routes_content)
    expect(File.read(controller)).to eq(controller_content)
    expect(read(app, "app/state/home_state.rb")).to include("class HomeState")
    expect { Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app, force: true).generate }.not_to raise_error
  end

  describe "a generated app, end to end" do
    # GEM_HOME inside the app: bundler writes the executables of path gems (the
    # app itself) into GEM_HOME/bin, which must not leak into the real gem bin dir.
    def sh(command, dir, success: true)
      env = {"GEM_HOME" => File.join(dir, ".gems"), "GEM_PATH" => Gem.path.join(File::PATH_SEPARATOR)}
      output, status = Bundler.with_unbundled_env { Open3.capture2e(env, command, chdir: dir) }
      raise "`#{command}` #{success ? "failed" : "passed"}:\n#{output}" unless status.success? == success

      output
    end

    # :e2e — a mutation run with `rspec -I <copy>/lib` excludes it (`--tag '~e2e'`): the
    # generated app bundles the gem from the copy, which has no gemspec, and always fails.
    it "bundles against the local checkouts, boots fresh, passes its own specs, and navigates", :e2e do
      app = generate_app
      sh("bundle install --local", app)
      boot = %(bundle exec ruby -e 'require "demo"; require "ratacharm/test_helper"; puts Ratacharm::TestHelper.run_app(Demo::Application.new).last')
      expect(sh(boot, app)).not_to be_empty # no screen yet: Charming's welcome

      # session is a Controller method, test a private Kernel one: both must work.
      %w[home session test].each { |screen| Ratacharm::Generators::ScreenGenerator.new(screen, [], out: out, destination: app).generate }
      Ratacharm::Generators::LayoutGenerator.new("application", [], out: out, destination: app).generate
      routes = File.join(app, "config/routes.rb")
      # Follow the guide: enable the routes the generated comment tells to add, if any.
      File.write(routes, File.read(routes).gsub(/^  #   (?=\w)/, "  "))
      File.write(File.join(app, "spec/boot_spec.rb"), <<~RUBY)
        RSpec.describe Demo::Application do
          # The screen's title, right of the layout's 22-column sidebar.
          def content(frame) = frame.lines[1][23..].strip

          # The sidebar's rows, under its title and the gap.
          def screens(frame) = frame.lines[2..].map { |line| line[0, 22].strip }.reject(&:empty?)

          it "draws home, reaches session through the palette, and quits on q" do
            frames = run_app(described_class.new, keystroke("ctrl+p"), *type("Session"), keystroke("enter"),
              keystroke("q"), quit: false)

            expect(content(frames.first)).to eq("Home")
            expect(frames[1]).to include("Command palette")
            expect(content(frames.last)).to eq("Session")
            expect(frames.last).not_to include("Command palette")
          end

          it "lists each screen once in the layout's sidebar, and marks the one a click or the palette opens" do
            frames = run_app(described_class.new, click(4, 3), keystroke("ctrl+p"), *type("Home"), keystroke("enter"))

            expect(frames.first).to include("Menu")
            expect(frames.values_at(0, 1, -1).map { |frame| [content(frame), screens(frame)] }).to eq([
              ["Home", ["> ● Home", "Session", "Test"]], ["Session", ["Home", "> ● Session", "Test"]], ["Home", ["> ● Home", "Session", "Test"]]
            ])
          end

          it "keeps the screen's panes beside the sidebar, so clicks reach them" do
            view = Class.new(Ratacharm::View) { def panes(area) = {counter: area} }.new
            area = RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 80, height: 24)
            layout = Demo::Layouts::ApplicationLayout.new(content: view)

            expect(layout.panes(area).keys).to eq(%i[sidebar counter])
            expect(layout.panes(area)[:counter]).to eq(layout.content_area(area))
          end
        end
      RUBY

      expect(sh("bundle exec rspec", app)).to include("15 examples, 0 failures") # 4 per screen + 3 boot

      # The layout's sidebar lists every screen title: the controller spec
      # still fails when the screen's own view stops drawing it.
      view = File.join(app, "app/views/session/show_view.rb")
      File.write(view, File.read(view).sub("session.title", '"BROKEN"'))
      expect(sh("bundle exec rspec spec/controllers/session_controller_spec.rb", app, success: false))
        .to include("1 example, 1 failure")
    end
  end
end
