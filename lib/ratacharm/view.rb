# frozen_string_literal: true

module Ratacharm
  # Base class for Ratacharm views: assigns become reader methods (Charming-style),
  # rendering is immediate-mode — implement #draw(frame, area) with RatatuiRuby
  # widgets. The view is callable so Charming's RenderResponse can carry it as a body.
  #
  # ControllerHelpers#draw hands over the app's Charming theme (`app_theme`, nil
  # when the app registers none; a `theme:` assign wins) at every draw: with a
  # theme, the frame is first painted with the theme's :text style so empty
  # cells share the theme background, and `theme_style(:muted)` etc. style the
  # view's own widgets.
  class View
    # View API names: an assign under one of them is unreachable, or (panes)
    # breaks the controller's hit-testing.
    RESERVED = %i[assigns call draw panes].freeze

    # True for a name no assign can take: the View API, and the public methods
    # every object has (hash, method, display), which would win over the reader.
    def self.reserved?(name) = RESERVED.include?(name) || Object.public_method_defined?(name)

    def initialize(**assigns)
      reserved = assigns.keys.select { |name| View.reserved?(name) }
      raise ArgumentError, "#{self.class}: View methods cannot be assign names (#{reserved.join(", ")})" if reserved.any?

      @assigns = assigns
      assigns.each_key { |name| read_over_kernel(name) }
    end

    attr_reader :assigns
    attr_writer :app_theme

    def call(frame)
      paint_background(frame)
      draw(frame, frame.area)
    end

    def draw(frame, area)
      raise NotImplementedError, "#{self.class}#draw(frame, area) not implemented"
    end

    # The Charming theme to paint with (the `theme` assign, else the app's), or nil.
    def theme
      assigns[:theme] || @app_theme
    end

    private

    # Ratatui style for a theme token (text, title, muted, border, selected, info,
    # warn, …), or *fallback* without a theme or when the theme lacks the token.
    def theme_style(token, fallback = nil)
      (theme && Theme.style(theme, token)) || fallback
    end

    def paint_background(frame)
      style = theme_style(:text)
      frame.render_widget(RatatuiRuby::Widgets::Block.new(style: style, borders: []), frame.area) if style
    end

    # Kernel's private methods (select, format, test, system...) win over
    # method_missing, so such an assign read as the Kernel method. Called
    # without arguments the name now reads the assign; with them, Kernel's.
    def read_over_kernel(name)
      return unless name.match?(/\A[a-z_]\w*\z/) && Kernel.private_method_defined?(name) && !name.start_with?("initialize")

      define_singleton_method(name) { |*args, &block| (args.empty? && block.nil?) ? @assigns[name] : super(*args, &block) }
    end

    def respond_to_missing?(name, include_private = false)
      assigns.key?(name) || super
    end

    def method_missing(name, *args, &block)
      return assigns.fetch(name) if args.empty? && block.nil? && assigns.key?(name)

      super
    end
  end
end
