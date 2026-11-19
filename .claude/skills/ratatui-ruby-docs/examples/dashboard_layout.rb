# frozen_string_literal: true

# Dashboard: layout annidati e widget di dati.
#
# Mostra:
#   - split verticale e orizzontale, con constraint misti (fixed / flex / percent)
#   - Tabs come navigazione in cima
#   - Gauge, LineGauge, Sparkline, BarChart in una griglia
#   - un tema di stili centralizzato
#   - dati che scorrono in una coda a lunghezza fissa
#
#   ruby dashboard_layout.rb

require "ratatui_ruby"

class Dashboard
  SCHEDE = ["Sistema", "Rete", "Storage"].freeze
  STORICO = 60

  def initialize
    @scheda = 0
    @tick = 0
    @serie = Array.new(STORICO) { rand(20..80) }
  end

  def run
    RatatuiRuby.run do |tui|
      @tui = tui
      @tema = {
        attivo:   tui.style(fg: :yellow, modifiers: [:bold]),
        inattivo: tui.style(fg: :dark_gray),
        muto:     tui.style(fg: :dark_gray),
        ok:       tui.style(fg: :green),
        allarme:  tui.style(fg: :red, modifiers: [:bold])
      }.freeze

      loop do
        campiona
        render
        break if input == :quit
      end
    end
  end

  private def campiona
    @tick += 1
    return unless (@tick % 8).zero?

    @serie << (@serie.last + rand(-12..12)).clamp(0, 100)
    @serie.shift while @serie.size > STORICO
  end

  private def render
    @tui.draw do |frame|
      barra, corpo, piede = @tui.split(
        frame.area,
        direction: :vertical,
        constraints: [@tui.fixed(1), @tui.flex(1), @tui.fixed(1)]
      )

      render_tabs(frame, barra)
      render_corpo(frame, corpo)
      render_piede(frame, piede)
    end
  end

  private def render_tabs(frame, area)
    frame.render_widget(
      @tui.tabs(
        titles: SCHEDE,
        selected_index: @scheda,
        divider: " │ ",
        style: @tema[:inattivo],
        highlight_style: @tema[:attivo]
      ),
      area
    )
  end

  private def render_corpo(frame, area)
    sinistra, destra = @tui.split(
      area, direction: :horizontal,
      constraints: [@tui.percent(45), @tui.flex(1)]
    )

    metriche, grafico = @tui.split(
      sinistra, direction: :vertical,
      constraints: [@tui.fixed(8), @tui.flex(1)]
    )

    render_metriche(frame, metriche)
    render_sparkline(frame, grafico)
    render_barre(frame, destra)
  end

  private def render_metriche(frame, area)
    riquadro = @tui.block(title: " Metriche ", borders: [:all], padding: [1, 1, 0, 0])
    frame.render_widget(riquadro, area)

    valori = { "CPU" => @serie.last / 100.0, "RAM" => 0.62, "Disco" => 0.91 }
    righe = @tui.split(
      riquadro.inner(area), direction: :vertical,
      constraints: Array.new(valori.size) { @tui.fixed(2) }
    )

    valori.each_with_index do |(nome, ratio), i|
      frame.render_widget(
        @tui.line_gauge(
          ratio: ratio,
          label: format("%-6s %3d%%", nome, (ratio * 100).round),
          filled_style: ratio > 0.85 ? @tema[:allarme] : @tema[:ok],
          unfilled_style: @tema[:muto]
        ),
        righe[i]
      )
    end
  end

  private def render_sparkline(frame, area)
    frame.render_widget(
      @tui.sparkline(
        data: @serie,
        max: 100,
        style: @tui.style(fg: :cyan),
        block: @tui.block(title: " Carico (60s) ", borders: [:all])
      ),
      area
    )
  end

  private def render_barre(frame, area)
    superiore, inferiore = @tui.split(
      area, direction: :vertical,
      constraints: [@tui.percent(60), @tui.flex(1)]
    )

    frame.render_widget(
      @tui.bar_chart(
        data: [
          @tui.bar_group(label: "Q1", bars: [@tui.bar(value: 42), @tui.bar(value: 55)]),
          @tui.bar_group(label: "Q2", bars: [@tui.bar(value: 61), @tui.bar(value: 48)]),
          @tui.bar_group(label: "Q3", bars: [@tui.bar(value: 73), @tui.bar(value: 66)])
        ],
        bar_width: 4,
        group_gap: 2,
        max: 100,
        style: @tui.style(fg: :magenta),
        label_style: @tema[:muto],
        block: @tui.block(title: " Trimestri ", borders: [:all])
      ),
      superiore
    )

    frame.render_widget(
      @tui.gauge(
        percent: (@serie.last * 0.7).round,
        label: "Sincronizzazione",
        gauge_style: @tui.style(fg: :blue),
        block: @tui.block(title: " Job ", borders: [:all])
      ),
      inferiore
    )
  end

  private def render_piede(frame, area)
    frame.render_widget(
      @tui.paragraph(
        text: @tui.line(
          spans: [
            @tui.span(content: " Tab", style: @tema[:attivo]),
            @tui.span(content: " scheda   ", style: @tema[:muto]),
            @tui.span(content: "q", style: @tema[:attivo]),
            @tui.span(content: " esci", style: @tema[:muto])
          ]
        )
      ),
      area
    )
  end

  private def input
    case @tui.poll_event
    in { type: :key, code: "q" } | { type: :key, code: "c", modifiers: ["ctrl"] }
      :quit
    in { type: :key, code: "tab" } | { type: :key, code: "right" }
      @scheda = (@scheda + 1) % SCHEDE.size
    in { type: :key, code: "left" }
      @scheda = (@scheda - 1) % SCHEDE.size
    else
      nil
    end
  end
end

Dashboard.new.run if __FILE__ == $PROGRAM_NAME
