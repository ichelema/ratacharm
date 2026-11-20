# frozen_string_literal: true

module Ratacharm
  module Generators
    # `ratacharm generate view NAME [ACTION]`: Charming's generator with a
    # draw-based Ratacharm::View template.
    class ViewGenerator < Charming::Generators::ViewGenerator
      include TemplateOverrides
      include ModuleNameCheck
      include ActionNameCheck
    end
  end
end
