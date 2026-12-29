# frozen_string_literal: true

module Ratacharm
  # Controller mixin: `draw(view)` responds with a Ratacharm view (or any body
  # the Renderer draws, e.g. a lambda taking the frame) as the body.
  # Bypasses Controller#render on purpose — Charming's render_body coerces every
  # body to a String, while the Ratacharm renderer needs the callable view intact.
  #
  # Views that define `panes(area)` (name => Rect, computed with ratatui's pure
  # Layout.split) get their panes registered as Charming render artifacts, so
  # dispatch_mouse hit-tests clicks and routes them to the matching slot's
  # component — same contract as Charming's screen_layout panes.
  module ControllerHelpers
    # Charming's layout assigns next to the view's own: never a slot component.
    LAYOUT_ASSIGNS = %i[content screen controller].freeze
    # The mouse target behind an open dialog whose slots have panes (ratacharm_overlay_slot).
    BACKDROP = :"overlay backdrop"

    def self.included(base) = base.extend(SlotNames)

    def draw(view) = ratacharm_answer(ratacharm_compose(view), "draw(#{view.class})")

    # While a frame without panes hides the ones before it (see
    # commit_render_artifacts), a key runs its binding, whatever its scope (the
    # :sidebar that kept the :content keys off is hidden too), and nothing else:
    # no component, no Tab, no Charming sidebar.
    def dispatch_key(event = nil)
      return super unless ratacharm_panes_hidden?

      with_dispatch_state(event) do
        action = self.class.key_bindings[binding_key_name]
        dispatch(action) if action
      end
    end

    def dispatch_paste(event = nil) = (super unless ratacharm_panes_hidden?)

    # Charming's lookup, handing a Ratacharm component the app theme and its
    # focus flag on every read: a layout reads the slots no assign carries (no
    # pane, a reserved pane name) with controller.component_for while the
    # screen draws, after ratacharm_sync_view, and may build them right then.
    # Charming builds the focus ring through here, so the flag waits for it.
    # A controller's theme may read slots or the focus, which come back here:
    # those inner reads leave the theme alone.
    def component_for(slot)
      component = super
      if component.is_a?(Ratacharm::Component)
        unless @ratacharm_theming
          begin
            @ratacharm_theming = true
            component.app_theme = ratacharm_theme
          ensure
            @ratacharm_theming = false
          end
        end
        if @focus
          # The focused slot read by its name, or its component, under any name,
          # or what it frames (a Block hands its flag to its child). Its component
          # comes from Charming's memo (@slots): building it here would run its
          # factory again while it runs, and a method-resolved slot on every read.
          current = @focus.current&.to_sym
          component.focused = slot.to_sym == current || ratacharm_framed_by?(component, @slots&.[](current))
        end
      end
      component
    end

    private

    # A slot's reader is a private method of the screen's controller, so it
    # hides a mixin method of the same name (slot(:compose) broke every draw):
    # the helpers are named ratacharm_*, and SlotNames refuses those slot names
    # and the ones of the methods below.
    # layout_body, commit_render_artifacts, resolved_focus_ring and
    # mouse_response keep their names: they override Charming's hooks, which
    # Charming calls by name.

    # Responds with a composed body: a view gets its theme, focus and panes.
    def ratacharm_answer(body, attempted)
      ratacharm_sync_view(body)
      ratacharm_register_view_artifacts(body)
      assign_response(Charming::Response.render(body), attempted)
    end

    # A pushed scope keeps the keys: whether the frame shows it (Shell's
    # palette, a dialog in the String) or hides it, the focus cannot tell.
    def ratacharm_panes_hidden? = @ratacharm_panes_hidden && !focus.overlay?

    # The body `draw` responds with: the view inside the controller's `layout`
    # when that is a Ratacharm::Layout, with Charming's layout assigns plus the
    # components of the layout's slot panes. Charming's string layouts wrap
    # `render` only; lambdas draw the whole frame. Shell wraps the result again.
    def ratacharm_compose(view)
      layout = ratacharm_layout
      return view unless layout && view.respond_to?(:assigns)

      ratacharm_sync_view(view) # the content view's own theme
      # A view's own theme stays its own: the layout keeps the app theme, as
      # Charming's layout_assigns end with the controller's theme.
      assigns = {**view.assigns.except(:theme), content: view, screen: screen, controller: self}
      components = ratacharm_layout_slots(layout.new(**assigns)).to_h { |name| [name, component_for(name)] }
      layout.new(**assigns, **components.reject { |name, component| component.nil? && assigns.key?(name) })
    end

    # The panes of *probe* (the layout) named after a slot, and fit for an
    # assign: the slot's component is their assign, over a view assign of the
    # same name too (a component-less focus_ring entry leaves that alone).
    # Panes and content_area may size from slot components, so the probe reads
    # them on demand, over view assigns and over the methods every object has
    # as the layout will (View.reads_over_object?), but not over its own
    # methods nor Charming's layout assigns.
    # They come with the screen's area, as ratacharm_sync_view hands it to the
    # layout's assigns: the probe and the layout compute the same panes (Toast#rect).
    def ratacharm_layout_slots(probe)
      area = ratacharm_screen_area
      self.class.slot_definitions.each_key do |name|
        defined = probe.class.method_defined?(name) || probe.class.private_method_defined?(name)
        next if LAYOUT_ASSIGNS.include?(name) || (defined && !View.reads_over_object?(probe.class, name))

        View.define_reader(probe, name) do
          component = component_for(name)
          next probe.assigns[name] if component.nil? && probe.assigns.key?(name) # as ratacharm_compose keeps it

          component.screen_area = area if component.is_a?(Ratacharm::Component)
          component
        end
      end
      probe.panes(area).keys.select { |name| !LAYOUT_ASSIGNS.include?(name) && !View.reserved?(name) && ratacharm_app_slot?(name) }
    end

    # The controller's `layout` when it is a Ratacharm::Layout.
    def ratacharm_layout
      layout = self.class.layout
      layout if layout.is_a?(Class) && layout < Layout
    end

    # Charming's `render` wraps its String in the controller's layout as a
    # string layout: a Ratacharm::Layout wraps `draw` only, so it is skipped.
    def layout_body(layout, body, rendered)
      ratacharm_layout ? rendered : super
    end

    # Right before drawing: the view gets the app theme (a `theme` assign it
    # brought wins), and every Component assign picks up its `focused`
    # flag plus the app theme, so components show focus and theme colors without
    # per-controller wiring, and the screen's area, for the panes a component
    # computes (Toast#rect). The focused flag goes to the component the focused
    # slot resolves to, under any assign name; a slot without a component
    # matches the assign of the same name. Other bodies (lambdas) pass through.
    def ratacharm_sync_view(view)
      return unless view.respond_to?(:assigns)

      app_theme = ratacharm_theme
      current = focus.current
      target = component_for(current) if current && ratacharm_app_slot?(current)
      view.app_theme = app_theme
      view.assigns.each do |name, value|
        next unless value.is_a?(Ratacharm::Component)

        value.focused = target ? value.equal?(target) : name == current
        value.app_theme = app_theme
        value.screen_area = ratacharm_screen_area
      end
    end

    # Charming defines the layout focus scope when the action returns, which can
    # move the focus (first frame, changed panes): sync again before the paint.
    # The slots built so far (Charming's memo, @slots) are read again first, as a
    # layout may keep a component it read in panes, before the move; the view's
    # assigns follow, so their rules (a component-less slot) have the last word.
    # A response without artifacts (Charming's `render` of a String, its implicit
    # render("") too) covers the panes before it, where Charming keeps their mouse
    # targets and their keys. The layout focus scope stays, for the next draw to
    # find the focus where it was: dispatch_key keeps the keys from it.
    def commit_render_artifacts
      cancelled, @ratacharm_cancelled = @ratacharm_cancelled, nil
      left, dismissed = ratacharm_return_layout_focus(cancelled)
      super
      # The commit moved the focus (back, or Charming's first pane): the pane
      # before it is the one that left, not the one before that. A dismissed one
      # is still on the screen, but no pane to go back to.
      current = ratacharm_layout_scope&.fetch(:current)
      @ratacharm_layout_focus_before = (left unless dismissed) unless current == left
      @ratacharm_layout_focus = current
      return unless response

      @ratacharm_panes_hidden = response.artifacts.nil? && !current.nil?
      register_mouse_targets([]) unless response.artifacts
      @slots&.keys&.each { |name| component_for(name) }
      ratacharm_sync_view(response.body)
    end

    # ComponentDispatch calls it (Patches::CancelledSlot) once the action for a
    # `Result.cancelled` has run; the next commit takes it.
    def ratacharm_note_cancelled(slot)
      @ratacharm_cancelled = slot
    end

    # The focused pane leaves with no new Tab stop in its place (a Toast
    # dismissed, a confirm panel answered), or its component answers cancelled
    # and is still open (a Toast showing the next notice): the layout focus goes
    # back to the pane that had it before, if that pane stayed on the screen,
    # where Charming's define_layout would pick the first pane. A pane that comes
    # back with this draw (a Toast shown again) did not stay. A new Tab stop means the screen changed shape, so Charming's
    # rule holds; the pane of an open component (a Toast) is no such stop,
    # whether a declared slot or a method of the controller resolves it.
    # Every commit, even one without artifacts, records the layout focus as it
    # moved since the last one (a click focuses the Toast it then dismisses).
    # The layout scope is Charming's private state: read with send, a rename
    # fails loudly. Only that scope changes: an open modal keeps the keys.
    # Returns the layout focus it found, before any move, and whether it moved
    # the focus off a component that stays on the screen.
    def ratacharm_return_layout_focus(cancelled)
      scope = ratacharm_layout_scope
      current = scope&.fetch(:current)
      unless current == @ratacharm_layout_focus
        @ratacharm_layout_focus_before = @ratacharm_layout_focus
        @ratacharm_layout_focus = current
      end
      slots = response&.artifacts&.focus_slots
      before = @ratacharm_layout_focus_before
      return current, false unless current && slots

      stayed = slots.include?(current)
      # The slot first: a focus_ring entry without a component has no open? to ask.
      dismissed = stayed && current == cancelled && ratacharm_open?(component_for(current))
      gives_back = !stayed || (dismissed && slots.include?(before) && ratacharm_visible_pane?(before))
      moves = gives_back && scope[:ring].include?(before) &&
        (slots - scope[:ring]).none? { |name| ratacharm_new_tab_stop?(name) }
      # A pane that left too sends define_layout to the first pane, as before.
      scope[:current] = before if moves
      [current, moves && dismissed]
    end

    # A pane of this draw with a cell on the screen.
    def ratacharm_visible_pane?(name)
      response.artifacts.mouse_targets.any? { |target| target[:name] == name && target[:rect].width.positive? && target[:rect].height.positive? }
    end

    # A Tab stop of its own, not an open component's: a component that is not
    # open, or no component.
    def ratacharm_new_tab_stop?(name)
      !(ratacharm_component_slot?(name) && ratacharm_open?(component_for(name)))
    end

    # Charming's layout focus scope; @focus, so no lookup builds the focus ring.
    def ratacharm_layout_scope = @focus&.send(:current_layout_scope)

    # Charming asks its Shell::Sidebar about a click before the mouse targets,
    # by the :sidebar target's name and whatever is drawn over it: a click on
    # an open dropdown over the route rows navigated. The sidebar gets the
    # click only when its target is the last one under it, as Charming's
    # hit-testing picks one (rfind); Charming's own palette, while open, keeps
    # the mouse as in Charming. The target comes from that hit-test, a private
    # method: a copy could drift from it in silence, a rename fails loudly.
    def mouse_response
      return super unless respond_to?(:dispatch_sidebar_mouse, true)
      return super if respond_to?(:command_palette_open?) && command_palette_open?
      return super if component_dispatch.send(:mouse_target_for_event)&.fetch(:name) == :sidebar

      component_dispatch.dispatch_component_mouse
    end

    # The application's active Charming theme once it registers any
    # (`theme :dark, built_in: "tokyonight"` + `use_theme`); nil keeps ratatui's
    # terminal-default look, so apps opt into theming explicitly. A slot(:theme)
    # reader hides Controller#theme and would recurse through component_for:
    # then the application's, as Controller#theme reads it.
    def ratacharm_theme
      return unless application.class.themes.any?

      self.class.slot_definitions.key?(:theme) ? application.theme : theme
    end

    # The frame itself, or a child down its chain of Blocks: Block#focused=
    # hands the flag down. Other components' children are no frame.
    def ratacharm_framed_by?(component, frame)
      return false if frame.nil?
      return true if component.equal?(frame)

      frame.is_a?(Components::Block) && ratacharm_framed_by?(component, frame.child)
    end

    # Charming's implicit ring (no explicit `focus_ring`) keeps only slots holding a
    # Charming::Component; Ratacharm components are Views of their own, so admit
    # them — except those that are no Tab stop (Component#focusable?).
    def resolved_focus_ring
      ring = self.class.focus_ring_slots
      return ring if self.class.explicit_focus_ring?

      ring.select do |name|
        component = component_for(name)
        (component.is_a?(Charming::Component) || component.is_a?(Ratacharm::Component)) && ratacharm_focusable_slot?(name)
      end
    end

    # Every draw registers its panes — even none — so targets of a previous view
    # never outlive it. Layout-only panes (no ratacharm_app_slot?) and hidden ones (a nil
    # or false rect) are skipped: registering them as focus slots raises
    # Charming::UnknownSlot. Panes of non-focusable components still get the
    # mouse, they are just no Tab stop. An open component (an open dropdown, a
    # Toast) paints over the panes around it: its target goes after theirs, in
    # pane order among the open ones, as Charming's hit-testing picks the last
    # target under the click (rfind), while the Tab stops keep the pane order.
    def ratacharm_register_view_artifacts(view)
      panes = view.respond_to?(:panes) ? view.panes(ratacharm_screen_area).select { |name, rect| rect && ratacharm_app_slot?(name) } : {}
      open, closed = panes.partition { |name, _rect| ratacharm_open_slot?(name) }
      targets = (closed + open).map { |name, rect| ratacharm_mouse_target(name, rect) }
      if (overlay = ratacharm_overlay_slot)
        own = targets.select { |target| focus.ring.include?(target[:name]) }
        backdrop = panes.key?(overlay) ? BACKDROP : overlay
        targets += [ratacharm_mouse_target(backdrop, ratacharm_screen_area), *own]
      end

      dispatch_render_artifacts << Charming::RenderArtifacts.new(focus_slots: ratacharm_layout_focus_slots(panes), mouse_targets: targets)
    end

    # Tab stops after the draw: an explicit focus_ring keeps its order and
    # members (those with a pane); otherwise every focusable pane, in pane order.
    # With none but open components' (a Toast comes and goes), the panes that do
    # not decline stay: no stop at all drops the layout scope, and the keys reach
    # Charming's ring, slots without a pane too.
    def ratacharm_layout_focus_slots(panes)
      return self.class.focus_ring_slots.select { |name| panes.key?(name) } if self.class.explicit_focus_ring?

      stops = panes.keys.select { |name| ratacharm_focusable_slot?(name) }
      return stops if stops.any? { |name| ratacharm_new_tab_stop?(name) }

      panes.keys.reject { |name| ratacharm_declines_stop?(name) }
    end

    # focusable? answering false, on the component or on what its Blocks frame. A
    # Block that says no to a child that takes keys declines for itself.
    def ratacharm_declines_stop?(name)
      component = component_for(name)
      component = component.child while component.is_a?(Components::Block) && component.focusable? == Ratacharm::Component.tab_stop?(component.child)
      component.respond_to?(:focusable?) && !component.focusable?
    end

    # A built slot whose component is `open?` (a Select's dropdown, a Form's or
    # a Block's; a Toast). Charming's memo (@slots, Symbol keys, as pane names
    # may be Strings): a slot never built is closed, and the lookup builds nothing.
    # An app's `open?` that needs arguments is no part of the protocol: closed.
    def ratacharm_open_slot?(name) = ratacharm_open?(@slots&.[](name.to_sym))

    def ratacharm_open?(component)
      component.respond_to?(:open?) && [0, -1].include?(component.method(:open?).arity) && component.open?
    end

    # A slot the app declares: `slot`, a focus_ring entry, or a method of its own
    # controller classes. Charming's known_slot? takes any method, Kernel's too:
    # a layout-only pane named :format or :sleep was called as a component.
    def ratacharm_app_slot?(name)
      return true if self.class.slot_definitions.key?(name) || self.class.focus_ring_slots.include?(name)

      ratacharm_controller_method?(name)
    end

    # A slot with a component to resolve: a focus_ring entry with neither
    # (the shell handles it) would resolve to Kernel's method of its name.
    def ratacharm_component_slot?(name)
      self.class.slot_definitions.key?(name.to_sym) || ratacharm_controller_method?(name)
    end

    def ratacharm_controller_method?(name)
      return false unless respond_to?(name, true)

      owner = method(name).owner
      owner.is_a?(Class) && owner < Charming::Controller
    end

    # Component-less slots (an explicit focus_ring entry the shell handles) stay focusable.
    def ratacharm_focusable_slot?(name)
      component = component_for(name)
      component.nil? || Ratacharm::Component.tab_stop?(component)
    end

    # While a pushed focus scope (modal, palette, dropdown) is open the mouse
    # belongs to it, like the keyboard: its current slot gets a full-screen
    # target after the panes, so Charming's hit-testing (rfind) picks it over
    # the panes underneath, and its component receives screen coordinates. The
    # panes of the scope's own slots go on top again: as in Charming, a click
    # there focuses that slot and arrives pane-local. When the current slot has
    # a pane of its own (a dialog of Buttons), the full-screen target is
    # BACKDROP, a name with no component: Charming drops those clicks, so a
    # click beside the buttons presses none and reaches nothing underneath.
    def ratacharm_overlay_slot
      focus.current if focus.overlay?
    end

    def ratacharm_screen_area
      RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: screen.width, height: screen.height)
    end

    # Charming hit-testing wants its own Rect (cover?/inset); pane rects come
    # from ratatui's Layout.split, so convert. The target is the pane's part
    # on the screen, the area its component draws in (Component.visible_area),
    # so pane-local clicks land on the drawn cells. Panes have no
    # border/padding of their own here — inner_rect equals rect.
    def ratacharm_mouse_target(name, rect)
      rect = Ratacharm::Component.visible_area(rect, ratacharm_screen_area)
      charming_rect = Charming::Layout::Rect.new(
        x: rect.x, y: rect.y, width: rect.width, height: rect.height
      )
      {name: name, rect: charming_rect, inner_rect: charming_rect}
    end
  end
end
