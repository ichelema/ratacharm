# frozen_string_literal: true

# Audio demo: Charming::Audio::Player through Ratacharm — the player spawns a
# system binary (ffplay, or afplay / paplay / mpg123 / aplay) and never touches
# the TTY, so it works unchanged. p plays a short generated beep, s stops it,
# the Audio component's ▶/■ indicator stays live via a timer, q quits.
# Run with: bundle exec ruby examples/audio/app.rb
require "ratacharm"
require "tempfile"

module AudioDemo
  # A 0.3 s 880 Hz beep as 16-bit mono PCM WAV, written by hand (no sound file ships with the gem).
  def self.build_wav(seconds: 0.3, hz: 880, rate: 22_050)
    data = Array.new((seconds * rate).to_i) { |i| (Math.sin(2 * Math::PI * hz * i / rate) * 12_000).round }.pack("s<*")
    "RIFF".b + [36 + data.bytesize].pack("V") + "WAVEfmt ".b + [16, 1, 1, rate, rate * 2, 2, 16].pack("VvvVVvv") +
      "data".b + [data.bytesize].pack("V") + data
  end

  class ShowView < Ratacharm::View
    def draw(frame, area)
      help = available ? "p → play · s → stop · q quits" : "No audio player on PATH · q quits\ninstall ffmpeg (ffplay), or paplay/aplay on Linux"
      frame.render_widget(
        RatatuiRuby::Widgets::Paragraph.new(text: help),
        RatatuiRuby::Layout::Rect.new(x: 2, y: 1, width: area.width - 4, height: 2)
      )
      audio.draw(frame, RatatuiRuby::Layout::Rect.new(x: 2, y: 3, width: area.width - 4, height: 1))
    end
  end

  class DemoController < Charming::Controller
    include Ratacharm::ControllerHelpers

    key "q", :quit
    key "p", :play_chime
    key "s", :stop_chime
    timer :audio_ui, every: 0.25, action: :refresh, autostart: false # keeps ▶/■ live while playing
    slot(:audio) { Ratacharm::Components::Audio.new(player: player, label: "chime.wav") }

    def show
      draw ShowView.new(audio: audio, available: player.available?)
    end

    def play_chime
      return show unless player.available?

      player.play(chime.path)
      start_timer(:audio_ui)
      show
    end

    def stop_chime
      player.stop
      show
    end

    def refresh
      stop_timer(:audio_ui) unless player.playing?
      show
    end

    # Every way out comes through here. Windows does not delete a file in use:
    # a player still running would leave the beep's behind.
    def screen_exited
      player.stop if player.playing?
    end

    private

    # Runtime engine handle: build once in session, never per render.
    def player
      session[:player] ||= Charming::Audio::Player.new
    end

    # Written on the first play to a file only this run has; Ruby deletes it at
    # exit, or as soon as nothing holds the Tempfile: the session does.
    def chime
      session[:chime] ||= Tempfile.new(["chime", ".wav"], binmode: true).tap do |file|
        file.write(AudioDemo.build_wav)
        file.close
      end
    end
  end

  class Application < Charming::Application
    routes do
      root "demo#show"
    end
  end
end

Ratacharm.run(AudioDemo::Application.new)
