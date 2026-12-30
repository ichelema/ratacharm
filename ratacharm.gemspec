# frozen_string_literal: true

require_relative "lib/ratacharm/version"

Gem::Specification.new do |spec|
  spec.name = "ratacharm"
  spec.version = Ratacharm::VERSION
  spec.authors = ["ichelema"]

  spec.summary = "Charming's Rails-like MVC (routes, controllers, state, generators) on RatatuiRuby rendering"
  spec.description = "Ratacharm keeps Charming's event-driven runtime, routing, controllers and " \
    "application state, and swaps the terminal/view layer for RatatuiRuby (Rust ratatui bindings): " \
    "views draw immediate-mode widgets, repaints happen only on controller responses."
  spec.homepage = "https://github.com/ichelema/ratacharm"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 4.0"

  spec.files = Dir["lib/**/*", "exe/*", "README.md", "LICENSE.txt"]
  spec.bindir = "exe"
  spec.executables = ["ratacharm"]
  spec.require_paths = ["lib"]

  spec.add_dependency "charming", "~> 0.4.0"
  spec.add_dependency "prism", ">= 1.7", "< 3"
  spec.add_dependency "ratatui_ruby", "~> 1.5"
end
