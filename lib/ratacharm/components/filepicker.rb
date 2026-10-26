# frozen_string_literal: true

require_relative "list"

module Ratacharm
  module Components
    # Directory browser on a List, mirroring Charming's Filepicker. Entries:
    # "../" below the root, then directories ("name/") before files, each
    # group sorted; dotfiles stay hidden until toggle_hidden. It never climbs
    # above `root:`.
    #
    # Keys: List's navigation (up/k, down/j, page up/down, home/end); enter on a file →
    # Result.selected(its absolute path); enter, right or l on a directory
    # enters it ("../" goes up); left, h or backspace go up (nil at the root);
    # "." shows or hides dotfiles. Moves return Result.handled. `keymap: nil`
    # turns the h/j/k/l letters off, like Charming's keymap: option (custom
    # keymap hashes are not supported).
    # Mouse: a click on an entry activates it like enter; the wheel moves.
    #
    # A directory is read when entered (or on toggle_hidden): one that cannot
    # be read or has vanished lists no entries, just "../" below the root.
    # A name that is not valid UTF-8 draws with U+FFFD; entries and selected
    # paths keep its bytes. current_dir is the directory shown; the pane gives
    # the height.
    #
    #   slot(:picker) { Ratacharm::Components::Filepicker.new(root: "~/notes") }
    #   on_select :picker, :open_note # open_note(path)
    class Filepicker < Component
      PARENT_ENTRY = Charming::Components::Filepicker::PARENT_ENTRY
      VIM_KEYS = {h: :left, j: :down, k: :up, l: :right}.freeze

      attr_reader :current_dir

      def initialize(root: Dir.pwd, show_hidden: false, keymap: :vim, **assigns)
        super(**assigns)
        @root = File.expand_path(root)
        @current_dir = @root
        @show_hidden = show_hidden
        @keymap = keymap
        rebuild_list
      end

      def entries
        @list.items
      end

      # Shows or hides dotfiles, rereading the directory. Returns self.
      def toggle_hidden
        @show_hidden = !@show_hidden
        rebuild_list
        self
      end

      def handle_key(event)
        key = Charming.key_of(event)
        return nil if VIM_KEYS.key?(key) && @keymap != :vim

        case VIM_KEYS.fetch(key, key)
        when :enter then activate(@list.selected_item)
        when :right then activate(@list.selected_item) if @list.selected_item&.end_with?("/")
        when :left, :backspace then ascend
        when :"."
          toggle_hidden
          Result.handled
        else @list.handle_key(event) # j/k are List's own keys
        end
      end

      def handle_mouse(event)
        result = @list.handle_mouse(event)
        result&.selected? ? activate(result.value) : result
      end

      def draw(frame, area)
        @list.focused = focused
        @list.app_theme = theme
        @list.draw(frame, area)
      end

      private

      def activate(entry)
        return nil unless entry
        return ascend if entry == PARENT_ENTRY
        return descend(entry.delete_suffix("/")) if entry.end_with?("/")

        Result.selected(File.join(current_dir, entry))
      end

      def descend(name)
        @current_dir = File.join(current_dir, name)
        rebuild_list
        Result.handled
      end

      def ascend
        return nil if current_dir == @root

        @current_dir = File.dirname(current_dir)
        rebuild_list
        Result.handled
      end

      # A fresh List per directory: the highlight starts on the first entry.
      # Names are bytes: drawn as UTF-8, since ratatui rejects anything else.
      def rebuild_list
        label = ->(entry) { String.new(entry, encoding: Encoding::UTF_8).scrub }
        @list = List.new(items: directory_entries, label: label, activate_on_click: true)
      end

      def directory_entries
        names = @show_hidden ? children : children.reject { |name| name.start_with?(".") }
        directories, files = names.partition { |name| File.directory?(File.join(current_dir, name)) }
        parent = (current_dir == @root) ? [] : [PARENT_ENTRY]
        parent + directories.map { |name| "#{name}/" } + files
      end

      # Tagged like the path, bytes kept: File.join refuses to mix BINARY names
      # (a C locale, or Dir.children under a US-ASCII path) with a non-ASCII root.
      def children
        Dir.children(current_dir).map { |name| String.new(name, encoding: current_dir.encoding) }.sort
      rescue SystemCallError # unreadable, vanished, or not a directory
        []
      end
    end
  end
end
