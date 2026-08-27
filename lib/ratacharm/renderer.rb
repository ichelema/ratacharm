# frozen_string_literal: true

module Ratacharm
  # Renderer for Charming's Runtime: instead of diffing strings onto a terminal,
  # hands the response body to RatatuiRuby's draw. Bodies can be:
  # - a callable (lambda/Ratacharm::View) receiving the RatatuiRuby frame
  # - any object responding to #draw(frame, area)
  # - a plain string (Charming's welcome/error screens) → Paragraph fallback
  class Renderer
    def render(body)
      if body.respond_to?(:call)
        RatatuiRuby.draw { |frame| body.call(frame) }
      elsif body.respond_to?(:draw)
        RatatuiRuby.draw { |frame| body.draw(frame, frame.area) }
      else
        RatatuiRuby.draw(RatatuiRuby::Widgets::Paragraph.new(text: body.to_s))
      end
    end

    # Repaints are unconditional in ratatui's buffers; nothing to invalidate.
    def invalidate = nil
  end
end
