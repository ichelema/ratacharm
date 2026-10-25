# frozen_string_literal: true

module Ratacharm
  module Generators
    # `ratacharm generate component NAME`: Charming's generator with a
    # draw-based Ratacharm::Component template.
    class ComponentGenerator < Charming::Generators::ComponentGenerator
      include TemplateOverrides
    end
  end
end
