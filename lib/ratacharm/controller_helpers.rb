# frozen_string_literal: true

module Ratacharm
  # Controller mixin: `draw(view)` responds with a Ratacharm view as the body.
  # Bypasses Controller#render on purpose — Charming's render_body coerces every
  # body to a String, while the Ratacharm renderer needs the callable view intact.
  module ControllerHelpers
    def draw(view)
      assign_response(Charming::Response.render(view), "draw(#{view.class})")
    end
  end
end
