# frozen_string_literal: true

require "spec_helper"
require_relative "support/tty_modes"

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
    # Not the tty of whoever runs the specs: on one left raw the Backend would
    # wait for its keys and set its mouse modes.
    backend_on(nil)
  end

  def backend_on(tty)
    allow(Ratacharm::Backend).to receive(:new).and_wrap_original do |new|
      new.call.tap { allow(it).to receive(:tty).and_return(tty) }
    end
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

    expect { Timeout.timeout(5) { described_class.run(RatacharmSpec::Application.new) } }.not_to output.to_stdout

    expect(screens).to eq(["booted    \n          \n"])
    expect(RatatuiRuby.terminal_active?).to be false
  end

  it "restores the terminal when the Runtime cannot be built" do
    allow(Charming::Runtime).to receive(:new).and_raise("boom")

    expect { described_class.run(RatacharmSpec::Application.new) }.to raise_error("boom")
    expect(RatatuiRuby.terminal_active?).to be false
  end

  # ICH-373: init_terminal turns raw mode on before its first write, and a failed
  # write (stdout on /dev/full, a closed pipe) left the shell raw, without echo.
  it "gives the shell back its tty mode when the terminal cannot start", skip: Gem.win_platform? && "needs a POSIX PTY" do
    require "pty"
    extend TtyModes

    master, slave = PTY.open
    modes = tty_modes(slave)
    backend_on(slave)
    failure = RatatuiRuby::Error::Terminal.new("Broken pipe (os error 32)")
    allow(RatatuiRuby).to receive(:init_terminal) do
      RatatuiRuby.init_test_terminal(10, 2)
      slave.raw!
      raise failure
    end
    expect(Charming::Runtime).not_to receive(:new)

    expect { described_class.run(RatacharmSpec::Application.new) }.to raise_error { expect(it).to be(failure) }
    expect(tty_modes(slave)).to eq(modes)
    expect(RatatuiRuby.terminal_active?).to be false
  ensure
    [master, slave].each { it&.close }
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

  # The generators require it, and Ruby 4.1 no longer has it as a default gem. Ruby
  # 4.0.0 comes with 1.7.0, 4.0.7 with 1.8.1.
  it "declares prism, from the one of Ruby 4.0.0 to 2.x" do
    gemspec = Gem::Specification.load(File.expand_path("../ratacharm.gemspec", __dir__))
    prism = gemspec.runtime_dependencies.select { |dependency| dependency.name == "prism" }.map(&:requirement)

    accepted = %w[1.6.0 1.7.0 1.8.1 2.3.0 3.0.0].select { |version| prism.any? { |requirement| requirement.satisfied_by?(Gem::Version.new(version)) } }

    expect(accepted).to eq(%w[1.7.0 1.8.1 2.3.0])
  end
end
