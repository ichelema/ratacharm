# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/embed"

module EmbedSpec
  Rect = RatatuiRuby::Layout::Rect

  # Charming's own TextInput embedded under a log line. "q" is a bound key:
  # typing it proves captures_text? reaches through the Embed.
  module Input
    class ShowView < Ratacharm::View
      def panes(area) = {name: Rect.new(x: 0, y: 1, width: area.width, height: 1)}

      def draw(frame, area)
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
        name.draw(frame, panes(area)[:name])
      end
    end

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      key "q", :mark_q
      on_submit :name, :submitted
      slot(:name) { Ratacharm::Components::Embed.new(Charming::Components::TextInput.new) }

      def show = draw(ShowView.new(name: name, log: @log))

      def mark_q = (@log = "q bound") && show

      def submitted(value) = (@log = "submit=#{value}") && show
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end

  # Charming's Spinner driven by a controller timer, the documented wiring.
  module Spin
    class ShowView < Ratacharm::View
      def draw(frame, area) = spinner.draw(frame, area)
    end

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      timer :spin, every: 0.01, action: :spin
      slot(:spinner) { Ratacharm::Components::Embed.new(Charming::Components::Spinner.new(label: "load")) }

      def show = draw(ShowView.new(spinner: spinner))

      def spin
        @ticks = (@ticks || 0) + 1
        (@ticks > 3) ? quit : spinner.tick && show
      end
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end

  # Charming's Image embedded in a Ratacharm view: its transmit is registered
  # while the Embed draws, not during the dispatch.
  module Image
    # A Charming view around the Image, as an app ported from Charming has.
    class PhotoView < Charming::View
      def render = "photo:\n#{render_component(image)}"
    end

    class ShowView < Ratacharm::View
      def draw(frame, area) = image.draw(frame, area)
    end

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      key "r", :reload

      slot(:image) do
        source = Charming::Image::Source.new(data: "fake-png-bytes", terminal: Charming::Image::Terminal.new(env: {"TERM" => "xterm-kitty"}))
        Ratacharm::Components::Embed.new(Charming::Components::Image.new(source: source, rows: 2, cols: 2, fallback: "a cat"))
      end

      def show = draw(ShowView.new(image: image))

      def reload = show
    end

    class Application < Charming::Application
      routes { root "home#show" }
    end
  end
end

