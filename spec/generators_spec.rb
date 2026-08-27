# frozen_string_literal: true

require "spec_helper"
require "ratacharm/generators"
require "stringio"
require "tmpdir"

RSpec.describe "ratacharm generators" do
  around do |example|
    Dir.mktmpdir("ratacharm") { |dir| @tmp = dir and example.run }
  end

  let(:out) { StringIO.new }

  def generate_app
    Ratacharm::Generators::AppGenerator.new("demo", out: out, destination: @tmp).generate
    File.join(@tmp, "demo")
  end

  it "generates an app wired to Ratacharm, without the string layout" do
    app = generate_app

    expect(File.read(File.join(app, "exe/demo"))).to include("Ratacharm.run(Demo::Application.new)")
    expect(File.read(File.join(app, "lib/demo.rb"))).to include('require "ratacharm"')
    expect(File.read(File.join(app, "demo.gemspec"))).to include('spec.add_dependency "ratacharm"')
    expect(File.read(File.join(app, "app/controllers/application_controller.rb")))
      .to include("Ratacharm::ControllerHelpers")
    expect(File.exist?(File.join(app, "app/views/layouts/application_layout.rb"))).to be false
  end

  it "generates a screen with a draw-based view, route, and no palette command" do
    app = generate_app
    Ratacharm::Generators::ScreenGenerator.new("home", [], out: out, destination: app).generate

    controller = File.read(File.join(app, "app/controllers/home_controller.rb"))
    expect(controller).to include("draw Home::ShowView.new(home: home)")

    view = File.read(File.join(app, "app/views/home/show_view.rb"))
    expect(view).to include("Ratacharm::View").and include("def draw(frame, area)")

    expect(File.read(File.join(app, "config/routes.rb"))).to include('screen :home, "home#show"')
    expect(File.read(File.join(app, "app/controllers/application_controller.rb"))).not_to include("command")
  end
end
