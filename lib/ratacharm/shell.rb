# frozen_string_literal: true

module Ratacharm
  # Opt-in app chrome, mirroring Charming's Shell::Palette for ratatui views:
  # a `command` class DSL + a memoized :palette slot wired to it. Include in a
  # base controller (with ControllerHelpers) and bind an opener:
  #
  #   include Ratacharm::Shell
  #   key "ctrl+p", :open_palette, scope: :global
  #   command "Go home" do
  #     navigate :root
  #   end
  #   command "Quit", :quit
  #
  # Commands are inherited: screens can add their own. The view must draw the
  # overlay last with the full screen area — pass `palette: palette_open? &&
  # palette` as an assign and `palette.draw(frame, area) if palette`.
  # For a route sidebar, add a Components::Sidebar slot (see examples/shell).
  module Shell
    def self.included(base)
      base.extend(ClassMethods)
      base.slot(:palette) { Components::Palette.new(commands: self.class.palette_commands) }
      base.on_select(:palette, :run_palette_command)
      base.on_cancel(:palette, :close_palette)
    end

    module ClassMethods
      # command("Label", :action) sends the symbol; command("Label") { ... }
      # instance_execs the block on the controller.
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
      @palette_open
    end

    def open_palette
      palette.reset
      @palette_open = true
      focus.push_scope([:palette], origin: :palette)
      show
    end

    def close_palette
      @palette_open = false
      focus.pop_scope
      show
    end

    # The command's own response (navigate/show/quit) is the dispatch response.
    def run_palette_command(command)
      @palette_open = false
      focus.pop_scope
      value = command[:value]
      value.is_a?(Symbol) ? send(value) : instance_exec(&value)
    end
  end
end
