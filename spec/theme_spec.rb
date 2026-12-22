# frozen_string_literal: true

require "spec_helper"
require "weakref"

RSpec.describe Ratacharm::Theme do
  let(:theme) { Charming::UI::Theme.load_builtin("nord") }

  # Both are process-wide: spec_helper pins the level, nothing sets the background.
  after do
    Charming::UI::Background.assume = nil
    Charming::UI::ColorSupport.level = :truecolor
  end

  it "converts theme tokens into ratatui styles" do
    selected = described_class.style(theme, :selected)

    expect(selected).to be_a(RatatuiRuby::Style::Style)
    expect(selected.fg).to match(/\A#\h{6}\z/)
  end

  it "caches per theme object and token" do
    expect(described_class.style(theme, :title)).to equal(described_class.style(theme, "title"))
  end

  it "keeps the tokens cached before when it caches another" do
    title = described_class.style(theme, :title)
    described_class.style(theme, :text)

    expect(described_class.style(theme, :title)).to equal(title)
  end

  # The cache cannot hold a Symbol, and its own error hid the mistake.
  it "says what is wrong with a theme given by name" do
    [:nord, "nord", 1, nil].each do |name|
      expect { described_class.style(name, :text) }.to raise_error(NoMethodError, /undefined method 'style' for/)
    end
  end

  it "returns nil for tokens the theme lacks" do
    expect(described_class.style(Charming::UI::Theme.new({text: {foreground: :red}}), :selected)).to be_nil
  end

  it "keeps separate entries for distinct theme objects with the same tokens" do
    red = Charming::UI::Theme.new({text: {foreground: :red}})
    blue = Charming::UI::Theme.new({text: {foreground: :blue}})

    expect([described_class.style(red, :text).fg, described_class.style(blue, :text).fg]).to eq(%i[red blue])
  end

  # The style of the first draw stayed for the whole session.
  it "follows the terminal's background, there and back" do
    theme = Charming::UI::Theme.new({text: {foreground: Charming::UI.adaptive(light: "#000000", dark: "#ffffff")}})

    colors = %i[dark light dark].map do |background|
      Charming::UI::Background.assume = background
      described_class.style(theme, :text).fg
    end
    expect(colors).to eq(["#ffffff", "#000000", "#ffffff"])
  end

  it "follows the color level, there and back" do
    theme = Charming::UI::Theme.new({text: {foreground: "#ff0000"}})

    colors = %i[truecolor color256 color16 none truecolor].map do |level|
      Charming::UI::ColorSupport.level = level
      described_class.style(theme, :text)&.fg
    end
    expect(colors).to eq(["#ff0000", "196", :red, nil, "#ff0000"])
  end

  # A view that builds its theme at every draw kept them all alive. The GC may
  # still see a few on the stack.
  it "lets go of the themes nothing else uses" do
    themes = Array.new(200) do
      theme = Charming::UI::Theme.load_builtin("nord")
      %i[text title].each { |token| described_class.style(theme, token) }
      WeakRef.new(theme)
    end
    GC.start

    expect(themes.count(&:weakref_alive?)).to be < 20
  end

  it "asks a theme only once for a token it lacks" do
    allow(theme).to receive(:style).and_call_original

    2.times { expect(described_class.style(theme, :nope)).to be_nil }
    expect(theme).to have_received(:style).once
  end
end
