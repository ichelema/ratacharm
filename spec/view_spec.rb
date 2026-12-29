# frozen_string_literal: true

require "spec_helper"

RSpec.describe Ratacharm::View do
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }

  it "exposes assigns as reader methods" do
    view = described_class.new(title: "hello", count: 2)

    expect([view.title, view.count]).to eq(["hello", 2])
    expect(view).to respond_to(:title)
    expect { view.missing }.to raise_error(NoMethodError)
  end

  it "reads assigns named like Kernel's private methods, keeping Kernel's with arguments" do
    view = Class.new(described_class) do
      def draw(frame, area) = frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "#{select} #{test} #{format} #{format("%02d", test.size)}"), area)
    end.new(select: "picked", test: "unit", format: "iso")

    expect(screen_text(view, width: 20, height: 1)).to eq("picked unit iso 04  \n")
  end

  # A library can add public methods to every object at runtime (ActiveSupport's
  # presence, once an app loads ActiveRecord): View.new refused such assigns.
  it "reads assigns named like methods a library adds to every object, keeping the method with arguments" do
    Object.define_method(:presence) { |fallback = nil| fallback || :library } # what ActiveSupport adds
    view = Class.new(described_class) do
      def draw(frame, area) = frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "#{presence} #{presence(:kept)}"), area)
    end.new(presence: "online")

    expect(screen_text(view, width: 12, height: 1)).to eq("online kept \n")
  ensure
    Object.remove_method(:presence)
  end

  # ActiveSupport adds try with a module included in Object (Tryable), so the
  # method's owner is the module. A C extension can mix in a method written in
  # C, with no source file like Ruby's own (public_call): the view reads over both.
  it "reads assigns named like methods a module mixes into every object" do
    library = Module.new do
      def try(*) = :lib
      define_method(:public_call, Kernel.instance_method(:public_send))
    end
    Object.include(library)
    view = Class.new(described_class) do
      def draw(frame, area) = frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "#{try} #{try(:x)} #{public_call} #{public_call(:frozen?)}"), area)
    end.new(try: "t", public_call: "c")

    expect(screen_text(view, width: 16, height: 1)).to eq("t lib c false   \n")
  ensure
    # A module stays among Object's ancestors: empty it instead.
    %i[try public_call].each { |name| library.remove_method(name) }
  end

  # Ruby makes a top-level def a private method of Object: a helper in another
  # spec file, or in a one-file app, hid the assign.
  it "reads assigns named like private methods of Object, as a top-level def is" do
    Object.class_eval do
      private def title(suffix = nil) = suffix ? "helper #{suffix}" : "helper"
      private def età = :helper # simple identifiers too, though not ASCII,
      private def 名前 = :helper # in a script without letter case as well
    end
    view = Class.new(described_class) do
      def draw(frame, area) = frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "#{title} #{title(:x)}"), area)
    end.new(title: "Inbox")
    accented = Class.new(described_class) do
      def draw(frame, area) = frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "#{età} #{名前}"), area)
    end.new(:età => 42, :名前 => 7) # standardrb wants rockets for non-ASCII keys

    expect(screen_text(view, width: 16, height: 1)).to eq("Inbox helper x  \n")
    expect(screen_text(accented, width: 4, height: 1)).to eq("42 7\n")
  ensure
    Object.remove_method(:title)
    Object.remove_method(:età)
    Object.remove_method(:名前)
  end

  # A top-level `include FileUtils` (or Rake::DSL) makes a module's private
  # methods private methods of every object: their owner is the module.
  it "reads assigns named like private methods a module mixes into every object" do
    library = Module.new do
      private

      def touch(*) = :lib
    end
    Object.include(library)
    view = Class.new(described_class) do
      def draw(frame, area) = frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "#{touch} #{touch(:x)}"), area)
    end.new(touch: "assign")

    expect(screen_text(view, width: 12, height: 1)).to eq("assign lib  \n")
  ensure
    library.send(:remove_method, :touch)
  end

  # undef_method in the view's class removes the method every object has:
  # the assign reads through method_missing, as for any other name.
  it "reads an assign named like a method the view's class undefines" do
    view = Class.new(described_class) { undef_method :select }.new(select: "picked")

    expect(view.select).to eq("picked")
  end

  it "does not read over the private methods Ruby calls on its own" do
    expect(%i[select test no_method_of_any_object].map { |name| described_class.object_private?(name) }).to eq([true, true, false])
    # Integer and Array are Kernel's privates too, but a capitalized name reads as a constant.
    expect(%i[initialize initialize_copy initialize_dup method_missing singleton_method_added respond_to_missing? Integer Array]
      .map { |name| described_class.object_private?(name) }).to all(be(false))
  end

  # The reader forwarded keywords as a positional Hash: warn printed them, and a
  # method taking keywords only (ActiveSupport 7.1's Object#with) raised.
  it "passes keywords on to the method an assign reads over" do
    verbose, $VERBOSE = $VERBOSE, false # nil under -W0: warn prints nothing
    deprecated = Warning[:deprecated]
    Warning[:deprecated] = true
    Object.define_method(:with) { |**options, &block| block ? :block : options }
    view = described_class.new(with: "assign", warn: "careful")

    expect([view.with, view.with(name: "x"), view.with {}]).to eq(["assign", {name: "x"}, :block])
    expect { view.warn("low disk", category: :deprecated) }.to output("low disk\n").to_stderr
  ensure
    $VERBOSE = verbose
    Warning[:deprecated] = deprecated
    Object.remove_method(:with)
  end

  # warn counts uplevel: from its caller: the reader's own frame came first, and
  # the warning named view.rb.
  it "names the caller's line in a warning over an assign named warn, as Kernel#warn does" do
    verbose, $VERBOSE = $VERBOSE, false # nil under -W0: warn prints nothing
    view = Class.new(described_class) do
      def low_disk(level) = warn("low disk", uplevel: level)
    end.new(warn: "assign")
    own_line = view.method(:low_disk).source_location.last

    expect { view.warn("low disk", uplevel: 0) }.to output("#{__FILE__}:#{__LINE__}: warning: low disk\n").to_stderr
    expect { view.low_disk(0) }.to output("#{__FILE__}:#{own_line}: warning: low disk\n").to_stderr
    expect { view.low_disk(1) }.to output("#{__FILE__}:#{__LINE__}: warning: low disk\n").to_stderr
    expect { view.warn("low disk", uplevel: nil) }.to output("low disk\n").to_stderr
    expect { view.warn("low disk", uplevel: -1) }.to raise_error(ArgumentError, /negative level \(-1\)/)
  ensure
    $VERBOSE = verbose
  end

  it "passes an uplevel: on as it is to a method that is not warn" do
    Object.define_method(:with) { |**options| options }

    expect(described_class.new(with: "assign").with(uplevel: 1)).to eq({uplevel: 1})
  ensure
    Object.remove_method(:with)
  end

  # A method of the view's class, or of a module it includes, is the view's
  # own: an assign of the same name does not replace it, as for any other name.
  it "keeps the view's own methods over assigns named like methods of every object" do
    Object.define_method(:presence) { :library }
    helpers = Module.new { def format(*) = "own format" }
    view = Class.new(described_class) do
      include helpers

      def presence = "own presence"
    end.new(presence: "assign", format: "assign")

    expect([view.presence, view.format]).to eq(["own presence", "own format"])
  ensure
    Object.remove_method(:presence)
  end

  # `private :presence` in a class or a module makes it the method's owner,
  # with the same method behind it: the assign was lost, or its read raised.
  it "reads an assign over a method of every object whose visibility alone the view changes" do
    Object.define_method(:presence) { :library }
    opened = Module.new { public :select }
    hidden = Class.new(described_class) { private :presence }

    expect(hidden.new(presence: "online").presence).to eq("online")
    expect(Class.new(described_class) { public :select }.new(select: "picked").select).to eq("picked")
    expect(Class.new(described_class) { include opened }.new(select: "picked").select).to eq("picked")
    expect(Class.new(hidden) { public :presence }.new(presence: "online").presence).to eq("online")
  ensure
    Object.remove_method(:presence)
  end

  it "keeps a method the view defines when a subclass changes its visibility" do
    parent = Class.new(described_class) { def select = "own select" }
    opened = Module.new { public :select }

    expect(Class.new(parent) { private :select }.new(select: "assign").send(:select)).to eq("own select")
    expect(Class.new(parent) { include opened }.new(select: "assign").select).to eq("own select")
  end

  # method: cannot be an assign, so a view of HTTP requests has its own.
  it "reads assigns in a view with a method named method" do
    view = Class.new(described_class) { def method = "GET" }.new(select: "picked")

    expect([view.select, view.method]).to eq(%w[picked GET])
  end

  # A gem can add them to Kernel too (module Kernel; def helper): only the
  # methods Ruby itself defines, in C (display) or <internal:kernel> (tap), stay reserved.
  it "reads assigns named like public methods a gem adds to Kernel" do
    Kernel.define_method(:gem_helper) { |fallback = nil| fallback || :library }
    view = Class.new(described_class) do
      def draw(frame, area) = frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "#{gem_helper} #{gem_helper(:kept)}"), area)
    end.new(gem_helper: "online")

    expect(screen_text(view, width: 12, height: 1)).to eq("online kept \n")
    expect { described_class.new(tap: "x", display: "y") }.to raise_error(ArgumentError, /\(tap, display\)/)
  ensure
    Kernel.remove_method(:gem_helper)
  end

  it "refuses View method names and the methods every object has as assigns" do
    expect { described_class.new(panes: {}, title: "x") }.to raise_error(ArgumentError, /panes/)
    expect { described_class.new(hash: "a1b2c3d", method: "GET", display: "compact", title: "x") }
      .to raise_error(ArgumentError, /\(hash, method, display\)/)
    # The layout's probe asks the same rule for a slot: Ruby's own stay Ruby's.
    expect(%i[hash display tap].map { |name| described_class.reads_over_object?(described_class, name) }).to all(be(false))
  end

  it "requires subclasses to implement draw" do
    expect { screen_text(described_class.new) }.to raise_error(NotImplementedError, /draw\(frame, area\)/)
  end

  it "is callable with a frame, drawing on the full area" do
    view = Class.new(described_class) do
      def draw(frame, area) = frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "#{area.width}x#{area.height}"), area)
    end.new

    expect(screen_text(view, width: 12, height: 3)).to start_with("12x3")
  end

  it "paints the theme background under the whole frame when themed" do
    view = Class.new(described_class) { def draw(_frame, _area) = nil }.new(theme: nord)
    expected_bg = Ratacharm::Theme.style(nord, :text).bg

    headless(10, 2) do
      Ratacharm::Renderer.new.render(view)
      expect(RatatuiRuby.get_cell_at(9, 1).bg).to eq(expected_bg)
    end
  end

  it "paints the background without a frame around the screen" do
    view = Class.new(described_class) do
      def draw(frame, area) = frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "hi"), area)
    end.new(theme: nord)

    expect(screen_text(view, width: 6, height: 3)).to eq("hi    \n      \n      \n")
  end

  it "resolves theme_style with a fallback when unthemed or the token is missing" do
    view = described_class.new
    expect(view.send(:theme_style, :muted, :fallback)).to eq(:fallback)

    themed = described_class.new(theme: nord)
    expect(themed.send(:theme_style, :muted)).to eq(Ratacharm::Theme.style(nord, :muted))
    expect(themed.send(:theme_style, :no_such_token, :fallback)).to eq(:fallback)
  end
