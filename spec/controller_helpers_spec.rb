# frozen_string_literal: true

require "spec_helper"

module ControllerHelpersSpec
  Rect = RatatuiRuby::Layout::Rect

  class PanesView < Ratacharm::View
    def panes(_area)
      {list: Rect.new(x: 1, y: 2, width: 10, height: 3), button: Rect.new(x: 1, y: 6, width: 4, height: 1),
       decoration: Rect.new(x: 0, y: 0, width: 5, height: 1)}
    end

    def draw(frame, area) = list.draw(frame, panes(area)[:list])
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    slot(:list) { Ratacharm::Components::List.new(items: %w[a b]) }
    slot(:button) { Ratacharm::Components::Button.new(label: "go") }
    on_select :list, :show
    on_select :button, :show

    def show(_ = nil) = draw(PanesView.new(list: list, button: button))
  end

  class Label < Ratacharm::Component
    def focusable? = false

    def draw(_frame, _area) = nil
  end

  class LabelView < Ratacharm::View
    def panes(_area)
      {list: Rect.new(x: 0, y: 0, width: 10, height: 2), label: Rect.new(x: 0, y: 3, width: 5, height: 1)}
    end

    def draw(frame, area) = list.draw(frame, panes(area)[:list])
  end

  class OverlayController < Charming::Controller
    include Ratacharm::ControllerHelpers

    slot(:list) { Ratacharm::Components::List.new(items: %w[a b]) }
    slot(:label) { Label.new }
    slot(:confirm) { Ratacharm::Components::Modal.new(message: "Sure?") }

    def show(_ = nil) = draw(LabelView.new(list: list, label: label))
  end

  # Panes in the opposite order of the explicit ring, plus a focusable pane outside it.
  class RingView < Ratacharm::View
    def panes(_area)
      {list: Rect.new(x: 0, y: 0, width: 10, height: 2), extra: Rect.new(x: 0, y: 3, width: 5, height: 1),
       button: Rect.new(x: 0, y: 5, width: 5, height: 1)}
    end

    def draw(_frame, _area) = nil
  end

  class RingController < Charming::Controller
    include Ratacharm::ControllerHelpers

    focus_ring :button, :list
    slot(:list) { Ratacharm::Components::List.new(items: %w[a b]) }
    slot(:button) { Ratacharm::Components::Button.new(label: "go") }
    slot(:extra) { Ratacharm::Components::Button.new(label: "no stop") }

    def show = draw(RingView.new(list: list, button: button, extra: extra))
  end

  # The first slot of the implicit ring has no pane: the layout scope moves the focus.
  class FirstFrameView < Ratacharm::View
    def panes(_area) = {list: Rect.new(x: 0, y: 0, width: 10, height: 2)}

    def draw(_frame, _area) = nil
  end

  class FirstFrameController < Charming::Controller
    include Ratacharm::ControllerHelpers

    slot(:name) { Ratacharm::Components::TextInput.new }
    slot(:list) { Ratacharm::Components::List.new(items: %w[a b]) }

    def show = draw(FirstFrameView.new(name: name, list: list))
  end

  # Layout-only panes named like Kernel and Charming::Controller methods, and a hidden pane.
  class KernelPanesView < Ratacharm::View
    def panes(_area)
      {format: Rect.new(x: 0, y: 0, width: 2, height: 1), display: Rect.new(x: 0, y: 1, width: 2, height: 1),
       screen: Rect.new(x: 0, y: 2, width: 2, height: 1), list: nil, button: Rect.new(x: 1, y: 6, width: 4, height: 1)}
    end

    def draw(_frame, _area) = nil
  end

  # A list pane and a :details pane that only the explicit focus_ring names.
  class DetailsView < Ratacharm::View
    def panes(_area) = {list: Rect.new(x: 0, y: 0, width: 10, height: 2), details: Rect.new(x: 0, y: 3, width: 10, height: 2)}

    def draw(_frame, _area) = nil
  end

  class DetailsController < Charming::Controller
    include Ratacharm::ControllerHelpers

    focus_ring :details, :list
    slot(:list) { Ratacharm::Components::List.new(items: %w[a b]) }

    def show = draw(DetailsView.new(list: list))
  end

  # Panes from the spec: Rects, or nil/false for hidden ones.
  class PlacedView < Ratacharm::View
    def panes(_area) = {list: list_at, name: name_at}

    def draw(frame, _area)
      list.draw(frame, list_at) if list_at
      name.draw(frame, name_at) if name_at
    end
  end

  class PlacedController < Charming::Controller
    include Ratacharm::ControllerHelpers

    slot(:list) { Ratacharm::Components::List.new(items: %w[a b c]) }
    slot(:name) { Ratacharm::Components::TextInput.new(value: "abcdefgh") }
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end

  # A list pane from view math (`area.height - 6`) that starts above a short screen.
  module Offscreen
    class ShowView < Ratacharm::View
      def panes(area) = {list: Rect.new(x: 0, y: area.height - 6, width: 12, height: 6)}

      def draw(frame, area)
        list.draw(frame, panes(area)[:list])
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "picked=#{picked}"), Rect.new(x: 13, y: 0, width: 13, height: 1))
      end
    end

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      on_select :list, :pick
      slot(:list) { Ratacharm::Components::List.new(items: %w[alpha beta gamma delta epsilon zeta]) }

      def show = draw(ShowView.new(list: list, picked: @picked))

      def pick(item) = (@picked = item) && show
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end

  class ThemedApplication < Charming::Application
    theme :nord, built_in: "nord"
    theme :mocha, built_in: "catppuccin-mocha"
    routes { root "home#show" }
  end

  # A slot's reader is a private method of the screen's controller, so it hides
  # a mixin method of the same name: the mixins' own helpers carry a prefix.
  # These are the names they had before: a screen may name its slots so.
  OLD_HELPER_NAMES = %i[compose layout_slots sync_view register_view_artifacts layout_focus_slots app_slot?
    focusable_slot? overlay_slot screen_area mouse_target open_palette_with close_palette_scope].freeze

  Tag = SpecSupport::Tag

  # One row per tag, below the layout's one-row header.
  class TagsView < Ratacharm::View
    def panes(area)
      tags.keys.each_with_index.to_h { |name, row| [name, Rect.new(x: area.x, y: area.y + row, width: area.width, height: 1)] }
    end

    def draw(frame, area) = panes(area).each { |name, rect| tags[name].draw(frame, rect) }
  end

  class HeaderLayout < Ratacharm::Layout
    def content_area(area) = Rect.new(x: area.x, y: area.y + 1, width: area.width, height: area.height - 1)
  end

  # A base controller with the mixins (and Shell, as the generated
  # ApplicationController): screens subclass it and declare their slots.
  def self.base_controller(shell:, layout: nil)
    Class.new(Charming::Controller) do
      include Ratacharm::ControllerHelpers
      include Ratacharm::Shell if shell

      layout(layout) if layout
    end
  end

  # A screen whose slots carry the old helper names, under a layout.
  def self.old_names_controller(shell:)
    Class.new(base_controller(shell: shell, layout: HeaderLayout)) do
      OLD_HELPER_NAMES.each { |name| slot(name) { Tag.new(text: name.to_s) } }

      def show = draw(TagsView.new(tags: OLD_HELPER_NAMES.to_h { |name| [name, component_for(name)] }))
    end
  end

  class ComposeView < Ratacharm::View
    def panes(area) = {compose: area}

    def draw(frame, area) = compose.draw(frame, area)
  end

  # A dropdown pane above a List pane, first in Tab order: the view draws it
  # last, so its open list paints over the List's first rows.
  module Dropdown
    COLORS = %w[red green blue].freeze

    class ShowView < Ratacharm::View
      def panes(_area)
        {color: Rect.new(x: 2, y: 1, width: 24, height: color.height), files: Rect.new(x: 2, y: 2, width: 30, height: 5)}
      end

      def draw(frame, area)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
        files.draw(frame, panes(area)[:files])
        color.draw(frame, panes(area)[:color])
      end
    end

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      on_select :color, :pick
      on_select :files, :open_file
      slot(:color) { Ratacharm::Components::Select.new(options: COLORS) }
      slot(:files) { Ratacharm::Components::List.new(items: %w[notes.txt todo.txt readme.md log.txt]) }

      def show
        @log ||= []
        draw ShowView.new(color: color, files: files, log: "#{@log.join(",")} focus=#{focus.current}")
      end

      def pick(option) = (@log << "pick=#{option}") && show

      def open_file(item) = (@log << "opened #{item}") && show
    end

    # The same Select as a Form's field, or framed by a Block.
    class FormController < HomeController
      slot(:color) { Ratacharm::Components::Form.new(fields: [{name: :color, input: Ratacharm::Components::Select.new(options: COLORS)}]) }
    end

    class BlockController < HomeController
      slot(:color) { Ratacharm::Components::Block.new(child: Ratacharm::Components::Select.new(options: COLORS)) }
    end

    class BlockFormController < HomeController
      slot(:color) do
        form = Ratacharm::Components::Form.new(fields: [{name: :color, input: Ratacharm::Components::Select.new(options: COLORS)}])
        Ratacharm::Components::Block.new(child: form)
      end
    end

    # The Select on the screen's last row, its pane from rect: the dropdown
    # opens above the field, over the List. The Select's pane comes first, so
    # only open? puts its target after the List's.
    class BottomView < ShowView
      def panes(area)
        {color: color.rect(Rect.new(x: 2, y: area.bottom - 1, width: 24, height: 1)), files: Rect.new(x: 2, y: 1, width: 30, height: area.height - 2)}
      end
    end

    class BottomController < HomeController
      def show
        @log ||= []
        draw BottomView.new(color: color, files: files, log: "#{@log.join(",")} focus=#{focus.current}")
      end
    end

    class BottomApplication < Charming::Application
      routes { root "bottom#show" }
    end

    # The same with the Select in a Form, or in a Form framed by a Block. The
    # List's pane ends above the field's row, so the click that opens the
    # dropdown reaches the form.
    class BottomFormView < ShowView
      def panes(area)
        {color: color.rect(Rect.new(x: 2, y: area.bottom - 2, width: 24, height: 1)),
         files: Rect.new(x: 2, y: 1, width: 30, height: area.height - 2)}
      end
    end

    class BottomBlockFormView < ShowView
      def panes(area)
        {color: color.rect(Rect.new(x: 2, y: area.bottom - 5, width: 24, height: 1)),
         files: Rect.new(x: 2, y: 1, width: 30, height: area.height - 5)}
      end
    end

    class BottomFormController < HomeController
      on_submit :color, :saved
      slot(:color) { Ratacharm::Components::Form.new(fields: [{name: :color, input: Ratacharm::Components::Select.new(options: COLORS)}]) }

      def show
        @log ||= []
        draw BottomFormView.new(color: color, files: files, log: "#{@log.join(",")} focus=#{focus.current}")
      end

      def saved(values) = (@log << "saved=#{values[:color]}") && show
    end

    class BottomBlockFormController < BottomFormController
      slot(:color) do
        form = Ratacharm::Components::Form.new(fields: [{name: :color, input: Ratacharm::Components::Select.new(options: COLORS)}])
        Ratacharm::Components::Block.new(child: form)
      end

      def show
        @log ||= []
        draw BottomBlockFormView.new(color: color, files: files, log: "#{@log.join(",")} focus=#{focus.current}")
      end
    end

    class BottomFormApplication < Charming::Application
      routes { root "bottom_form#show" }
    end

    class BottomBlockFormApplication < Charming::Application
      routes { root "bottom_block_form#show" }
    end

    # An app's component whose open? takes a node: no dropdown, not the protocol.
    class Folders < Ratacharm::Component
      def open?(_node) = true

      def height = 1

      def draw(_frame, _area) = nil
    end

    class FoldersController < HomeController
      slot(:color) { Folders.new }
    end

    # The same panes named by Strings (registered only, never drawn).
    class StringsView < ShowView
      def panes(area) = super.transform_keys(&:to_s)
    end

    class StringsController < HomeController
      def show = draw(StringsView.new(color: color, files: files, log: ""))
    end

    class ModalController < HomeController
      slot(:confirm) { Ratacharm::Components::Modal.new(message: "Sure?") }
    end

    # Two dropdowns side by side above the List.
    class TwoView < Ratacharm::View
      def panes(_area)
        {color: Rect.new(x: 2, y: 1, width: 12, height: color.height), size: Rect.new(x: 16, y: 1, width: 12, height: size.height),
         files: Rect.new(x: 2, y: 2, width: 30, height: 5)}
      end

      def draw(_frame, _area) = nil
    end

    class TwoController < HomeController
      slot(:size) { Ratacharm::Components::Select.new(options: %w[s m l]) }

      def show = draw(TwoView.new(color: color, size: size, files: files))
    end

    # An explicit ring, and a pane for a slot nothing reads: building it raises.
    class UnreadView < Ratacharm::View
      def panes(_area) = {color: Rect.new(x: 2, y: 1, width: 24, height: color.height), files: Rect.new(x: 2, y: 2, width: 30, height: 5)}

      def draw(_frame, _area) = nil
    end

    class UnreadController < Charming::Controller
      include Ratacharm::ControllerHelpers

      focus_ring :color
      slot(:color) { Ratacharm::Components::Select.new(options: COLORS) }
      slot(:files) { raise "the files slot was built" }

      def show = draw(UnreadView.new(color: color))
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end

  # A full-width Select above a List, and a Toast listed and drawn last at the
  # top right, as its contract asks: the box covers the open list's "red" row.
  module DropdownToast
    class ShowView < Ratacharm::View
      def panes(area)
        {color: Rect.new(x: 0, y: 1, width: area.width, height: color.height), files: Rect.new(x: 0, y: 2, width: area.width, height: 5),
         toast: toast.rect(area)}
      end

      def draw(frame, area)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 0, width: 30, height: 1))
        files.draw(frame, panes(area)[:files])
        color.draw(frame, panes(area)[:color])
        toast.draw(frame, area)
      end
    end

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      on_select :color, :pick
      on_cancel :toast, :dismiss
      slot(:color) { Ratacharm::Components::Select.new(options: Dropdown::COLORS) }
      slot(:files) { Ratacharm::Components::List.new(items: %w[notes.txt todo.txt]) }
      slot(:toast) { Ratacharm::Components::Toast.new(message: "saved") }

      def show
        @log ||= []
        draw ShowView.new(color: color, files: files, toast: toast, log: @log.join(","))
      end

      def pick(option) = (@log << "pick=#{option}") && show

      def dismiss = (@log << "dismissed") && show
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end

  # A Form with a Select field above a Table: the open list covers the Table's
  # first rows ("docs" at row 4, on "row 1").
  module FormOverTable
    class ShowView < Ratacharm::View
      def panes(_area)
        {form: Rect.new(x: 0, y: 1, width: 30, height: form.height), table: Rect.new(x: 0, y: 4, width: 40, height: 5)}
      end

      def draw(frame, area)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
        table.draw(frame, panes(area)[:table])
        form.draw(frame, panes(area)[:form])
      end
    end

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      on_select :table, :open_row
      slot(:form) { Ratacharm::Components::Form.new(fields: [{name: :section, input: Ratacharm::Components::Select.new(options: %w[intro docs faq])}]) }
      slot(:table) { Ratacharm::Components::Table.new(rows: [["row 1"], ["row 2"], ["row 3"]]) }

      def show
        @log ||= []
        draw ShowView.new(form: form, table: table, log: "#{@log.join(",")} section=#{form.values[:section]} focus=#{focus.current}")
      end

      def open_row(row) = (@log << "opened #{row.join}") && show
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end

  # Charming's own Shell::Sidebar down the left edge, its route rows on rows 2
  # ("root") and 3 ("other"), and a Select from column 6 of row 1, listed and
  # drawn after it: the open list covers the route rows from column 6 on.
  module SidebarDropdown
    SIDEBAR = Rect.new(x: 0, y: 0, width: 20, height: 6)

    class ShowView < Ratacharm::View
      def panes(_area) = {sidebar: SIDEBAR, color: Rect.new(x: 6, y: 1, width: 14, height: color.height)}

      def draw(frame, area)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "#{screen_name}\n\nroot\nother"), SIDEBAR)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 7, width: area.width, height: 1))
        color.draw(frame, panes(area)[:color])
      end
    end

    class BaseController < Charming::Controller
      include Ratacharm::ControllerHelpers
      include Charming::Shell::Sidebar

      focus_ring :color, :sidebar
      on_select :color, :pick
      slot(:color) { Ratacharm::Components::Select.new(options: Dropdown::COLORS) }

      def show
        @log ||= []
        draw ShowView.new(color: color, screen_name: "#{route.name} screen", log: @log.join(","))
      end

      def pick(option) = (@log << "pick=#{option}") && show
    end

    class HomeController < BaseController
    end

    class OtherController < BaseController
    end

    # A dialog: its open overlay scope gets the whole screen, the route rows too.
    class DialogController < BaseController
      slot(:confirm) { SpecSupport::Tag.new(text: "confirm") }
    end

    class Application < Charming::Application
      routes do
        root "home#show"
        screen :other, "other#show"
      end
    end

    # The same screens with Charming's own palette too, closed, as Charming's
    # app shell includes both modules.
    module WithPalette
      class BaseController < SidebarDropdown::BaseController
        include Charming::Shell::Palette
      end

      class HomeController < BaseController
      end

      class OtherController < BaseController
      end

      class Application < Charming::Application
        routes do
          root "home#show"
          screen :other, "other#show"
        end
      end
    end
  end

  # Two panes that take keys, and actions that answer without any: Charming's
  # render of a String, and nothing at all (its implicit render("")).
  module TextFrame
    class ShowView < Ratacharm::View
      def panes(_area) = {colors: Rect.new(x: 0, y: 0, width: 10, height: 3), name: Rect.new(x: 0, y: 4, width: 20, height: 1)}

      def draw(frame, area)
        panes(area).each { |slot, rect| public_send(slot).draw(frame, rect) }
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log=#{log} active=#{active}"), Rect.new(x: 0, y: 6, width: 40, height: 1))
      end
    end

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      key "f1", :help, scope: :global
      key "f2", :noop, scope: :global
      key "x", :show
      on_select :colors, :log
      on_submit :name, :log
      slot(:colors) { Ratacharm::Components::List.new(items: %w[red green blue]) }
      slot(:name) { Ratacharm::Components::TextInput.new }

      def show = draw(ShowView.new(colors: colors, name: name, log: @log, active: focus.current))

      def help = render("help text")

      def noop = nil

      def log(value) = (@log = value) && show
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end

  # Charming's own palette next to its sidebar, on a screen that answers with
  # render: Charming registers no mouse target for the palette, so the body's
  # pane keeps its own under it.
  module CharmingPalette
    NOTES = Charming::Layout::Rect.new(x: 20, y: 0, width: 20, height: 6)

    class Body
      def render = "notes"

      def render_artifacts = [Charming::RenderArtifacts.new(focus_slots: %i[notes], mouse_targets: [{name: :notes, rect: NOTES, inner_rect: NOTES}])]
    end

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers
      include Charming::Shell::Sidebar
      include Charming::Shell::Palette

      slot(:notes) { SpecSupport::Tag.new(text: "notes") }

      def show = render(Body.new)
    end
  end
