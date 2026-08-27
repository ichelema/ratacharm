# frozen_string_literal: true

# Audio demo: Charming::Audio::Player through Ratacharm — the player spawns a
# system binary (ffplay on Windows/MSYS2) and never touches the TTY, so it
# works unchanged. p plays a Windows system chime, s stops it, the ▶/■
# indicator stays live via a timer, q quits.
# Run with: bundle exec ruby examples/audio/app.rb
require "ratacharm"

module AudioDemo
  CHIME = "C:/Windows/Media/Alarm01.wav"

  class ShowView < Ratacharm::View
    def draw(frame, area)
      lines = [
        "p → play · s → stop · q → esce   (backend: ffplay)",
        "",
        available ? (playing ? "▶  playing #{File.basename(CHIME)}…" : "■  stopped") :
          "Nessun player audio sul PATH (serve ffplay: pacman -S mingw-w64-ucrt-x86_64-ffmpeg)"
      ]
      frame.render_widget(
        RatatuiRuby::Widgets::Paragraph.new(text: lines.join("\n")),
        RatatuiRuby::Layout::Rect.new(x: 2, y: 1, width: area.width - 4, height: 5)
      )
    end
  end

  class DemoController < Charming::Controller
    include Ratacharm::ControllerHelpers

    key "q", :quit
    key "p", :play_chime
    key "s", :stop_chime
    timer :audio_ui, every: 0.25, action: :show # keeps the ▶/■ indicator live
    on_task :chime, action: :show

    def show
      draw ShowView.new(playing: player.playing?, available: player.available?)
    end

    def play_chime
      return show unless player.available?

      player.play(CHIME)
      run_task(:chime) { player.wait } # completion event when the sound ends
      show
    end

    def stop_chime
      player.stop
      show
    end

    private

    # Runtime engine handle: build once in session, never per render.
    def player
      session[:player] ||= Charming::Audio::Player.new
    end
  end

  class Application < Charming::Application
    routes do
      root "demo#show"
    end
  end
end

Ratacharm.run(AudioDemo::Application.new)