end

RSpec.describe Ratacharm::Component do
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }
  let(:mocha) { Charming::UI::Theme.load_builtin("catppuccin-mocha") }

  it "answers the dispatch protocol with nil by default" do
    component = described_class.new

    expect(component.handle_key(key_event("x"))).to be_nil
    expect(component.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0))).to be_nil
  end

  it "hands every component (subclasses included) the part of its area on the screen" do
    seen = []
    parent = Class.new(described_class) { define_method(:draw) { |_frame, area| seen << area.to_h.values_at(:x, :y, :width, :height) } }
    child = Class.new(parent) { define_method(:draw) { |frame, area| super(frame, area) } }

    draw_text(width: 16, height: 6) do |frame, _|
      child.new.draw(frame, RatatuiRuby::Layout::Rect.new(x: 10, y: 2, width: 10, height: 10))
      parent.new.draw(frame, RatatuiRuby::Layout::Rect.new(x: 2, y: 2, width: -1, height: 3))
      parent.new.draw(frame, RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 4, height: -2))
      parent.new.draw(frame, RatatuiRuby::Layout::Rect.new(x: -2, y: -1, width: 3, height: 2))
      parent.new.draw(frame, RatatuiRuby::Layout::Rect.new(x: 1, y: 1, width: 2, height: 1))
      parent.new.draw(frame, RatatuiRuby::Layout::Rect.new(x: 20, y: 8, width: 3, height: 3))
    end

    expect(seen).to eq([[10, 2, 6, 4], [2, 2, 0, 3], [0, 0, 4, 0], [0, 0, 1, 1], [1, 1, 2, 1], [16, 6, 0, 0]])
  end

  describe ".visible_area" do
    def rect(x, y, width, height) = RatatuiRuby::Layout::Rect.new(x: x, y: y, width: width, height: height)

    def visible(area, screen = nil) = described_class.visible_area(rect(*area), screen && rect(0, 0, *screen)).to_h.values_at(:x, :y, :width, :height)

    it "moves a negative origin to 0, keeping the right and bottom edges, and turns negative sizes into 0" do
      expect(visible([-3, -2, 10, 6])).to eq([0, 0, 7, 4])
      expect(visible([-1, 0, 5, 3])).to eq([0, 0, 4, 3])
      expect(visible([0, -1, 5, 3])).to eq([0, 0, 5, 2])
      expect(visible([2, 2, -1, 3])).to eq([2, 2, 0, 3])
      expect(visible([0, 0, 4, -2])).to eq([0, 0, 4, 0])
      expect(visible([-5, -5, 3, 2])).to eq([0, 0, 0, 0])
    end

    it "keeps a valid area as it is without a screen, however far it reaches" do
      expect(visible([0, 0, 5, 3])).to eq([0, 0, 5, 3])
      expect(visible([30, 40, 5, 3])).to eq([30, 40, 5, 3])
    end

    it "cuts the area at the screen's right and bottom edges, each axis on its own" do
      screen = [6, 4]
      expect(visible([2, 1, 4, 3], screen)).to eq([2, 1, 4, 3]) # exactly to both edges
      expect(visible([2, 1, 5, 3], screen)).to eq([2, 1, 4, 3]) # one column past
      expect(visible([2, 1, 4, 4], screen)).to eq([2, 1, 4, 3]) # one row past
      expect(visible([5, 3, 3, 3], screen)).to eq([5, 3, 1, 1]) # the last cell
      expect(visible([-2, 1, 20, 2], screen)).to eq([0, 1, 6, 2])
      expect(visible([1, -2, 2, 20], screen)).to eq([1, 0, 2, 4])
      expect(visible([-2, -1, 20, 20], screen)).to eq([0, 0, 6, 4])
    end

    it "leaves an empty Rect, never nil, on the edge an area off the screen starts from" do
      screen = [6, 4]
      expect(visible([6, 0, 3, 2], screen)).to eq([6, 0, 0, 2]) # starts on the right edge
      expect(visible([0, 4, 3, 2], screen)).to eq([0, 4, 3, 0]) # starts on the bottom edge
      expect(visible([9, 7, 3, 2], screen)).to eq([6, 4, 0, 0]) # all off screen
    end
  end

  it "starts unfocused and focusable" do
    component = described_class.new

    expect(component.focused).to be_falsy
    expect(component).to be_focusable
  end

  it "prefers a pinned theme over the app theme" do
    component = described_class.new
    component.app_theme = nord
    expect(component.theme).to equal(nord)

    pinned = described_class.new(theme: mocha)
    pinned.app_theme = nord
    expect(pinned.theme).to equal(mocha)
  end

  it "uses FOCUS_STYLE without a theme and the theme's :title token with one" do
    component = described_class.new
    component.focused = true
    expect(component.send(:focus_kwargs, :highlight_style)).to eq(highlight_style: described_class::FOCUS_STYLE)

    component.app_theme = nord
    expect(component.send(:focus_kwargs)).to eq(style: Ratacharm::Theme.style(nord, :title))

    component.focused = false
    expect(component.send(:focus_kwargs)).to eq({})
  end

  it "treats only plain printable characters as typed text" do
    component = described_class.new
    typed = ->(event) { component.send(:character_event?, event) }

    expect(typed.call(key_event("a"))).to be true
    expect(typed.call(Charming::Events::KeyEvent.new(key: :é, char: "é"))).to be true
    expect(typed.call(key_event("ctrl+a"))).to be false # Charming's key_event keeps the char on chords
    expect(typed.call(key_event("alt+x"))).to be false
    expect(typed.call(Charming::Events::KeyEvent.new(key: :enter, char: "\n"))).to be false
    expect(typed.call(key_event("enter"))).to be false
  end
end
