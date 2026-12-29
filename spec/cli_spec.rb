# frozen_string_literal: true

require "spec_helper"
require "ratacharm/cli"
require "stringio"
require "tmpdir"

RSpec.describe Ratacharm::CLI do
  around do |example|
    Dir.mktmpdir("ratacharm-cli") { |dir| @tmp = dir and example.run }
  end

  let(:out) { StringIO.new }
  let(:err) { StringIO.new }

  def cli(*argv, pwd: @tmp) = described_class.new(out: out, err: err, pwd: pwd).call(argv)

  def app = File.join(@tmp, "demo")

  def read(path) = File.read(File.join(app, path))

  # Dotfiles (db/migrate/.keep) and empty directories count too.
  def tree(dir) = Dir.glob("#{dir}/**/*", File::FNM_DOTMATCH).to_h { |path| [path, File.file?(path) && File.read(path)] }

  it "creates a Ratacharm app with new" do
    expect(cli("new", "demo")).to eq(0)

    expect(read("exe/demo")).to include("Ratacharm.run(Demo::Application.new)")
  end

  # new_app replaces Charming's own new, so Charming's specs do not cover its --force.
  it "regenerates an existing app with new only with --force" do
    cli("new", "demo")

    expect(cli("new", "demo")).to eq(1)
    expect(err.string).to include("File already exists")
    expect(cli("new", "demo", "--force")).to eq(0)
  end

  it "rejects new without a name or with extra arguments" do
    expect(cli("new")).to eq(1)
    expect(cli("new", "demo", "extra")).to eq(1)
    expect(err.string).to include("Usage: ratacharm new NAME")
  end

  # The name is the app's gem, its top-level module and its lib/NAME.rb: monitor
  # did not bundle, timeout hid the stdlib's Timeout, ratacharm clashed with the
  # Gemfile's path: line. All three exited with 0.
  it "refuses app names that hide a library or a gem, even with --force" do
    %w[monitor timeout ratacharm].each do |name|
      expect(cli("new", name)).to eq(1)
      expect(err.string).to include("Invalid name: #{name}")
      expect(Dir.exist?(File.join(@tmp, name))).to be false
    end

    Dir.mkdir(File.join(@tmp, "monitor"))
    File.write(File.join(@tmp, "monitor", "notes.txt"), "precious")
    expect(cli("new", "monitor", "--force")).to eq(1)
    expect(Dir.children(File.join(@tmp, "monitor"))).to eq(["notes.txt"])

    expect(cli("new", "myapp")).to eq(0)
  end

  it "uses the Ratacharm generators for the view layer" do
    cli("new", "demo")

    expect(cli("generate", "component", "counter", pwd: app)).to eq(0)
    expect(cli("g", "screen", "home", pwd: app)).to eq(0)
    expect(cli("g", "view", "home", "edit", pwd: app)).to eq(0)
    expect(cli("g", "controller", "settings", pwd: app)).to eq(0)

    expect(read("app/components/counter_component.rb")).to include("Ratacharm::Component")
    expect(read("app/views/home/show_view.rb")).to include("Ratacharm::View")
    expect(read("app/views/home/edit_view.rb")).to include("Ratacharm::View")
    expect(read("app/controllers/settings_controller.rb")).to include("draw Settings::ShowView.new")
  end

  it "refuses to overwrite a generated file unless --force" do
    cli("new", "demo")
    cli("g", "component", "counter", pwd: app)

    expect(cli("g", "component", "counter", pwd: app)).to eq(1)
    expect(err.string).to include("File already exists")
    expect(cli("g", "component", "counter", "--force", pwd: app)).to eq(0)
  end

  # A refusal halfway left the app half generated: screen and model generators
  # check every target before writing.
  it "writes nothing when a screen's route cannot be inserted or a model's spec file exists" do
    cli("new", "demo")
    routes = File.join(app, "config/routes.rb")
    File.write(routes, "Demo::Application.routes do\n")
    before = tree(app)

    expect(cli("g", "screen", "home", pwd: app)).to eq(1)
    expect(err.string).to include("Could not update config/routes.rb")
    expect(tree(app)).to eq(before)

    cli("new", "database_app", "--database", "sqlite3")
    database_app = File.join(@tmp, "database_app")
    FileUtils.mkdir_p(File.join(database_app, "spec/models"))
    File.write(File.join(database_app, "spec/models/home_spec.rb"), "precious\n")
    before = tree(database_app)

    expect(cli("g", "model", "home", "title:string", pwd: database_app)).to eq(1)
    expect(err.string).to include("File already exists: spec/models/home_spec.rb")
    expect(tree(database_app)).to eq(before)
  end

  # A permission refusal leaves the app as it was too, and is the generator's
  # error rather than an EACCES. (root writes every file.)
  it "writes nothing when a screen's file is not writable" do
    skip "root writes every file" if Process.uid.zero? || Gem.win_platform?
    cli("new", "demo")
    routes = File.join(app, "config/routes.rb")
    before = tree(app)
    File.chmod(0o444, routes)
    begin
      expect(cli("g", "screen", "home", pwd: app)).to eq(1)
    ensure
      File.chmod(0o644, routes)
    end
    expect(err.string).to include("Could not update config/routes.rb")
    expect(tree(app)).to eq(before)
  end

  # The ACTION is part of a file name: ../ walked out of the app, and --force
  # overwrote the file it found there. A mistyped option became an action.
  it "refuses actions that are not snake_case names, even with --force" do
    cli("new", "demo")

    expect(cli("g", "view", "home", "../../../../escaped", pwd: app)).to eq(1)
    expect(err.string).to include("Invalid action: ../../../../escaped")
    expect(Dir.glob("#{@tmp}/**/*escaped*")).to be_empty

    notes = File.join(@tmp, "notes_view.rb")
    File.write(notes, "precious")
    expect(cli("g", "view", "home", "../../../../notes", "--force", pwd: app)).to eq(1)
    expect(File.read(notes)).to eq("precious")

    expect(cli("g", "controller", "prefs", "--bogus", pwd: app)).to eq(1)
    expect(err.string).to include("Invalid action: --bogus")
    expect(File.exist?(File.join(app, "app/controllers/prefs_controller.rb"))).to be false
  end

  # A controller action would replace a method every controller has, or one
  # ApplicationController defines (go_to, from generate layout).
  it "refuses controller actions that are methods of every controller, and writes nothing" do
    cli("new", "demo")
    before = tree(app)

    expect(cli("g", "controller", "home", "initialize", pwd: app)).to eq(1)
    expect(err.string).to include("Invalid action: initialize is Charming::Controller#initialize, a method of every controller")
    expect(tree(app)).to eq(before)

    expect(cli("g", "layout", pwd: app)).to eq(0)
    expect(cli("g", "controller", "home", "go_to", pwd: app)).to eq(1)
    expect(err.string).to include("Invalid action: go_to is ApplicationController#go_to, a method of every controller")
    expect(File.exist?(File.join(app, "app/controllers/home_controller.rb"))).to be false
    expect(cli("g", "controller", "home", "show", pwd: app)).to eq(0)
  end

  # A screen's views directory names its state class: foo_state's views are a
  # FooState the screen foo cannot also have. Regenerating a screen's own files
  # with --force, and a view beside the screen's views, stay accepted.
  it "refuses a screen whose derived class directory exists, and regenerates its own files with --force" do
    cli("new", "demo")
    expect(cli("g", "screen", "foo_state", pwd: app)).to eq(0)
    before = tree(app)

    expect(cli("g", "screen", "foo", pwd: app)).to eq(1)
    expect(err.string).to include("Invalid name: foo would clash with app/views/foo_state/; choose another name")
    expect(tree(app)).to eq(before)

    expect(cli("g", "screen", "home", pwd: app)).to eq(0)
    expect(cli("g", "screen", "home", "--force", pwd: app)).to eq(0)
    expect(cli("g", "view", "home", "edit", pwd: app)).to eq(0)
  end

  it "generates models and delegates migrations to Charming" do
    cli("new", "demo", "--database", "sqlite3")

    expect(cli("generate", "model", "task", "title:string", pwd: app)).to eq(0)
    expect(cli("generate", "migration", "add_done_to_tasks", pwd: app)).to eq(0)
    expect(Dir[File.join(app, "db/migrate/*_create_tasks.rb")]).not_to be_empty
    expect(Dir[File.join(app, "db/migrate/*_add_done_to_tasks.rb")]).not_to be_empty
  end

  # Demo::File hides ::File from application.rb, and the app's loader reads
  # app/models/version.rb as its VERSION.
  it "refuses model names that break the app" do
    cli("new", "demo", "--database", "sqlite3")

    expect(cli("generate", "model", "file", "name:string", pwd: app)).to eq(1)
    expect(err.string).to include("Invalid name: file would hide File")
    expect(File.exist?(File.join(app, "app/models/file.rb"))).to be false
    expect(Dir[File.join(app, "db/migrate/*_create_files.rb")]).to be_empty
  end

  # Demo::Task cannot be both the model's class and the module of the screen's views.
  it "refuses a screen and a model with the same name, in either order" do
    cli("new", "demo", "--database", "sqlite3")

    expect(cli("generate", "model", "task", "title:string", pwd: app)).to eq(0)
    %w[screen view controller].each do |type|
      expect(cli("generate", type, "task", pwd: app)).to eq(1)
    end
    expect(err.string.scan("Invalid name: task would clash with app/models/task.rb").size).to eq(3)
    expect(Dir.glob("app/{state,views,controllers}/task*", base: app)).to be_empty

    expect(cli("generate", "screen", "note", pwd: app)).to eq(0)
    expect(cli("generate", "model", "note", "body:string", pwd: app)).to eq(1)
    expect(err.string).to include("Invalid name: note would clash with app/views/note/")
    expect(File.exist?(File.join(app, "app/models/note.rb"))).to be false
  end

  # The message names a path read from the disk, which may not be UTF-8: the
  # CLI's regexp on it raised ArgumentError instead of exiting with 1.
  it "refuses a clash in a directory whose name is not UTF-8" do
    cli("new", "demo")
    dir = File.join(app.b, "app/serviz\xEC".b)
    FileUtils.mkdir_p(dir)
    File.write(File.join(dir, "task.rb"), "")

    expect(cli("generate", "screen", "task", pwd: app)).to eq(1)
    expect(err.string).to include("Invalid name: task would clash with app/serviz")
  end

  it "installs the database into an existing Ratacharm app" do
    cli("new", "demo")

    expect(cli("db:install", "sqlite3", pwd: app)).to eq(0)
    expect(read("demo.gemspec")).to include('spec.add_dependency "activerecord"')
      .and include('spec.add_dependency "sqlite3"')
    expect(read("lib/demo.rb")).to include('require_relative "../config/database"')
      .and include('File.expand_path("../app/models", __dir__)')

    installed = tree(app)
    expect(cli("db:install", "sqlite3", pwd: app)).to eq(0)
    expect(tree(app)).to eq(installed)
  end

  # Charming takes any directory with a *.gemspec for an app: in ratacharm's own
  # checkout `generate screen` left six files before it missed config/routes.rb,
  # `generate component` exited with 0 and db:install left four files.
  it "refuses to generate or to install the database outside an app's root, and writes nothing there" do
    generators = [%w[screen home], %w[component counter], %w[view home], %w[controller settings], %w[layout], %w[model task],
      %w[migration add_done_to_tasks], %w[screen], %w[bogus home]]
    commands = generators.to_h { |args| [["generate", *args], "Run this generator from a Ratacharm app root\n"] }
    commands[%w[db:install sqlite3]] = "Run this command from a Ratacharm app root\n"

    [[], ["config/routes.rb"], ["app/controllers/application_controller.rb"]].each_with_index do |present, index|
      dir = File.join(@tmp, "outside#{index}")
      ["demo.gemspec", *present].each do |path|
        FileUtils.mkdir_p(File.dirname(File.join(dir, path)))
        FileUtils.touch(File.join(dir, path))
      end
      before = tree(dir)

      commands.each do |argv, message|
        err.reopen(+"")
        expect([argv, cli(*argv, pwd: dir), err.string]).to eq([argv, 1, message])
      end
      expect(tree(dir)).to eq(before)
    end
  end

  it "generates the sidebar layout chrome once, without a focus ring" do
    cli("new", "demo")

    expect(cli("generate", "layout", pwd: app)).to eq(0)
    expect(read("app/views/layouts/application_layout.rb")).to include("class ApplicationLayout < Ratacharm::Layout")
    controller = read("app/controllers/application_controller.rb")
    expect(controller).to include("layout Layouts::ApplicationLayout", "on_select :sidebar, :go_to",
      'key "ctrl+t", :open_theme_palette, scope: :global')
    expect(controller).not_to include("focus_ring", "Charming::Shell")
    expect(read("lib/demo/application.rb")).to include("default_theme :phosphor")

    expect(cli("generate", "layout", pwd: app)).to eq(0)
    expect(read("app/controllers/application_controller.rb")).to eq(controller)
    expect(out.string).to include("identical app/views/layouts/application_layout.rb")

    expect(cli("generate", "layout", "--style", "tabs", pwd: app)).to eq(1)
    expect(err.string).to include("Unknown layout style")
  end

  it "prints its usage for unknown commands" do
    expect(cli("bogus")).to eq(1)
    expect(err.string).to include("ratacharm new NAME")
  end

  it "names itself in the usage errors Charming raises" do
    cli("new", "demo")

    expect(cli("generate", "screen", "extra", "arg", pwd: app)).to eq(1)
    expect(cli("generate", pwd: app)).to eq(1)
    expect(err.string).to include("Usage: ratacharm generate screen NAME", "Usage: ratacharm generate TYPE")
    expect(err.string).not_to include("Usage: charming")
  end

  it "names itself in the commands and the app root Charming's errors suggest" do
    cli("new", "demo")
    expect(cli("generate", "migration", "add_done_to_tasks", pwd: app)).to eq(1)
    expect(err.string).to eq("Database support is not configured. Run `ratacharm db:install sqlite3` first.\n")

    # An empty config: activerecord is not in the bundle.
    FileUtils.mkdir_p(File.join(@tmp, "config"))
    File.write(File.join(@tmp, "config/database.rb"), "")
    expect(cli("db:schema:load")).to eq(1)
    expect(err.string).to include("Missing file: db/schema.rb. Run `ratacharm db:schema:dump` first.")
    expect(cli("console")).to eq(1)
    expect(err.string).to include("Run this command from a Ratacharm app root")
    expect(err.string).not_to match(/`charming |Charming app/)
  end
end
