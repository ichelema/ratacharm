# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/audio"

module AudioSpec
  # Stands in for Charming::Audio::Player: the sound ends after a few playing? checks.
  class FadingPlayer
    def initialize(checks) = @checks = checks

    def playing? = (@checks -= 1) >= 0
  end

  class ShowView < Ratacharm::View
    def draw(frame, area) = audio.draw(frame, area)
  end

  # The documented wiring; :finish only ends the run once the indicator stops ticking.
  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    timer :audio_ui, every: 0.01, action: :refresh, autostart: false
    timer :finish, every: 0.05, action: :finish
    slot(:audio) { Ratacharm::Components::Audio.new(player: player, label: "chime") }

    def show = draw(ShowView.new(audio: audio))

    def screen_entered = start_timer(:audio_ui) # the sound is already playing

    def refresh
      stop_timer(:audio_ui) unless player.playing?
      show
    end

    def finish = (quit unless timer_running?(:audio_ui))

    private

    def player = @player ||= FadingPlayer.new(2)
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::Audio do
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }
  let(:player) { Struct.new(:playing) { alias_method :playing?, :playing }.new(true) }
  let(:audio) { described_class.new(player: player, label: "chime.wav") }

  def first_cell(component)
    headless(12, 1) do
      Ratacharm::Renderer.new.render(component)
      RatatuiRuby.get_cell_at(0, 0)
    end
  end

  it "shows ▶ and the label while playing, ■ once stopped, reading the player on every draw" do
    expect(screen_text(audio, width: 12, height: 1)).to eq("▶ chime.wav \n")

    player.playing = false
    expect(screen_text(audio, width: 12, height: 1)).to eq("■ chime.wav \n")
  end

  it "shows Charming's text for any label (the glyph alone for nil or false), and a new label once set" do
    [nil, false, "", "chime.wav", :jingle].each do |label|
      text = Charming::Components::Audio.new(player: player, label: label).render
      expect(screen_text(described_class.new(player: player, label: label), width: 12, height: 1)).to eq("#{text.ljust(12)}\n")
    end

    bare = described_class.new(player: player)
    bare.label = "next.ogg"
    expect(bare.label).to eq("next.ogg")
    expect(screen_text(bare, width: 12, height: 1)).to eq("▶ next.ogg  \n")
  end

  # Joining the UTF-8 glyph to the bytes raised Encoding::CompatibilityError on every draw.
  it "draws a label read in a C locale or as bytes as UTF-8, and hands back the app's own label" do
    read = String.new("canci\xC3\xB3n.wav", encoding: Encoding::US_ASCII).freeze # File.read in a C locale
    bytes = "canci\xC3\xB3n.wav".b.freeze # Dir.children, ARGV in a C locale
    player.playing = false

    [read, bytes, Pathname.new(bytes)].each do |label|
      named = described_class.new(player: player, label: label)

      expect(screen_text(named, width: 13, height: 1)).to eq("■ canción.wav\n")
      expect(named.label).to equal(label)
    end

    player.playing = true
    expect(screen_text(described_class.new(player: player, label: bytes), width: 13, height: 1)).to eq("▶ canción.wav\n")
    expect(screen_text(described_class.new(player: player, label: "a\xFFb".b), width: 5, height: 1)).to eq("▶ a\u{FFFD}b\n")
  end

  it "paints playing green and stopped dark gray without a theme, :info and :muted with one" do
    expect(first_cell(audio).fg).to eq(:green)
    player.playing = false
    expect(first_cell(audio).fg).to eq(:dark_gray)

    audio.app_theme = nord
    expect(first_cell(audio).fg).to eq(Ratacharm::Theme.style(nord, :muted).fg)
    player.playing = true
    expect(first_cell(audio).fg).to eq(Ratacharm::Theme.style(nord, :info).fg)
  end

  it "is display only, no Tab stop" do
    expect(audio).not_to be_focusable
    expect(audio.handle_key(key_event("space"))).to be_nil
    expect(audio.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0))).to be_nil
  end

  it "draws on tiny areas without raising" do
    expect(screen_text(audio, width: 0, height: 0)).to eq("")
    expect(screen_text(audio, width: 1, height: 1)).to eq("▶\n")
  end

  it "stays live through a controller timer that stops once the sound ends, end to end" do
    frames = run_app(AudioSpec::Application.new, quit: false, width: 12, height: 1)

    expect(frames.first).to eq("▶ chime     \n")
    expect(frames.last).to eq("■ chime     \n")
  end
end