end

module ControllerHelpersSpec
  # A TextInput, a Block around a plain View, then a List, plus panes of a
  # plain View, a nil slot, and Charming components with and without keys.
  module DeadStops
    class Panel < Ratacharm::View
      def draw(_frame, _area) = nil
    end

    class ShowView < Ratacharm::View
      def panes(_area) = %i[name panel list].each_with_index.to_h { |slot, row| [slot, Rect.new(x: 0, y: 1 + row * 3, width: 20, height: 3)] }

      def draw(frame, area)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 0, width: 20, height: 1))
        list.draw(frame, panes(area)[:list])
      end
    end

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      on_select :list, :picked
      slot(:name) { Ratacharm::Components::TextInput.new }
      slot(:panel) { Ratacharm::Components::Block.new(child: Panel.new) }
      slot(:list) { Ratacharm::Components::List.new(items: %w[alpha beta]) }

      def show = draw(ShowView.new(list: list, log: @log))

      def picked(item) = (@log = "picked=#{item}") && show
    end

    class MixedView < Ratacharm::View
      def panes(_area) = %i[view blank badge query].each_with_index.to_h { |slot, row| [slot, Rect.new(x: 0, y: row, width: 10, height: 1)] }

      def draw(_frame, _area) = nil
    end

    class MixedController < Charming::Controller
      include Ratacharm::ControllerHelpers

      slot(:view) { Panel.new }
      slot(:blank) { nil }
      slot(:badge) { Charming::Components::Badge.new("v1") }
      slot(:query) { Charming::Components::TextInput.new }

      def show = draw(MixedView.new)
    end

    class QuietBlock < Ratacharm::Components::Block
      def focusable? = false
    end

    class Card < Ratacharm::Components::Block
      def focusable? = !@disabled && super
    end

    # A reading pane and a Select, with a List and a Toast on demand.
    class MenuView < Ratacharm::View
      def panes(_area)
        panes = {panel: Rect.new(x: 0, y: 0, width: 10, height: 1), color: Rect.new(x: 0, y: 1, width: 10, height: color.height)}
        if full
          panes[:list] = Rect.new(x: 12, y: 0, width: 10, height: 2)
          panes[:toast] = Rect.new(x: 24, y: 0, width: 10, height: 2)
        end
        panes
      end

      def draw(frame, area) = color.draw(frame, panes(area)[:color])
    end

    class MenuController < Charming::Controller
      include Ratacharm::ControllerHelpers

      key "ctrl+s", :fill
      on_select :color, :show
      slot(:panel) { Ratacharm::Components::Block.new(child: Panel.new) }
      slot(:color) { Ratacharm::Components::Select.new(options: %w[red green]) }
      slot(:list) { Ratacharm::Components::List.new(items: %w[a]) }
      slot(:toast) { Ratacharm::Components::Toast.new(message: "saved") }

      def show(_ = nil) = draw(MenuView.new(color: color, full: @full))

      def fill = (@full = true) && show
    end

    # Reading panes only, a Label and a Block that decline their stop among
    # them, a Toast on demand, and a TextInput declared but shown nowhere.
    class ReadingView < Ratacharm::View
      def panes(_area)
        names = %i[stats badge label quiet card]
        names << :toast if notice
        names.each_with_index.to_h { |slot, row| [slot, Rect.new(x: 0, y: row, width: 10, height: 1)] }
      end

      def draw(frame, area)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 7, width: 20, height: 1))
      end
    end

    class ReadingController < Charming::Controller
      include Ratacharm::ControllerHelpers

      key "x", :mark
      key "ctrl+s", :notify
      key "ctrl+k", :expire
      on_cancel :toast, :expire
      slot(:card) { Card.new(child: Panel.new) }
      slot(:quiet) { QuietBlock.new(child: Ratacharm::Components::TextInput.new) }
      slot(:toast) { Ratacharm::Components::Toast.new(message: "saved") }
      slot(:stats) { Ratacharm::Components::Block.new(child: Ratacharm::Components::Block.new(child: Panel.new)) }
      slot(:badge) { Charming::Components::Badge.new("v1") }
      slot(:label) { Ratacharm::Components::Block.new(child: ControllerHelpersSpec::Label.new) }
      slot(:search) { Ratacharm::Components::TextInput.new }

      def show = draw(ReadingView.new(log: @log, notice: @notice))

      def mark = (@log = "x pressed") && show

      def notify = (@notice = true) && show

      def expire
        @notice = false
        show
      end
    end

    class ReadingApplication < Charming::Application
      routes { root "reading#show" }
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end
end

