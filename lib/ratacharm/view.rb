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

    # A private method of every object the view reads an assign over: Kernel's
    # (select, test) and Object's, as a top-level def is. The hooks Ruby calls
    # itself win over the assign: BasicObject's (singleton_method_added),
    # initialize_copy and the like, respond_to_missing?.
    def self.object_private?(name)
      name.match?(/\A(?![[:upper:]\p{Lt}])[[:alpha:]_][[:word:]]*\z/) && Object.private_method_defined?(name) && !name.start_with?("initialize") &&
        Object.instance_method(name).owner != BasicObject
    end

    # True when a view of *view_class* reads an assign named *name* over the
    # method every object has: a private one above, or a public one a library
    # adds. A method of the class itself, or of a module it includes, stays the
    # view's, but not one they only make private or public: it is still Object's.
    # One the class undefines leaves the assign to method_missing.
    def self.reads_over_object?(view_class, name)
      return false unless view_class.method_defined?(name) || view_class.private_method_defined?(name)

      every_object = object_private?(name) || (Object.public_method_defined?(name) && !ruby_method?(name))
      # Asked of an object: instance_method raises for a name a module makes
      # private or public. Kernel's own `method`, as the view may define one.
      every_object && Kernel.instance_method(:method).bind_call(view_class.allocate, name).unbind == Object.instance_method(name)
    end

    # Defines on *view* a reader over a method every object has: without
    # arguments it returns the block's value, with them it calls the method.
    # `warn` counts uplevel: from its caller, and the reader is one frame more.
    def self.define_reader(view, name)
      view.define_singleton_method(name) do |*args, **kwargs, &block|
        next yield if args.empty? && kwargs.empty? && block.nil?

        kwargs[:uplevel] += 1 if name == :warn && (0..).cover?(kwargs[:uplevel])
        super(*args, **kwargs, &block)
      end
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
      frame.background = style if style&.bg && frame.respond_to?(:background=) # a view inside it may paint none
      frame.render_widget(RatatuiRuby::Widgets::Block.new(style: style, borders: []), frame.area) if style
    end

    # The private methods of every object (Kernel's select, format, test; a
    # top-level def) and the public ones a library adds (ActiveSupport's
    # presence, try) win over method_missing, so such an assign read as the
    # method. Called without arguments the name now reads the assign; with
    # them, the method.
    def read_over_object(name)
      View.define_reader(self, name) { @assigns[name] } if View.reads_over_object?(self.class, name)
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
