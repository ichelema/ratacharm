# frozen_string_literal: true

require "delegate"

module Ratacharm
  # Opt-in app chrome, mirroring Charming's Shell::Palette for ratatui views:
  # a `command` class DSL + a memoized :ratacharm_palette slot wired to it, and
  # the theme picker (`open_theme_palette` lists the app's registered themes).
  # Include in a base controller (with ControllerHelpers) and bind the openers:
  #
  #   include Ratacharm::Shell
  #   key "ctrl+p", :open_palette, scope: :global
  #   key "ctrl+t", :open_theme_palette, scope: :global
  #   command "Go home" do
  #     navigate :root
  #   end
  #   command "Quit", :quit
  #
  # Commands are inherited: screens can add their own. While the palette is
  # open, Shell paints it over whatever the screen answers with, `draw` or
  # Charming's `render`, as Charming's layout does: views never draw it. For a
  # route sidebar, add a Components::Sidebar slot (see examples/shell).
  #
  # The palette is open while its focus scope is on top. Opening it again is a
  # no-op, closing pops only that scope, and screen_exited closes it: Charming
  # keeps focus scopes in the session, so one left behind would capture the
  # keys when the user comes back. Call super when you override screen_exited.
  #
  # open_palette, open_theme_palette and close_palette answer for the action
  # that calls them: they render the screen's default action, so a render
  # after one of them raises Charming's DoubleRenderError.
  #
  # A slot's reader is a private method of the controller, so a screen's slot
  # would hide a Shell method of the same name: SlotNames refuses it. The
  # palette's slot and Shell's private helpers are named ratacharm_*: those names
  # are reserved, while a screen can still declare its own slot(:palette).
  module Shell
    # The factory of Shell's own slot, the only ratacharm_* one SlotNames takes.
    PALETTE = proc { Components::Palette.new(commands: self.class.palette_commands) }

    def self.included(base)
      base.extend(ClassMethods)
      base.prepend(DrawsPalette)
      base.extend(SlotNames)
      base.slot(:ratacharm_palette, &PALETTE)
      base.on_select(:ratacharm_palette, :run_palette_command)
      base.on_cancel(:ratacharm_palette, :close_palette)
    end

    # Prepended, so it wraps ControllerHelpers#ratacharm_compose whatever the
    # include order: the palette goes over everything, the screen's layout included.
    # render_with_layout, commit_render_artifacts, mouse_response and
    # render_default_action keep their names: they override Charming's hooks,
    # which Charming calls by name.
    module DrawsPalette
      private

      def ratacharm_compose(view)
        body = super
        return body unless palette_open?

        # The slot reader goes through component_for: the open palette, the
        # focus ring's only slot, comes focused and themed.
        PaletteOverlay.new(body, ratacharm_palette)
      end

      # Charming's render, render_view, render_template and its implicit
      # render("") all compose their String here, and draw never does: the
      # open palette goes over it. A screen that never opened it has no focus
      # built for the question (as in screen_exited).
      def render_with_layout(body)
        rendered = super
        (@focus && palette_open?) ? PaletteOverlay.new(rendered, ratacharm_palette) : rendered
      end

      # The palette's full-screen mouse target, for the responses draw did not
      # register it for. Charming commits the targets of a response that has
      # artifacts and keeps the last ones otherwise: the open palette's target
      # goes after them, on the current screen, and the first commit without
      # the palette drops it, or a click would run a command of the closed
      # palette. Only the mouse targets change: an artifact would carry focus
      # slots too, and with none of its own to copy it would end the layout
      # focus scope of a draw the same screen answered with before.
      def commit_render_artifacts
        super
        open = @focus && palette_open?
        return unless open || ratacharm_palette_target?

        targets = mouse_targets.reject { |target| target[:name] == :ratacharm_palette }
        targets << ratacharm_mouse_target(:ratacharm_palette, ratacharm_screen_area) if open
        register_mouse_targets(targets)
      end

      # While the palette is open the mouse is its own, as the keys are: the
      # targets alone decide. Charming asks its Shell::Sidebar first, by the
      # name of the :sidebar target and whatever is drawn over it: a click on
      # a route row under the palette navigated.
      def mouse_response
        (@focus && palette_open?) ? component_dispatch.dispatch_component_mouse : super
      end

      # Charming's `dispatch` falls back on render("") when the action renders
      # nothing; its key and mouse dispatch do not. Such a screen would keep
      # the last frame: no palette when a component's handler opens it, a
      # stale filter, the palette still painted once closed.
      def render_default_action
        super
        render if response.nil? && ((@focus && palette_open?) || ratacharm_palette_target?)
      end

      # The last frame committed the palette's mouse target: it is on screen.
      def ratacharm_palette_target?
        mouse_targets.any? { |target| target[:name] == :ratacharm_palette }
      end
    end

    # The screen's body with the open palette drawn last on the full frame.
    # Delegates assigns, panes and theme, so ControllerHelpers handles it as the view.
    class PaletteOverlay < SimpleDelegator
      def initialize(view, palette)
        super(view)
        @palette = palette
      end

      # The body draws as the Renderer draws it: callable, #draw, or a String.
      def call(frame)
        body = __getobj__
        if body.respond_to?(:call)
          body.call(frame)
        else
          frame.render_widget(body.respond_to?(:draw) ? body : RatatuiRuby::Widgets::Paragraph.new(text: Ansi.text(body.to_s)), frame.area)
        end
        @palette.draw(frame, frame.area)
      end
    end

    module ClassMethods
      # command("Label", :action) sends the method name (Symbol or String, as
      # Charming's palette); command("Label") { ... } instance_execs the block
      # on the controller.
      def command(label, action = nil, &block)
        own_palette_commands << {label: label, value: block || action}
      end

      def own_palette_commands
        @own_palette_commands ||= []
      end

      def palette_commands
        inherited = superclass.respond_to?(:palette_commands) ? superclass.palette_commands : []
        inherited + own_palette_commands
      end
    end

    def palette_open?
      focus.overlay? && focus.ring == [:ratacharm_palette]
    end

    def open_palette
      ratacharm_open_palette_with(self.class.palette_commands, placeholder: "Search commands", height: 6)
    end

    # Charming's theme picker: one command per registered theme (:dracula_dark → "Dracula Dark").
    def open_theme_palette
      themes = application.class.themes.keys.map do |name|
        {label: name.to_s.tr("_", "-").split("-").map(&:capitalize).join(" "), value: -> { use_theme(name) }}
      end
      ratacharm_open_palette_with(themes, placeholder: "Search themes", height: 10)
    end

    def close_palette
      ratacharm_close_palette_scope
      render_default_action
    end

    # The command's own response (navigate/show/quit) is the dispatch response.
    def run_palette_command(command)
      ratacharm_close_palette_scope
      value = command[:value]
      value.respond_to?(:call) ? instance_exec(&value) : send(value)
    end

    # Only a built focus can hold the palette scope (opening goes through #focus,
    # and the controller lives for the whole screen). Building it here would run
    # every slot factory on exit: one that raises breaks quit and navigation.
    def screen_exited
      ratacharm_close_palette_scope if @focus
      super
    end

    private

    def ratacharm_open_palette_with(commands, **options)
      unless palette_open?
        ratacharm_palette.reset(commands: commands, **options)
        focus.push_scope([:ratacharm_palette], origin: :ratacharm_palette)
      end
      render_default_action
    end

    def ratacharm_close_palette_scope
      focus.pop_scope while palette_open?
    end
  end
end
