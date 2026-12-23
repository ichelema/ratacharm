# frozen_string_literal: true

require "spec_helper"

# A Button counting activations, with a live label, as the only focus slot.
module ButtonSpec
  Rect = RatatuiRuby::Layout::Rect

  class ShowView < Ratacharm::View
    def panes(_area) = {button: Rect.new(x: 2, y: 1, width: 12, height: 1)}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "count=#{count}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      button.draw(frame, panes(area)[:button])
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    on_select :button, :bump
    slot(:button) { Ratacharm::Components::Button.new(label: -> { @count }) }

    def show
      @count ||= 0
      draw ShowView.new(button: button, count: @count)
    end

    def bump(_ = nil) = (@count += 1) && show
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::Button do
  let(:result) { Charming::Components::Result }
  let(:button) { described_class.new(label: "[ go ]") }

  def mouse_event(button, **flags) = Charming::Events::MouseEvent.new(button: button, x: 1, y: 0, **flags)

  describe "keys" do
    it "fires on enter and space and leaves every other key unhandled" do
      expect(button.handle_key(key_event("enter"))).to eq(result.selected(nil))
      expect(button.handle_key(key_event("space"))).to eq(result.selected(nil))
      %w[x tab escape].each { |key| expect(button.handle_key(key_event(key))).to be_nil }
    end
  end

  describe "mouse" do
    it "fires on a left click only: other buttons, drags, releases and the wheel do nothing" do
      expect(button.handle_mouse(mouse_event(0))).to eq(result.selected(nil))
      expect(button.handle_mouse(mouse_event(1))).to be_nil
      expect(button.handle_mouse(mouse_event(2))).to be_nil
      expect(button.handle_mouse(mouse_event(0, motion: true))).to be_nil
      expect(button.handle_mouse(mouse_event(3, release: true))).to be_nil
      expect(button.handle_mouse(mouse_event(65))).to be_nil
    end
  end

  describe "label" do
    it "draws any object via to_s and follows live labels" do
      count = 41
      live = described_class.new(label: -> { count })
      count += 1

      expect(live.text).to eq("42")
      expect(screen_text(live, width: 6, height: 1)).to eq("42    \n")
      expect(screen_text(described_class.new(label: :save), width: 6, height: 1)).to eq("save  \n")
      expect(screen_text(described_class.new(label: nil), width: 6, height: 1)).to eq("      \n")
      expect(screen_text(described_class.new(label: [:save, 42]), width: 6, height: 2)).to eq("save  \n42    \n")
    end

    # ratatui refused such a label (TypeError).
    it "draws a label read in a C locale or as bytes as UTF-8" do
      read = described_class.new(label: String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII)) # File.read in a C locale
      expect(screen_text(read, width: 6, height: 1)).to eq("café  \n")
      expect(screen_text(described_class.new(label: -> { "\xC3\xA9t\xC3\xA9".b }), width: 6, height: 1)).to eq("été   \n") # ENV, File.binread
    end

    it "keeps ratatui text and its styling" do
      span = RatatuiRuby::Text::Span.new(content: "ok", style: RatatuiRuby::Style::Style.new(fg: :green))
      line = RatatuiRuby::Text::Line.new(spans: [span])

      [span, line, [line]].each do |label|
        headless(4, 1) do
          Ratacharm::Renderer.new.render(described_class.new(label: label))
          expect([RatatuiRuby.get_buffer_content, RatatuiRuby.get_cell_at(0, 0).fg]).to eq(["ok  \n", :green])
        end
      end
    end
  end

  describe "drawing" do
    it "never raises on tiny areas" do
      [[0, 0], [1, 1], [3, 1]].each do |width, height|
        expect { draw_text(width: 4, height: 2) { |frame, _| button.draw(frame, ButtonSpec::Rect.new(x: 0, y: 0, width: width, height: height)) } }.not_to raise_error
      end
    end

    it "shows focus with FOCUS_STYLE, or the theme's title token" do
      button.focused = true
      headless(6, 1) do
        Ratacharm::Renderer.new.render(button)
        expect([RatatuiRuby.get_cell_at(0, 0).fg, RatatuiRuby.get_cell_at(0, 0).modifiers]).to eq([:yellow, [:bold]])
      end

      nord = Charming::UI::Theme.load_builtin("nord")
      button.app_theme = nord
      headless(6, 1) do
        Ratacharm::Renderer.new.render(button)
        expect(RatatuiRuby.get_cell_at(0, 0).fg).to eq(Ratacharm::Theme.style(nord, :title).fg)
      end
    end
  end

  describe "end to end" do
    let(:app) { ButtonSpec::Application.new }

    it "fires once for a press dragged across it" do
      frames = run_app(app, click(3, 1), drag(4, 1), drag(5, 1), drag(6, 1), release(6, 1), width: 20, height: 3)

      expect(frames.last).to include("count=1").and include("  1")
    end

    it "ignores a right click and fires on space while focused" do
      frames = run_app(app, click(3, 1, button: :right), release(3, 1, button: :right), keystroke("space"), width: 20, height: 3)

      expect(frames.map { |frame| frame.lines.first.strip }).to eq(["count=0", "count=1"])
    end
  end
end

RSpec.describe Ratacharm::Components::Button, "basics" do
  let(:result) { Charming::Components::Result }

  def key(name) = Charming::Events::KeyEvent.new(key: name)

  it "fires on enter and click, with a live label" do
    count = 0
    button = described_class.new(label: -> { "[ #{count} ]" })

    expect(button.handle_key(key(:enter))).to eq(result.selected(nil))
    expect(button.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0))).to eq(result.selected(nil))
    count += 1
    expect(button.text).to eq("[ 1 ]")
    expect(button.handle_key(key(:x))).to be_nil
  end
end
