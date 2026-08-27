# frozen_string_literal: true

require "spec_helper"

RSpec.describe Ratacharm::Backend do
  let(:backend) { described_class.new }

  def translate(event)
    allow(RatatuiRuby).to receive(:poll_event).and_return(event)
    backend.read_event(timeout: 0)
  end

  it "translates keys with modifiers" do
    event = translate(RatatuiRuby::Event::Key.new(code: "s", modifiers: ["ctrl"], kind: :standard))

    expect(event).to eq(Charming::Events::KeyEvent.new(key: :s, char: "s", ctrl: true))
  end

  it "translates esc and back_tab to Charming's names" do
    expect(translate(RatatuiRuby::Event::Key.new(code: "esc", modifiers: [], kind: :standard)).key).to eq(:escape)

    back_tab = translate(RatatuiRuby::Event::Key.new(code: "back_tab", modifiers: [], kind: :standard))
    expect(back_tab).to have_attributes(key: :tab, shift: true)
  end

  it "translates mouse clicks and scrolls to Charming button codes" do
    click = translate(RatatuiRuby::Event::Mouse.new(kind: "down", x: 4, y: 7, button: "left", modifiers: []))
    expect(click).to have_attributes(button: 0, x: 4, y: 7)
    expect(click.click?).to be true

    scroll = translate(RatatuiRuby::Event::Mouse.new(kind: "scroll_down", x: 1, y: 2, button: nil, modifiers: []))
    expect(scroll.scroll?).to be true
  end

  it "translates releases so they never read as clicks (would double-fire buttons)" do
    release = translate(RatatuiRuby::Event::Mouse.new(kind: "up", x: 4, y: 7, button: "left", modifiers: []))

    expect(release.release?).to be true
    expect(release.click?).to be false
  end

  it "returns nil on Event::None so the runtime treats it as a timeout" do
    expect(translate(RatatuiRuby::Event::None.new)).to be_nil
  end
end