RSpec.describe Ratacharm::ControllerHelpers do
  let(:controller) { build_controller(ControllerHelpersSpec::HomeController, app: ControllerHelpersSpec::Application.new) }

  it "responds with the view itself as the body (no String coercion)" do
    response = controller.dispatch(:show)

    expect(response.body).to be_a(ControllerHelpersSpec::PanesView)
    expect(response).to render_text("> a", width: 20, height: 6)
  end

  it "registers declared panes as focus slots and mouse targets, skipping layout-only ones" do
    controller.dispatch(:show)

    targets = controller.mouse_targets
    expect(targets.map { |target| target[:name] }).to eq(%i[list button])
    expect(targets.first[:rect]).to have_attributes(x: 1, y: 2, width: 10, height: 3)
  end

  it "routes a click inside a pane to its component with pane-local coordinates" do
    controller.dispatch(:show)
    controller.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 3, y: 3))

    expect(controller.send(:component_for, :list).selected_item).to eq("b")
  end

  it "gives an open overlay scope without a pane the whole screen for the mouse, above the panes" do
    overlay = build_controller(ControllerHelpersSpec::OverlayController, app: ControllerHelpersSpec::Application.new)
    overlay.dispatch(:show)
    overlay.focus.push_scope([:confirm], origin: :modal)
    overlay.dispatch(:show)
    received = []
    overlay.send(:component_for, :confirm).define_singleton_method(:handle_mouse) { |event| received << [event.x, event.y] and nil }

    overlay.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 3, y: 1)) # on the list's pane

    expect(received).to eq([[3, 1]]) # screen coordinates, the list underneath untouched
    expect(overlay.send(:component_for, :list).selected_item).to eq("a")
    expect(overlay.mouse_targets.last).to include(name: :confirm)
  end

  it "drops clicks beside the panes of an open dialog's slots: no button is pressed, as in Charming" do
    controller.dispatch(:show)
    controller.focus.push_scope([:button], origin: :modal)
    controller.dispatch(:show)
    received = []
    controller.send(:component_for, :button).define_singleton_method(:handle_mouse) { |event| received << [event.x, event.y] and nil }

    controller.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 3, y: 3)) # the list's pane, behind the dialog
    controller.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 2, y: 6)) # the button's own pane

    expect(received).to eq([[1, 0]])
    expect(controller.send(:component_for, :list).selected_item).to eq("a")
    expect(controller.focus.current).to eq(:button)
  end

  it "lets the panes of an open scope's own slots take their clicks, pane-local, as Charming does" do
    controller.dispatch(:show)
    controller.focus.push_scope(%i[list button], origin: :modal)
    controller.dispatch(:show)
    pressed = []
    controller.send(:component_for, :button).define_singleton_method(:handle_mouse) { |event| pressed << [event.x, event.y] and nil }

    controller.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 3, y: 3)) # the focused list's pane, row 1
    expect(controller.send(:component_for, :list).selected_item).to eq("b")

    controller.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 2, y: 6)) # the other slot's pane
    expect([controller.focus.current, pressed]).to eq([:button, [[1, 0]]])
  end

  it "drops the previous view's mouse targets when a view without panes draws" do
    controller.dispatch(:show)
    controller.define_singleton_method(:show) { |_ = nil| draw(Ratacharm::View.new) }
    controller.dispatch(:show)

    expect(controller.mouse_targets).to be_empty
  end

  it "admits Ratacharm components into the implicit focus ring, next to Charming's" do
    expect(controller.focus.ring).to eq(%i[list button])

    mixed = Class.new(ControllerHelpersSpec::HomeController) { slot(:query) { Charming::Components::TextInput.new } }
    expect(build_controller(mixed, app: ControllerHelpersSpec::Application.new).focus.ring).to eq(%i[list button query])
  end

  it "keeps non-focusable components (overlays, display-only) off the Tab stops, not off the mouse" do
    overlays = build_controller(ControllerHelpersSpec::OverlayController, app: ControllerHelpersSpec::Application.new)
    expect(overlays.focus.ring).to eq(%i[list])

    overlays.dispatch(:show)
    expect(overlays.mouse_targets.map { |target| target[:name] }).to eq(%i[list label])

    overlays.dispatch_key(key_event("tab"))
    expect(overlays.focus.current).to eq(:list)
  end

  it "keeps a plain View and a keyless Charming component off the Tab stops of the panes, not an empty slot" do
    mixed = build_controller(ControllerHelpersSpec::DeadStops::MixedController, app: ControllerHelpersSpec::DeadStops::Application.new)
    mixed.dispatch(:show)

    expect(mixed.focus.ring).to eq(%i[blank query])
  end

  it "keeps the panes that do not decline as stops when none takes keys, so a slot without a pane gets none" do
    reading = build_controller(ControllerHelpersSpec::DeadStops::ReadingController, app: ControllerHelpersSpec::DeadStops::ReadingApplication.new)
    reading.dispatch(:show)
    expect(reading.focus.ring).to eq(%i[stats badge card])

    reading.dispatch_key(key_event("x"))
    expect(reading.send(:component_for, :search).value).to eq("")
    expect(reading.dispatch_key(key_event("x")).body.assigns[:log]).to eq("x pressed")
  end

  it "keeps the panes and their focus when a Toast is the only pane that takes keys" do
    reading = build_controller(ControllerHelpersSpec::DeadStops::ReadingController, app: ControllerHelpersSpec::DeadStops::ReadingApplication.new)
    reading.dispatch(:show)
    reading.dispatch_key(key_event("tab"))

    reading.dispatch_key(key_event("ctrl+s"))
    expect([reading.focus.ring, reading.focus.current]).to eq([%i[stats badge card toast], :badge])

    reading.dispatch_key(key_event("ctrl+k"))
    expect([reading.focus.ring, reading.focus.current]).to eq([%i[stats badge card], :badge])
  end

  it "leaves a dead pane off the Tab stops while a Toast shows next to a pane that takes keys" do
    menu = build_controller(ControllerHelpersSpec::DeadStops::MenuController, app: ControllerHelpersSpec::DeadStops::Application.new)
    menu.dispatch(:show)
    menu.dispatch_key(key_event("ctrl+s"))

    expect(menu.focus.ring).to eq(%i[color list toast])
  end

  # The accepted case: a click reaches the pane and the dropdown stays open.
  it "brings the dead panes along while an open Select is the only pane that takes keys" do
    menu = build_controller(ControllerHelpersSpec::DeadStops::MenuController, app: ControllerHelpersSpec::DeadStops::Application.new)
    menu.dispatch(:show)
    expect(menu.focus.ring).to eq(%i[color])

    menu.dispatch_key(key_event("enter"))
    expect([menu.focus.ring, menu.focus.current]).to eq([%i[panel color], :color])

    menu.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 1, y: 0))
    expect([menu.focus.current, menu.send(:component_for, :color).open?]).to eq([:panel, true])

    menu.dispatch_key(key_event("tab"))
    expect([menu.focus.current, menu.send(:component_for, :color).open?]).to eq([:color, true])

    menu.dispatch_key(key_event("escape"))
    expect([menu.focus.ring, menu.focus.current, menu.send(:component_for, :color).open?]).to eq([%i[color], :color, false])
  end

  it "keeps a keyless Charming component off the Tab stops of a view without panes" do
    paneless = Class.new(Charming::Controller) do
      include Ratacharm::ControllerHelpers

      slot(:badge) { Charming::Components::Badge.new("v1") }
      slot(:query) { Charming::Components::TextInput.new }
    end

    expect(build_controller(paneless, app: ControllerHelpersSpec::Application.new).focus.ring).to eq(%i[query])
  end

  it "takes one Tab past a Block around a plain View to the List, end to end" do
    frames = run_app(ControllerHelpersSpec::DeadStops::Application.new, keystroke("tab"), keystroke("enter"), width: 20, height: 10)

    expect(frames.last).to include("log: picked=alpha")
  end

  it "syncs focused through an explicit ring, skipping assigns that are no component" do
    first = Ratacharm::Components::Button.new(label: "x")
    second = Ratacharm::Components::Button.new(label: "y")
    second.focused = true
    controller_class = Class.new(Charming::Controller) do
      include Ratacharm::ControllerHelpers

      focus_ring :one, :two
      define_method(:show) { draw Ratacharm::View.new(one: first, two: second, count: 3) }
    end

    build_controller(controller_class).dispatch(:show)

    expect([first.focused, second.focused]).to eq([true, false])
  end

  it "keeps focused on an assign named after a component-less ring entry, holding another slot's component" do
    editor = Ratacharm::Components::Button.new(label: "x")
    controller_class = Class.new(Charming::Controller) do
      include Ratacharm::ControllerHelpers

      focus_ring :one, :two
      slot(:editor) { editor }
      define_method(:show) { draw Ratacharm::View.new(one: component_for(:editor)) }
    end

    build_controller(controller_class).dispatch(:show)

    expect(editor.focused).to be(true)
  end

  # Charming memoizes a slot once its factory returns: a read inside the factory
  # must not build the focused slot again.
  it "builds a focused slot whose factory reads another slot once, flagging it when read" do
    controller_class = Class.new(Charming::Controller) do
      include Ratacharm::ControllerHelpers

      focus_ring :list, :detail
      slot(:list) { Ratacharm::Components::List.new(items: %w[a b]) }
      slot(:detail) { SpecSupport::Tag.new(text: "about #{list.selected_item}") }
      define_method(:show) { draw Ratacharm::View.new(list: list, detail: (detail if focused?(:detail))) }
    end
    controller = build_controller(controller_class)
    controller.dispatch(:show)
    controller.dispatch_key(key_event("tab"))

    expect([controller.component_for(:detail).focused, controller.component_for(:list).focused]).to eq([true, false])
  end

  # Charming's deprecated convention builds the component again on every call.
  it "leaves a focused slot resolved by its method alone when other slots are read" do
    controller_class = Class.new(Charming::Controller) do
      include Ratacharm::ControllerHelpers

      focus_ring :editor, :list
      slot(:list) { Ratacharm::Components::List.new(items: %w[a b]) }
      attr_reader :built

      define_method(:show) { draw Ratacharm::View.new(editor: editor, list: list) }

      private

      def editor = (@built = built.to_i + 1) && SpecSupport::Tag.new(text: "e")
    end
    allow(Charming).to receive(:deprecate) # its warning is no part of this example
    controller = build_controller(controller_class)
    controller.dispatch(:show)

    expect { 3.times { controller.component_for(:list) } }.not_to change(controller, :built)
    expect(controller.component_for("editor").focused).to be(true) # no memo: matched by its name, a String too
  end

  # A Block hands its flag to its child, which may be a slot of its own.
  it "keeps the focused Block's child focused when its slot is read" do
    controller_class = Class.new(Charming::Controller) do
      include Ratacharm::ControllerHelpers

      focus_ring :panel
      slot(:input) { Ratacharm::Components::TextInput.new }
      slot(:panel) { Ratacharm::Components::Block.new(child: input, title: "Name") }
      define_method(:show) { draw Ratacharm::View.new(panel: panel) }
    end
    controller = build_controller(controller_class)
    controller.dispatch(:show)

    expect(controller.component_for(:input).focused).to be(true)
  end

  it "keeps the child of nested focused Blocks focused when its slot is read" do
    controller_class = Class.new(Charming::Controller) do
      include Ratacharm::ControllerHelpers

      focus_ring :panel
      slot(:input) { Ratacharm::Components::TextInput.new }
      slot(:inner) { Ratacharm::Components::Block.new(child: input, title: "Name") }
      slot(:panel) { Ratacharm::Components::Block.new(child: inner, title: "Form") }
      define_method(:show) { draw Ratacharm::View.new(panel: panel) }
    end
    controller = build_controller(controller_class)
    controller.dispatch(:show)

    expect([controller.component_for(:inner).focused, controller.component_for(:input).focused]).to eq([true, true])
  end

  # Only a Block hands its flag to its child: another component's child, maybe
  # a method that takes an argument or another slot's component, is no frame.
  it "keeps the child rule to Blocks" do
    tree_class = Class.new(SpecSupport::Tag) { def child(index) = index }
    linked_class = Class.new(SpecSupport::Tag) { attr_accessor :child }

    flags = [tree_class, linked_class].map do |master_class|
      controller_class = Class.new(Charming::Controller) do
        include Ratacharm::ControllerHelpers

        focus_ring :master, :detail
        slot(:detail) { SpecSupport::Tag.new(text: "d") }
        slot(:master) { master_class.new(text: "m").tap { |master| master.child = detail if master.respond_to?(:child=) } }
        define_method(:show) { draw Ratacharm::View.new(master: master, detail: detail) }
      end
      controller = build_controller(controller_class)
      controller.dispatch(:show)
      controller.component_for(:detail).focused
    end

    expect(flags).to eq([false, false])
  end

  # Block#height runs the live title too, before the draw: a pane sized with it.
  it "draws the focused Block's child with its cursor when a live title reads the child's slot" do
    view_class = Class.new(Ratacharm::View) do
      def panes(area) = {panel: area.with(height: panel.height)}

      def draw(frame, area) = panel.draw(frame, panes(area)[:panel])
    end
    controller_class = Class.new(Charming::Controller) do
      include Ratacharm::ControllerHelpers

      focus_ring :panel
      slot(:entry) { Ratacharm::Components::Form.new(fields: [{name: :title, input: Ratacharm::Components::TextInput.new}]) }
      slot(:panel) { Ratacharm::Components::Block.new(child: entry, title: -> { "Edit #{entry.height}" }) }
      define_method(:show) { draw view_class.new(panel: panel) }
    end
    body = build_controller(controller_class).dispatch(:show).body

    cursor = headless(30, 6) do
      Ratacharm::Renderer.new.render(body)
      RatatuiRuby.get_cursor_position
    end

    expect(cursor).to eq([3, 2]) # in the field, as with a static title; [0, 0] when unfocused
  end

  it "flags the focused slot's component when component_for reads it under another slot's name" do
    controller_class = Class.new(Charming::Controller) do
      include Ratacharm::ControllerHelpers

      focus_ring :main
      slot(:main) { SpecSupport::Tag.new(text: "m") }
      slot(:current) { main }
      define_method(:show) { draw Ratacharm::View.new(main: main) }
    end
    controller = build_controller(controller_class)
    controller.dispatch(:show)

    expect(controller.component_for(:current).focused).to be(true)
  end

  it "syncs focused onto component assigns from the focus ring" do
    controller.dispatch(:show)
    list = controller.send(:component_for, :list)
    button = controller.send(:component_for, :button)
    expect([list.focused, button.focused]).to eq([true, false])

    controller.dispatch_key(key_event("tab"))
    expect([list.focused, button.focused]).to eq([false, true])
  end

  it "marks the focused slot's component under any assign name" do
    controller.define_singleton_method(:show) { |_ = nil| draw(Ratacharm::View.new(list: list, primary: list, field: button)) }
    controller.dispatch(:show)

    expect([controller.send(:component_for, :list).focused, controller.send(:component_for, :button).focused]).to eq([true, false])
  end

  it "keeps an explicit focus_ring's order and members as the Tab stops after a draw" do
    ringed = build_controller(ControllerHelpersSpec::RingController, app: ControllerHelpersSpec::Application.new)
    ringed.dispatch(:show)

    expect(ringed.focus.ring).to eq(%i[button list])
    expect(ringed.mouse_targets.map { |target| target[:name] }).to eq(%i[list extra button])
    ringed.dispatch_key(key_event("tab"))
    expect(ringed.focus.current).to eq(:list)

    ringed.define_singleton_method(:show) { draw(ControllerHelpersSpec::FirstFrameView.new(list: list)) }
    ringed.dispatch(:show)
    expect(ringed.focus.ring).to eq(%i[list]) # the button has no pane now
  end

  it "keeps the panes of focus_ring entries that have no slot" do
    details = build_controller(ControllerHelpersSpec::DetailsController, app: ControllerHelpersSpec::Application.new)
    details.dispatch(:show)

    expect(details.focus.ring).to eq(%i[details list])
    expect(details.mouse_targets.map { |target| target[:name] }).to eq(%i[list details])
  end

  it "shows the focus where the keys go on the first frame, after Charming commits the panes" do
    first = build_controller(ControllerHelpersSpec::FirstFrameController, app: ControllerHelpersSpec::Application.new)
    first.dispatch(:show)

    expect(first.focus.current).to eq(:list)
    expect([first.send(:component_for, :name).focused, first.send(:component_for, :list).focused]).to eq([false, true])
  end

  it "skips hidden panes and layout-only panes named like Kernel or Charming::Controller methods" do
    controller.define_singleton_method(:show) { |_ = nil| draw(ControllerHelpersSpec::KernelPanesView.new) }

    expect { controller.dispatch(:show) }.not_to output.to_stdout
    expect(controller.mouse_targets.map { |target| target[:name] }).to eq(%i[button])
  end

  describe "panes partly off the screen" do
    def rect(x, y, width, height) = ControllerHelpersSpec::Rect.new(x: x, y: y, width: width, height: height)

    def placed(list_at, name_at = nil, width: 80, height: 24)
      build_controller(ControllerHelpersSpec::PlacedController, app: ControllerHelpersSpec::Application.new,
        screen: Charming::Screen.new(width: width, height: height)).tap do |controller|
        controller.define_singleton_method(:show) { draw(ControllerHelpersSpec::PlacedView.new(list: list, name: name, list_at: list_at, name_at: name_at)) }
        controller.dispatch(:show)
      end
    end

    def target(controller, name) = controller.mouse_targets.find { |target| target[:name] == name }

    it "registers the part at non-negative coordinates as the pane's rect and inner_rect" do
      target = target(placed(rect(-3, -2, 10, 6)), :list)

      expect(target[:rect]).to have_attributes(x: 0, y: 0, width: 7, height: 4)
      expect(target[:inner_rect]).to have_attributes(x: 0, y: 0, width: 7, height: 4)
    end

    it "registers the part on the screen of a pane past its right and bottom edges" do
      target = target(placed(rect(20, 2, 10, 6), width: 26, height: 4), :list)

      expect(target[:rect]).to have_attributes(x: 20, y: 2, width: 6, height: 2)
      expect(target[:inner_rect]).to have_attributes(x: 20, y: 2, width: 6, height: 2)
    end

    it "still skips hidden panes, nil or false" do
      expect(placed(nil, false).mouse_targets).to be_empty
    end

    it "hits the drawn column of a pane that starts left of the screen" do
      controller = placed(nil, rect(-3, 1, 12, 1), width: 26, height: 4)
      expect(screen_text(controller.dispatch(:show), width: 26, height: 4).lines[1]).to start_with("abcdefgh ")

      controller.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 2, y: 1)) # on the drawn "c"
      controller.dispatch_key(key_event("X"))

      expect(controller.component_for(:name).value).to eq("abXcdefgh")
    end

    it "hits the drawn row of a pane that starts above the screen, end to end" do
      app = ControllerHelpersSpec::Offscreen::Application.new
      frames = run_app(app, click(1, 0), release(1, 0), keystroke("enter"), width: 26, height: 4)

      expect(frames.first.lines.first).to start_with("> alpha")
      expect(frames.last.lines.first).to include("picked=alpha")
    end
  end

  describe "an open dropdown over another pane" do
    def names(controller) = controller.mouse_targets.map { |target| target[:name] }

    {"a Select" => ControllerHelpersSpec::Dropdown::HomeController,
     "a Form's open Select" => ControllerHelpersSpec::Dropdown::FormController,
     "a Block's open Select" => ControllerHelpersSpec::Dropdown::BlockController,
     "a Block's open Form" => ControllerHelpersSpec::Dropdown::BlockFormController}.each do |what, controller_class|
      it "puts the target of #{what} after the other panes only while open, and keeps the Tab order" do
        dropdown = build_controller(controller_class, app: ControllerHelpersSpec::Dropdown::Application.new)
        dropdown.dispatch(:show)
        expect([names(dropdown), dropdown.focus.ring]).to eq([%i[color files], %i[color files]])

        dropdown.component_for(:color).handle_key(key_event("enter"))
        dropdown.dispatch(:show)
        expect([names(dropdown), dropdown.focus.ring]).to eq([%i[files color], %i[color files]])
      end
    end

    def opened(controller_class, *names)
      build_controller(controller_class, app: ControllerHelpersSpec::Dropdown::Application.new).tap do |dropdown|
        dropdown.dispatch(:show)
        names.each { |name| dropdown.component_for(name).handle_key(key_event("enter")) }
        dropdown.dispatch(:show)
      end
    end

    it "finds the open dropdown of a pane named by a String" do
      expect(names(opened(ControllerHelpersSpec::Dropdown::StringsController, :color))).to eq(%w[files color])
    end

    it "keeps an open dropdown above the other panes of the open overlay scope it is in" do
      dropdown = opened(ControllerHelpersSpec::Dropdown::HomeController, :color)
      dropdown.focus.push_scope(%i[color files], origin: :modal)
      dropdown.dispatch(:show)

      expect(names(dropdown).last(2)).to eq(%i[files color])
    end

    it "leaves in pane order a component whose open? takes an argument" do
      expect(names(opened(ControllerHelpersSpec::Dropdown::FoldersController))).to eq(%i[color files])
    end

    it "keeps an open overlay scope above an open dropdown" do
      dropdown = opened(ControllerHelpersSpec::Dropdown::ModalController, :color)
      dropdown.focus.push_scope([:confirm], origin: :modal)
      dropdown.dispatch(:show)

      expect(names(dropdown)).to eq(%i[files color confirm])
    end

    it "keeps open dropdowns in pane order among themselves" do
      expect(names(opened(ControllerHelpersSpec::Dropdown::TwoController, :color, :size))).to eq(%i[files color size])
    end

    it "builds no slot to find the open dropdowns" do
      expect(names(opened(ControllerHelpersSpec::Dropdown::UnreadController, :color))).to eq(%i[files color])
    end

    it "leaves a Toast listed last above an open dropdown, end to end" do
      app = ControllerHelpersSpec::DropdownToast::Application.new
      frames = run_app(app, click(2, 1), release(2, 1), click(55, 2), release(55, 2), width: 60, height: 10)

      expect(frames.last.lines.first).to include("dismissed")
      expect(frames.last).not_to include("pick=")
    end

    it "lets a click pick a visible option of a Select open over a List, end to end" do
      app = ControllerHelpersSpec::Dropdown::Application.new
      frames = run_app(app, click(2, 1), release(2, 1), click(2, 4), release(2, 4), keystroke("enter"), width: 60, height: 10)

      expect(frames.last.lines.first).to include("pick=blue").and include("focus=color")
      expect(frames.last).not_to include("opened")
    end

    it "lets a click pick an option of a Select on the last row, open above it over a List, end to end" do
      app = ControllerHelpersSpec::Dropdown::BottomApplication.new
      frames = run_app(app, click(3, 9), release(3, 9), click(4, 7), release(4, 7), width: 60, height: 10)

      open = frames.find { |frame| frame.include?("red ▴") }
      expect(open.lines.map(&:rstrip)[6..9]).to eq(["  > red", "    green", "    blue", "  red ▴"])
      expect(frames.last.lines.first).to include("pick=green").and include("focus=color")
      expect(frames.last).not_to include("opened")
    end

    it "lets a click pick an option of a Form's Select open above it over a List, and the form keeps the value, end to end" do
      app = ControllerHelpersSpec::Dropdown::BottomFormApplication.new
      frames = run_app(app, click(4, 9), release(4, 9), click(4, 7), release(4, 7), keystroke("ctrl+s"), width: 60, height: 10)

      open = frames.find { |frame| frame.include?("red ▴") }
      expect(open.lines.map(&:rstrip)[6..9]).to eq(["    > red", "      green", "      blue", "    red ▴"])
      expect(frames.last.lines.first).to include("saved=green").and include("focus=color")
      expect(frames.last).not_to include("opened")
      expect(frames.last).not_to include("pick=")
    end

    it "lets a click pick an option of a Block's Form open above it over a List, and the form keeps the value, end to end" do
      app = ControllerHelpersSpec::Dropdown::BottomBlockFormApplication.new
      frames = run_app(app, click(4, 7), release(4, 7), click(4, 5), release(4, 5), keystroke("ctrl+s"), width: 60, height: 10)

      open = frames.find { |frame| frame.include?("red ▴") }
      expect(open.lines.map(&:rstrip)[3..9]).to eq([
        "  ╭──────────────────────╮",
        "  │  > red               │",
        "  │    green             │",
        "  │    blue              │",
        "  │  red ▴               │",
        "  │                      │",
        "  ╰──────────────────────╯"
      ])
      expect(frames.last.lines.first).to include("saved=green").and include("focus=color")
      expect(frames.last).not_to include("opened")
      expect(frames.last).not_to include("pick=")
    end

    it "lets a click pick a visible option of a Form's Select open over a Table, end to end" do
      app = ControllerHelpersSpec::FormOverTable::Application.new
      frames = run_app(app, click(3, 2), release(3, 2), click(3, 4), release(3, 4), keystroke("enter"), width: 60, height: 10)

      # The open form takes the clicks on all its pane, so it hides the Table
      # there: no "row 3" on its spacer row, no "> " marker in its indent.
      open = frames.find { |frame| frame.include?("intro ▴") }
      expect(open.lines.map(&:rstrip)[4..6]).to eq(["    docs", "    faq", ""])
      expect(frames.last.lines.first).to include("section=docs").and include("focus=form")
      expect(frames.last).not_to include("opened")
    end
  end

  # Charming asks its Shell::Sidebar about a click before the mouse targets,
  # by the :sidebar target's name: the sidebar gets it only when its target is
  # the last one under the click.
  describe "Charming's Shell::Sidebar under other mouse targets" do
    let(:app) { ControllerHelpersSpec::SidebarDropdown::Application.new }

    def shown(controller_class)
      build_controller(controller_class, app: app, route: app.routes.all.first).tap { |screen| screen.dispatch(:show) }
    end

    {"Charming's sidebar" => ControllerHelpersSpec::SidebarDropdown::Application,
     "Charming's sidebar and its closed palette" => ControllerHelpersSpec::SidebarDropdown::WithPalette::Application}.each do |what, application|
      it "lets a click pick an option of a Select open over the route rows of #{what}, end to end" do
        frames = run_app(application.new, keystroke("enter"), click(7, 3), release(7, 3), width: 60, height: 10)

        expect(frames.last).to include("log: pick=green").and include("root screen")
        expect(frames.last).not_to include("other screen")
      end
    end

    it "gives a click on a route row under an open dialog to the dialog, in screen coordinates" do
      screen = shown(ControllerHelpersSpec::SidebarDropdown::DialogController)
      screen.focus.push_scope([:confirm], origin: :modal)
      screen.dispatch(:show)

      expect(screen.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 1, y: 3))).to be_nil # no navigation
      expect(screen.component_for(:confirm).clicks).to eq([[1, 3]])
    end

    it "lets a click outside every mouse target reach nothing" do
      screen = shown(ControllerHelpersSpec::SidebarDropdown::HomeController)

      expect(screen.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 40, y: 9))).to be_nil
    end

    it "lets a click on a route row navigate while the Select is closed, end to end" do
      frames = run_app(app, click(7, 3), release(7, 3), width: 60, height: 10)

      expect(frames.last).to include("other screen")
    end

    it "lets a click on a route row the open Select leaves uncovered navigate, end to end" do
      frames = run_app(app, keystroke("enter"), click(1, 3), release(1, 3), width: 60, height: 10)

      expect(frames.last).to include("other screen")
    end

    it "leaves the mouse to Charming's own palette while it is open: no pane gets the click" do
      screen = build_controller(ControllerHelpersSpec::CharmingPalette::HomeController, app: ControllerHelpersSpec::Application.new)
      screen.dispatch(:show)
      screen.dispatch(:open_command_palette)

      expect(screen.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 25, y: 1))).to be_nil
      expect(screen.component_for(:notes).clicks).to be_empty
    end
  end

  it "draws lambda bodies too, with no panes" do
    controller.define_singleton_method(:show) do |_ = nil|
      draw(->(frame) { frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "lambda"), frame.area) })
    end

    expect(controller.dispatch(:show)).to render_text("lambda", width: 10, height: 1)
    expect(controller.mouse_targets).to be_empty
  end

  # A String has no panes: the components of the draw before it are not on the
  # screen, and Charming kept their mouse targets and their keys.
  describe "a frame without panes after a draw with some" do
    let(:screen) { build_controller(ControllerHelpersSpec::TextFrame::HomeController, app: ControllerHelpersSpec::TextFrame::Application.new) }

    def frames(*events) = run_app(ControllerHelpersSpec::TextFrame::Application.new, *events, width: 40, height: 8)

    {"f1" => "help text", "f2" => ""}.each do |key, text|
      it "hands neither clicks nor keys to the hidden panes (#{text.inspect})" do
        [[click(2, 1), keystroke("enter")], [keystroke("down"), keystroke("enter")]].each do |events|
          shown = frames(keystroke(key), *events)

          expect(shown.length).to eq(2) # no event reached a component: nothing drew again
          expect(shown.last.strip).to eq(text)
        end
      end
    end

    it "leaves the keys to the bindings, and gives the focus back with the next draw" do
      shown = frames(keystroke("tab"), keystroke("f1"), keystroke("a"), paste("bc"), keystroke("tab"), keystroke("x"), keystroke("d"), keystroke("enter"))

      expect(shown.length).to eq(6)
      expect(shown[3]).to include("log= active=name") # x, a binding, not a letter of the name
      expect(shown.last).to include("log=d active=name")
    end

    it "runs a content binding whatever pane had the focus" do
      halves = Class.new(Ratacharm::View) { def panes(area) = {sidebar: area, content: area} }
      split = Class.new(ControllerHelpersSpec::TextFrame::HomeController) do
        focus_ring :sidebar, :content
        slot(:sidebar) { Ratacharm::Components::List.new(items: %w[a b]) }
        slot(:content) { Ratacharm::Components::TextInput.new }
        define_method(:show) { draw(halves.new) }
      end
      hidden = build_controller(split)
      hidden.dispatch(:show)
      expect(press(hidden, "x")).to be_nil # the sidebar has the focus: no content binding
      press(hidden, "f1")

      expect(press(hidden, "x")&.artifacts&.focus_slots).to eq(%i[sidebar content])
    end

    it "drops the target of a pane that is no Tab stop" do
      trail = Class.new(Ratacharm::View) { def panes(_area) = {crumbs: ControllerHelpersSpec::Rect.new(x: 0, y: 0, width: 20, height: 1)} }
      hidden = build_controller(Class.new(ControllerHelpersSpec::TextFrame::HomeController) do
        slot(:crumbs) { Ratacharm::Components::Breadcrumbs.new(items: %w[Home App]) }
        on_select :crumbs, :log
        define_method(:show) { draw(trail.new) }
      end)
      click = Charming::Events::MouseEvent.new(button: 0, x: 1, y: 0)
      hidden.dispatch(:show)
      expect(hidden.dispatch_mouse(click)).not_to be_nil # the trail takes the click while it shows
      hidden.dispatch(:help)

      expect([hidden.dispatch_mouse(click), hidden.mouse_targets]).to eq([nil, []])
    end

    it "leaves the keys and the paste to an open overlay scope, not the clicks on its hidden panes" do
      screen.dispatch(:show)
      screen.focus.push_scope([:name], origin: :modal)
      screen.dispatch(:show)
      expect(screen.mouse_targets.map { |target| target[:name] }).to include(:name)

      screen.dispatch(:help)
      expect(screen.mouse_targets).to be_empty
      press(screen, "h") # the name takes it, and show draws again
      screen.dispatch(:help)
      screen.dispatch_paste(Charming::Events::PasteEvent.new(text: "ello"))
      expect(screen.component_for(:name).value).to eq("hello")
    end

    it "drops the panes a Charming body registered, too" do
      panes = Class.new(ControllerHelpersSpec::TextFrame::HomeController) do
        define_method(:show) { render(ControllerHelpersSpec::CharmingPalette::Body.new) }
        slot(:notes) { Ratacharm::Components::List.new(items: %w[a b]) }
        on_select :notes, :log
      end
      hidden = build_controller(panes)
      hidden.dispatch(:show)
      expect(press(hidden, "down")).to render_text("notes")
      press(hidden, "f1")

      expect([press(hidden, "enter"), hidden.mouse_targets]).to eq([nil, []])
    end

    it "keeps the keys of a screen that had no panes" do
      text = build_controller(Class.new(ControllerHelpersSpec::TextFrame::HomeController) { define_method(:show) { render("log=#{@log}") } })
      text.dispatch(:show)

      expect(press_sequence(text, %w[down enter])).to render_text("log=green")
    end
  end

  describe "theming" do
    it "leaves views and components unthemed when the app registers no theme" do
      response = controller.dispatch(:show)

      expect(response.body.theme).to be_nil
      expect(controller.send(:component_for, :list).theme).to be_nil
    end

    it "hands the app's active theme to the view and its components, following use_theme" do
      app = ControllerHelpersSpec::ThemedApplication.new
      themed = build_controller(ControllerHelpersSpec::HomeController, app: app)

      expect(themed.dispatch(:show).body.theme).to equal(app.class.themes[:nord])
      expect(themed.send(:component_for, :list).theme).to equal(app.class.themes[:nord])

      app.use_theme(:mocha)
      expect(themed.dispatch(:show).body.theme).to equal(app.class.themes[:mocha])
      expect(themed.send(:component_for, :list).theme).to equal(app.class.themes[:mocha])
    end

    it "follows use_theme on a view drawn more than once" do
      app = ControllerHelpersSpec::ThemedApplication.new
      view = Ratacharm::View.new
      themed = build_controller(ControllerHelpersSpec::HomeController, app: app)
      themed.define_singleton_method(:show) { |_ = nil| draw(view) }
      themed.dispatch(:show)

      app.use_theme(:mocha)
      expect(themed.dispatch(:show).body.theme).to equal(app.class.themes[:mocha])
    end

    it "follows a controller that picks its own theme, as Charming's views do" do
      app = ControllerHelpersSpec::ThemedApplication.new
      own = Class.new(ControllerHelpersSpec::HomeController) { define_method(:theme) { application.class.themes[:mocha] } }

      expect(build_controller(own, app: app).dispatch(:show).body.theme).to equal(app.class.themes[:mocha])
    end

    # Both reads come back through component_for while it asks for the theme.
    it "follows a controller theme that reads a slot or the focus" do
      app = ControllerHelpersSpec::ThemedApplication.new
      picks = [
        proc { list && application.class.themes[:mocha] },
        proc { application.class.themes[focused?(:list) ? :mocha : :nord] }
      ]

      themes = picks.map do |pick|
        own = Class.new(ControllerHelpersSpec::HomeController) { define_method(:theme, &pick) }
        build_controller(own, app: app).dispatch(:show).body.theme
      end

      expect(themes).to all(equal(app.class.themes[:mocha]))
    end

    # The controller outlives an error screen: later reads still get the theme.
    it "hands the theme again after a controller theme raised once" do
      app = ControllerHelpersSpec::ThemedApplication.new
      own = Class.new(ControllerHelpersSpec::HomeController) do
        define_method(:theme) { (@raised ||= false) ? application.class.themes[:mocha] : (@raised = true) && raise("no theme yet") }
      end
      controller = build_controller(own, app: app)

      expect { controller.component_for(:list) }.to raise_error("no theme yet")
      expect(controller.component_for(:list).theme).to equal(app.class.themes[:mocha])
    end

    # Charming's deprecated convention: a private method named after the slot.
    it "themes a slot resolved by its method, read with component_for" do
      app = ControllerHelpersSpec::ThemedApplication.new
      named = Class.new(ControllerHelpersSpec::HomeController) do
        private

        def status = @status ||= Ratacharm::Components::StatusBar.new(left: "x")
      end
      allow(Charming).to receive(:deprecate) # its warning is no part of this example

      expect(build_controller(named, app: app).component_for(:status).theme).to equal(app.class.themes[:nord])
    end

    # The slot's reader hides Charming's Controller#theme.
    it "themes a slot named theme from the application" do
      app = ControllerHelpersSpec::ThemedApplication.new
      named = Class.new(ControllerHelpersSpec::HomeController) { slot(:theme) { SpecSupport::Tag.new(text: "t") } }

      expect(build_controller(named, app: app).component_for(:theme).theme).to equal(app.class.themes[:nord])
    end

    it "keeps a theme the view brings itself" do
      own = Charming::UI::Theme.load_builtin("phosphor")
      view = Ratacharm::View.new(theme: own)
      themed = build_controller(ControllerHelpersSpec::HomeController, app: ControllerHelpersSpec::ThemedApplication.new)
      themed.define_singleton_method(:show) { |_ = nil| draw(view) }

      expect(themed.dispatch(:show).body.theme).to equal(own)
    end
  end

  describe "slots named like the mixins' former helpers" do
    [false, true].each do |shell|
      context(shell ? "with Shell" : "without Shell") do
        it "draws a screen with a slot(:compose)" do
          controller_class = Class.new(ControllerHelpersSpec.base_controller(shell: shell)) do
            slot(:compose) { Ratacharm::Components::TextArea.new(value: "Dear Ann") }

            def show = draw(ControllerHelpersSpec::ComposeView.new(compose: compose))
          end

          expect(build_controller(controller_class).dispatch(:show)).to render_text("Dear Ann", width: 20, height: 3)
        end

        it "draws, clicks and tabs through slots named like every one of them, under a layout" do
          names = ControllerHelpersSpec::OLD_HELPER_NAMES
          controller = build_controller(ControllerHelpersSpec.old_names_controller(shell: shell))

          response = controller.dispatch(:show)
          names.each { |name| expect(response).to render_text(name.to_s, width: 30, height: names.size + 1) }
          expect(controller.mouse_targets.map { |target| target[:name] }).to eq(names)

          controller.dispatch_mouse(Charming::Events::MouseEvent.new(button: 0, x: 2, y: names.size)) # the last row
          expect(controller.send(:component_for, names.last).clicks).to eq([[2, 0]])

          controller.dispatch_key(key_event("tab"))
          expect(controller.focus.current).to eq(names.first)
          controller.dispatch_key(key_event("tab"))
          expect(controller.focus.current).to eq(names[1])
          frame = controller.dispatch(:show)
          expect(frame).to render_text("*#{names[1]}", width: 30, height: names.size + 1)
          expect(frame).not_to render_text("*#{names.first}", width: 30, height: names.size + 1)
        end
      end
    end

    it "opens and closes Shell's palette over slots named like its former helpers" do
      controller = build_controller(ControllerHelpersSpec.old_names_controller(shell: true))

      expect(controller.dispatch(:open_palette)).to render_text("Search commands", width: 40, height: 14)
      expect(controller.palette_open?).to be true
      controller.dispatch(:close_palette)
      expect(controller.palette_open?).to be false
    end
  end
end
