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

  it "hands every component (subclasses included) the non-negative part of its area" do
    seen = []
    parent = Class.new(described_class) { define_method(:draw) { |_frame, area| seen << area.to_h.values_at(:x, :y, :width, :height) } }
    child = Class.new(parent) { define_method(:draw) { |frame, area| super(frame, area) } }

    draw_text(width: 4, height: 2) do |frame, _|
      child.new.draw(frame, RatatuiRuby::Layout::Rect.new(x: 2, y: 2, width: -1, height: 3))
      parent.new.draw(frame, RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 4, height: -2))
      parent.new.draw(frame, RatatuiRuby::Layout::Rect.new(x: -2, y: -1, width: 3, height: 2))
      parent.new.draw(frame, RatatuiRuby::Layout::Rect.new(x: 1, y: 1, width: 2, height: 1))
    end

    expect(seen).to eq([[2, 2, 0, 3], [0, 0, 4, 0], [0, 0, 1, 1], [1, 1, 2, 1]])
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
