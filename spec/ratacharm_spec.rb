# frozen_string_literal: true

require "spec_helper"

module RatacharmSpec
  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    def show = draw(->(frame) { frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "booted"), frame.area) })
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

# Ratacharm.run, the entry point of every example and generated app, with the
# real terminal swapped for RatatuiRuby's headless one.
RSpec.describe Ratacharm do
  before do
    RatatuiRuby.restore_terminal if RatatuiRuby.terminal_active?
    RatatuiRuby.clear_events
    allow(RatatuiRuby).to receive(:init_terminal) { RatatuiRuby.init_test_terminal(10, 2) }
  end

  after { RatatuiRuby.restore_terminal if RatatuiRuby.terminal_active? }

  # Runtime#initialize reads the size before setup_terminal starts the terminal.
  it "starts the terminal before the Runtime reads its size, draws the app, and restores the terminal" do
    screens = []
    allow(RatatuiRuby).to receive(:restore_terminal).and_wrap_original do |restore|
      screens << RatatuiRuby.get_buffer_content
      restore.call
    end
    RatatuiRuby.inject_test_event("key", {code: "c", modifiers: ["ctrl"]})

    Timeout.timeout(5) { described_class.run(RatacharmSpec::Application.new) }

    expect(screens).to eq(["booted    \n          \n"])
    expect(RatatuiRuby.terminal_active?).to be false
  end

  it "restores the terminal when the Runtime cannot be built" do
    allow(Charming::Runtime).to receive(:new).and_raise("boom")

    expect { described_class.run(RatacharmSpec::Application.new) }.to raise_error("boom")
    expect(RatatuiRuby.terminal_active?).to be false
  end
end

# Ratacharm overrides and calls private internals of Charming, which keeps semver
# only from 1.0: a new 0.x minor needs a run of the suite before the gemspec takes it.
RSpec.describe "ratacharm.gemspec" do
  it "takes charming 0.4.x only" do
    gemspec = Gem::Specification.load(File.expand_path("../ratacharm.gemspec", __dir__))
    charming = gemspec.dependencies.find { |dependency| dependency.name == "charming" }.requirement

    accepted = %w[0.3.9 0.4.0 0.4.9 0.5.0].select { |version| charming.satisfied_by?(Gem::Version.new(version)) }

    expect(accepted).to eq(%w[0.4.0 0.4.9])
  end
end
