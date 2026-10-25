# frozen_string_literal: true

require "spec_helper"

RSpec.describe Ratacharm::Theme do
  let(:theme) { Charming::UI::Theme.load_builtin("nord") }

  it "converts theme tokens into ratatui styles" do
    selected = described_class.style(theme, :selected)

    expect(selected).to be_a(RatatuiRuby::Style::Style)
    expect(selected.fg).to match(/\A#\h{6}\z/)
  end

  it "caches per theme object and token" do
    expect(described_class.style(theme, :title)).to equal(described_class.style(theme, "title"))
  end

  it "returns nil for tokens the theme lacks" do
    expect(described_class.style(Charming::UI::Theme.new({text: {foreground: :red}}), :selected)).to be_nil
  end

  it "keeps separate entries for distinct theme objects with the same tokens" do
    red = Charming::UI::Theme.new({text: {foreground: :red}})
    blue = Charming::UI::Theme.new({text: {foreground: :blue}})

    expect([described_class.style(red, :text).fg, described_class.style(blue, :text).fg]).to eq(%i[red blue])
  end
end
