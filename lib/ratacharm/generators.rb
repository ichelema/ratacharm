# frozen_string_literal: true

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
  end
end

require_relative "generators/app_generator"
require_relative "generators/screen_generator"
