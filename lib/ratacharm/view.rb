# frozen_string_literal: true

module Ratacharm
  # Base class for Ratacharm views: assigns become reader methods (Charming-style),
  # rendering is immediate-mode — implement #draw(frame, area) with RatatuiRuby
  # widgets. The view is callable so Charming's RenderResponse can carry it as a body.
  class View
    def initialize(**assigns)
      @assigns = assigns
    end

    attr_reader :assigns

    def call(frame)
      draw(frame, frame.area)
    end

    def draw(frame, area)
      raise NotImplementedError, "#{self.class}#draw(frame, area) not implemented"
    end

    private

    def respond_to_missing?(name, include_private = false)
      assigns.key?(name) || super
    end

    def method_missing(name, *args, &block)
      return assigns.fetch(name) if args.empty? && block.nil? && assigns.key?(name)

      super
    end
  end
end
