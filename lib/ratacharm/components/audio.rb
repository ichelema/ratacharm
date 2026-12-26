# frozen_string_literal: true

module Ratacharm
  module Components
    # One-line playback indicator for a Charming::Audio::Player, like Charming's
    # Audio: "▶ label" while the player is playing (theme :info, green without
    # a theme), "■ label" when stopped (:muted, dark gray); without a label,
    # just the glyph. The label's ANSI styling becomes cell styles. Display
    # only: no keys, no mouse, no Result, no Tab stop.
    #
    # The player only spawns the sound; this component reads `playing?` on
    # every draw. Keep it live with a controller timer that re-renders while
    # the sound plays and stops ticking once it ends:
    #
    #   timer :audio_ui, every: 0.25, action: :refresh, autostart: false
    #   slot(:audio) { Ratacharm::Components::Audio.new(player: player, label: "chime.wav") }
    #
    #   def play_chime
    #     player.play("chime.wav")
    #     start_timer(:audio_ui)
    #     show
    #   end
    #
    #   def refresh
    #     stop_timer(:audio_ui) unless player.playing?
    #     show
    #   end
    #
    #   def player = session[:player] ||= Charming::Audio::Player.new
    class Audio < Component
      def initialize(player:, label: nil, **assigns)
        super(**assigns)
        @player = player
        @label = label
      end

      attr_accessor :label

      def focusable? = false

      def draw(frame, area)
        playing = @player.playing?
        glyph = playing ? "▶" : "■"
        frame.render_widget(
          RatatuiRuby::Widgets::Paragraph.new(
            text: text(glyph),
            style: playing ? theme_style(:info, {fg: :green}) : theme_style(:muted, {fg: :dark_gray})
          ),
          area
        )
      end

      private

      # The label is converted without the glyph: a byte read does not join it, and
      # the tab stops count from the start of the label.
      def text(glyph)
        return glyph unless label

        first, *rest = Ansi.text(label.to_s)
        [first.with(spans: [RatatuiRuby::Text::Span.new(content: "#{glyph} "), *first.spans]), *rest]
      end
    end
  end
end
