# frozen_string_literal: true

require_relative "support/coverage"
require "ratacharm"
require "ratacharm/test_helper"
require_relative "support/tag"

# Charming picks its color depth from NO_COLOR/COLORTERM/TERM: pin truecolor so
# theme colors compare as "#rrggbb" on every terminal and in CI.
Charming::UI::ColorSupport.level = :truecolor

RSpec.configure do |config|
  config.include Ratacharm::TestHelper
  config.disable_monkey_patching!
  config.order = :random
  Kernel.srand config.seed
  # Under -W0 $VERBOSE is nil and Kernel#warn prints nothing.
  config.around(:each, :warnings) do |example|
    verbose, $VERBOSE = $VERBOSE, false
    example.run
  ensure
    $VERBOSE = verbose
  end
end

RSpec::Matchers.define_negated_matcher :not_include, :include
