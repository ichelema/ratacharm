# frozen_string_literal: true

module Ratacharm
  module Generators
    # `ratacharm generate layout [--style sidebar]`: Charming's generator with a
    # Ratacharm::Layout and Ratacharm chrome (the Shell is already in a new
    # app). No focus_ring: an explicit ring would drop the screens' panes from Tab.
    class LayoutGenerator < Charming::Generators::LayoutGenerator
      include TemplateOverrides

      private

      def controller_chrome
        class_body_block(<<~RUBY)
          layout Layouts::ApplicationLayout

          slot(:sidebar) { Ratacharm::Components::Sidebar.new(routes: application.routes.all, current: route&.name) }
          on_select :sidebar, :go_to

          key "ctrl+t", :open_theme_palette, scope: :global

          command "Theme", :open_theme_palette
          command "Quit app", :quit

          def go_to(target)
            return render_default_action if target.name == route&.name

            navigate target.name
          end
        RUBY
      end
    end
  end
end
