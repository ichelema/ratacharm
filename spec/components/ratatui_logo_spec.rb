# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/ratatui_logo"

RSpec.describe Ratacharm::Components::RatatuiLogo do
  let(:logo) { described_class.new }

  it "draws ratatui's small logo at its natural size" do
    expect([logo.width, logo.height]).to eq([27, 2])
    expect(screen_text(logo, width: logo.width, height: logo.height)).to eq(<<~LOGO)
      █▀▀▄ ▄▀▀▄▝▜▛▘▄▀▀▄▝▜▛▘█  █ █
      █▀▀▄ █▀▀█ ▐▌ █▀▀█ ▐▌ ▀▄▄▀ █
    LOGO
  end

  it "draws from its area's corner, leaving the rest of a larger area blank" do
    text = draw_text(width: 30, height: 4) { |frame, _| logo.draw(frame, RatatuiRuby::Layout::Rect.new(x: 2, y: 1, width: 28, height: 3)) }

    expect(text.lines).to eq([
      "#{" " * 30}\n",
      "  █▀▀▄ ▄▀▀▄▝▜▛▘▄▀▀▄▝▜▛▘█  █ █ \n",
      "  █▀▀▄ █▀▀█ ▐▌ █▀▀█ ▐▌ ▀▄▄▀ █ \n",
      "#{" " * 30}\n"
    ])
  end

  it "clips to small areas without raising" do
    expect(screen_text(logo, width: 0, height: 0)).to eq("")
    expect(screen_text(logo, width: 1, height: 1)).to eq("█\n")
    expect(screen_text(logo, width: 9, height: 1)).to eq("█▀▀▄ ▄▀▀▄\n")
  end

  it "keeps the theme's text colors, having none of its own" do
    nord = Charming::UI::Theme.load_builtin("nord")
    text = Ratacharm::Theme.style(nord, :text)

    headless(27, 2) do
      Ratacharm::Renderer.new.render(described_class.new(theme: nord))
      expect(RatatuiRuby.get_cell_at(0, 0)).to have_attributes(symbol: "█", fg: text.fg, bg: text.bg)
    end
  end

  it "is display only, no Tab stop" do
    expect(logo.handle_key(key_event("enter"))).to be_nil
    expect(logo.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0))).to be_nil
    expect(logo).not_to be_focusable
  end
end