RSpec.describe Ratacharm::Components::Embed do
  let(:result) { Charming::Components::Result }
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }
  let(:mocha) { Charming::UI::Theme.load_builtin("catppuccin-mocha") }

  def rows(text) = text.lines.map(&:chomp)

  def key(name) = Charming::Events::KeyEvent.new(key: name)

  def pane_click(x, y) = Charming::Events::MouseEvent.new(button: 0, x: x, y: y)

  def paste_event(text) = Charming::Events::PasteEvent.new(text: text)

  def cell(component, x, y)
    headless(6, 1) do
      Ratacharm::Renderer.new.render(component)
      RatatuiRuby.get_cell_at(x, y)
    end
  end

  def selected_bg(theme) = Ratacharm::Theme.style(theme, :selected).bg

  it "draws the component's render and redraws after a delegated tick" do
    spinner = Charming::Components::Spinner.new(label: "load")
    embed = described_class.new(spinner)
    expect(screen_text(embed, width: 8, height: 1)).to start_with("- load")

    expect(embed.tick).to equal(spinner)
    expect(embed.index).to eq(1)
    expect(screen_text(embed, width: 8, height: 1)).to start_with("\\ load")
    expect(embed.component).to equal(spinner)
  end

  it "draws a plain Charming view as well" do
    view = Class.new(Charming::View) { def render = "hello" }.new

    expect(screen_text(described_class.new(view), width: 6, height: 1)).to start_with("hello")
  end

  it "keeps the component's ANSI colors as cell styles" do
    embed = described_class.new(Charming::Components::Badge.new("v1", theme: nord))
    selected = Ratacharm::Theme.style(nord, :selected)
    badge = cell(embed, 1, 0)

    expect(screen_text(embed, width: 6, height: 1)).to start_with(" v1 ")
    expect([badge.fg, badge.bg, badge.modifiers]).to eq([selected.fg, selected.bg, selected.modifiers])
  end

  it "hands its theme to components that bring none, Charming's default without one" do
    embed = described_class.new(Charming::Components::Badge.new("v1"))
    expect(cell(embed, 1, 0).bg).to eq(selected_bg(Charming::UI::Theme.default))

    embed.app_theme = mocha
    expect(cell(embed, 1, 0).bg).to eq(selected_bg(mocha))

    embed.app_theme = nord # follows the app's use_theme switches
    expect(cell(embed, 1, 0).bg).to eq(selected_bg(nord))

    pinned = described_class.new(Charming::Components::Badge.new("v1", theme: nord))
    pinned.app_theme = mocha
    expect(cell(pinned, 1, 0).bg).to eq(selected_bg(nord))

    expect(cell(described_class.new(Charming::Components::Badge.new("v1"), theme: mocha), 1, 0).bg).to eq(selected_bg(mocha))
  end

  it "lends the theme for one render, so a new Embed around the same component follows a theme switch" do
    badge = Charming::Components::Badge.new("v1")
    first = described_class.new(badge)
    first.app_theme = mocha
    expect(cell(first, 1, 0).bg).to eq(selected_bg(mocha))

    again = described_class.new(badge) # a view wrapping the component on every draw, after use_theme
    again.app_theme = nord
    expect(cell(again, 1, 0).bg).to eq(selected_bg(nord))
  end

  it "clips the render to the area instead of wrapping it" do
    list = Charming::Components::List.new(items: %w[alpha beta gamma], theme: nord)

    expect(rows(screen_text(described_class.new(list), width: 4, height: 2))).to eq(["> al", "  be"])
  end

  it "forwards keys, pane-local mouse and pastes, letting Results bubble unchanged" do
    list = Charming::Components::List.new(items: %w[alpha beta gamma], height: 3)
    embed = described_class.new(list)

    expect(embed.handle_key(key(:down))).to eq(result.handled)
    expect(embed.handle_key(key(:enter))).to eq(result.selected("beta"))
    expect(embed.handle_mouse(pane_click(0, 2))).to eq(result.handled)
    expect(embed.selected_item).to eq("gamma")

    input = described_class.new(Charming::Components::TextInput.new)
    expect(input.captures_text?).to be true
    expect(input.handle_paste(paste_event("hi"))).to eq(result.handled)
    expect(input.value).to eq("hi")
  end

  it "answers nil for what the component does not handle" do
    spinner = described_class.new(Charming::Components::Spinner.new)

    expect(spinner.handle_key(key(:enter))).to be_nil
    expect(spinner.handle_mouse(pane_click(0, 0))).to be_nil
    expect(spinner.handle_paste(paste_event("x"))).to be_nil
    expect(spinner.captures_text?).to be false
    expect(described_class.new(Charming::View.new).captures_text?).to be false
  end

  it "delegates the component's public methods, reading its own assigns first" do
    list = Charming::Components::List.new(items: %w[a b])
    embed = described_class.new(list)

    embed.items = %w[solo]
    expect(list.items).to eq(%w[solo])
    expect(embed).to respond_to(:selected_index)
    expect(described_class.new(Charming::Components::Spinner.new(label: "theirs"), label: "mine").label).to eq("mine")
    expect(embed).not_to respond_to(:move_down) # private on the List
    expect { embed.move_down }.to raise_error(NoMethodError)
    expect { embed.nope }.to raise_error(NoMethodError)
  end

  # Charming's Select raised ArgumentError (invalid byte sequence in US-ASCII) measuring the field's row.
  it "draws a Form::Select option read in a C locale or as bytes as UTF-8, the option staying the value" do
    theme = Charming::UI::Theme.default
    read = String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII) # File.read in a C locale
    bytes = "\xC3\xA9t\xC3\xA9".b # ENV, File.binread

    [[read, "> Plan: café  "], [bytes, "> Plan: été   "]].each do |option, shown|
      select = Charming::Components::Form::Select.new(:plan, options: [option, "Pro"], theme: theme)
      form = Charming::Components::Form.new(fields: [select], state: {}, theme: theme)

      expect(screen_text(described_class.new(form), width: 14, height: 1)).to eq("#{shown}\n")
      expect(form.values[:plan]).to be(option)
    end
  end

  # Charming's Multiselect raised ArgumentError measuring the field's row, and Encoding::CompatibilityError joining checked options of different encodings.
  it "draws checked Form::Multiselect options read in a C locale or as bytes as UTF-8, the options staying the value" do
    theme = Charming::UI::Theme.default
    read = String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII) # File.read in a C locale
    bytes = "\xC3\xA9t\xC3\xA9".b # ENV, File.binread

    [[[read], "café"], [[bytes], "été"], [[read, bytes, "été"], "café, été, été"]].each do |options, shown|
      multiselect = Charming::Components::Form::Multiselect.new(:tags, options: options, selected_indices: options.each_index.to_a, theme: theme)
      form = Charming::Components::Form.new(fields: [multiselect], state: {}, theme: theme)

      expect(screen_text(described_class.new(form), width: 30, height: 1)).to eq("> Tags: #{shown}".ljust(30) + "\n")
      expect(form.values[:tags].zip(options)).to all(satisfy { |value, option| value.equal?(option) })
    end
  end

  it "never raises on tiny areas" do
    embed = described_class.new(Charming::Components::Badge.new("v1"))

    [[0, 0], [1, 1]].each do |width, height|
      expect {
        draw_text(width: 2, height: 2) { |frame, _| embed.draw(frame, EmbedSpec::Rect.new(width: width, height: height)) }
      }.not_to raise_error
    end
  end

  describe "end to end" do
    it "types into an embedded Charming TextInput ahead of key bindings and submits" do
      frames = run_app(EmbedSpec::Input::Application.new, *type("qhi"), keystroke("enter"), width: 30, height: 2)

      expect(rows(frames[-2])[1]).to start_with("qhi|")
      expect(frames.last).to include("log: submit=qhi")
    end

    it "animates an embedded Spinner from a controller timer" do
      frames = run_app(EmbedSpec::Spin::Application.new, quit: false, width: 10, height: 1)

      expect(frames.map(&:strip)).to eq(["- load", "\\ load", "| load", "/ load"])
    end

    # crossterm writes no color with NO_COLOR, and the placeholders' color
    # carries the image id: Kitty showed empty cells.
    context "with a Charming Image on a terminal with graphics" do
      let(:placeholder) { Charming::Image::Protocol::Kitty::PLACEHOLDER }

      around do |example|
        previous = ENV.delete("NO_COLOR")
        example.run
      ensure
        ENV["NO_COLOR"] = previous
      end

      it "sends the image's transmit once, when the Embed draws it, without NO_COLOR or with an empty one" do
        [nil, ""].each do |value|
          ENV["NO_COLOR"] = value
          frames = run_app(EmbedSpec::Image::Application.new, keystroke("r"), keystroke("r"), width: 10, height: 3)

          transmits = frames.escapes.map(&:payload)
          expect(transmits.length).to eq(1)
          expect(transmits.first).to start_with("\e_Ga=t").and include("a=p,U=1")
          expect(frames.last.count(placeholder)).to eq(4)
          expect(frames.last).not_to include("a cat")
        end
      end

      it "shows the image's fallback and sends nothing with NO_COLOR set" do
        ENV["NO_COLOR"] = "1"
        frames = run_app(EmbedSpec::Image::Application.new, keystroke("r"), width: 10, height: 3)

        expect(rows(frames.last)).to eq(["a cat     ", " " * 10, " " * 10])
        expect(frames.escapes).to be_empty
      end

      it "shows the fallback of an image inside another Charming view with NO_COLOR set" do
        source = Charming::Image::Source.new(data: "fake-png-bytes", terminal: Charming::Image::Terminal.new(env: {"TERM" => "xterm-kitty"}))
        image = Charming::Components::Image.new(source: source, rows: 1, cols: 2, fallback: "a cat")
        embed = described_class.new(EmbedSpec::Image::PhotoView.new(image: image))

        ENV["NO_COLOR"] = "1"
        expect(screen_text(embed, width: 6, height: 2)).to eq("photo:\na cat \n")
        expect(source.transmitted?).to be(false)
      end
    end
  end
end
