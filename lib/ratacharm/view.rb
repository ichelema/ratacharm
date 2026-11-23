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

    # True for a name no assign can take: the View API, and Ruby's own public
    # methods of every object (hash, method, display), which the view keeps.
    def self.reserved?(name) = RESERVED.include?(name) || ruby_method?(name)

    # A public method every object has from Ruby itself (Kernel, BasicObject),
    # not one a library adds at runtime (ActiveSupport's presence, try), to
    # Kernel too: Ruby's own are in C or in <internal:kernel> (tap), never in a file.
    def self.ruby_method?(name)
      return false unless Object.public_method_defined?(name)

      method = Object.public_instance_method(name)
      file = method.source_location&.first
      [Kernel, BasicObject].include?(method.owner) && (file.nil? || file.start_with?("<internal:"))
    end

    # A private method of Kernel the view reads an assign over (select, test),
    # initialize_copy and the like aside. Other private methods every object
    # has (singleton_method_added) win over the assign.
    def self.kernel_private?(name)
      name.match?(/\A[a-z_]\w*\z/) && Kernel.private_method_defined?(name) && !name.start_with?("initialize")
    end

    def initialize(**assigns)
      reserved = assigns.keys.select { |name| View.reserved?(name) }
      raise ArgumentError, "#{self.class}: View methods cannot be assign names (#{reserved.join(", ")})" if reserved.any?

      @assigns = assigns
      assigns.each_key { |name| read_over_object(name) }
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

    # Kernel's private methods (select, format, test, system...) and the public
    # ones a library adds to every object (ActiveSupport's presence, try) win
    # over method_missing, so such an assign read as the method. Called
    # without arguments the name now reads the assign; with them, the method.
    def read_over_object(name)
      return unless View.kernel_private?(name) || Object.public_method_defined?(name) # Ruby's own public ones are reserved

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
