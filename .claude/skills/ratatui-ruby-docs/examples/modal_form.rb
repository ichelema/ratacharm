# frozen_string_literal: true

# Tree API dichiarativa: form con modale, centratura e cursore.
#
# Mostra:
#   - l'albero dichiarativo (qui passato a frame.render_widget)
#   - Overlay per l'asse Z (i layer successivi disegnano sopra)
#   - Center per centrare senza calcolare Rect
#   - Cursor per il cursore lampeggiante (equivalente di set_cursor_position)
#   - Clear per pulire lo sfondo sotto un popup
#   - input testuale carattere per carattere, con backspace
#
# Confronto: la Frame API (draw con blocco) serve quando ti servono i Rect
# per l'hit testing del mouse. Qui l'albero resta dichiarativo, ma il cursore
# NECESSITA della Frame API: in ratatui_ruby 1.5.2 un Cursor dentro un albero
# (draw(albero) senza blocco, o annidato in Overlay/Center) è un no-op e non
# sposta il cursore hardware. Funziona solo se è il widget passato direttamente
# a frame.render_widget: le sue coordinate sono relative al Rect di destinazione.
#
#   ruby modal_form.rb

require "ratatui_ruby"

class FormLogin
  ETICHETTA_UTENTE = "Utente:   "
  ETICHETTA_PASSWORD = "Password: "
  LARGHEZZA_PERCENT = 60
  ALTEZZA_PERCENT = 30

  def initialize
    @utente = +""
    @password = +""
    @campo = :utente
    @esito = nil # nil | :ok | :errore
  end

  def run
    RatatuiRuby.run do |tui|
      @tui = tui
      loop do
        tui.draw do |frame|
          # L'albero già composto: il disegno resta dichiarativo.
          frame.render_widget(vista, frame.area)
          # Il Cursor va passato direttamente a render_widget (vedi cursore).
          frame.render_widget(cursore, area_form(frame.area)) unless @esito
        end
        break if input == :quit
      end
    end
  end

  # --- composizione dell'albero ----------------------------------------------

  private def vista
    base = @tui.center(child: form, width_percent: LARGHEZZA_PERCENT, height_percent: ALTEZZA_PERCENT)

    return base unless @esito

    # Overlay: il popup disegna sopra il form.
    @tui.overlay(layers: [base, popup])
  end

  private def form
    @tui.paragraph(
      text: [
        riga_campo(ETICHETTA_UTENTE, @utente, :utente),
        riga_campo(ETICHETTA_PASSWORD, "•" * @password.length, :password),
        @tui.line(spans: [@tui.span(content: "")]),
        @tui.line(
          spans: [@tui.span(
            content: "Tab cambia campo · Invio conferma · Esc esce",
            style: @tui.style(fg: :dark_gray)
          )],
          alignment: :center
        )
      ],
      block: @tui.block(
        title: " Accesso ",
        title_alignment: :center,
        borders: [:all],
        border_type: :rounded,
        border_style: @tui.style(fg: :cyan),
        padding: [1, 1, 1, 0] # [sinistra, destra, sopra, sotto]
      )
    )
  end

  # Stessa matematica del widget Center (margini = (100 - percentuale) / 2),
  # così il Cursor cade dentro il form disegnato da Center.
  private def area_form(area)
    margine_v = (100 - ALTEZZA_PERCENT) / 2
    margine_h = (100 - LARGHEZZA_PERCENT) / 2
    _, fascia, _ = @tui.split(
      area, direction: :vertical,
      constraints: [@tui.percent(margine_v), @tui.percent(ALTEZZA_PERCENT), @tui.percent(margine_v)]
    )
    _, form_area, _ = @tui.split(
      fascia, direction: :horizontal,
      constraints: [@tui.percent(margine_h), @tui.percent(LARGHEZZA_PERCENT), @tui.percent(margine_h)]
    )
    form_area
  end

  private def riga_campo(etichetta, valore, campo)
    attivo = @campo == campo && @esito.nil?
    @tui.line(
      spans: [
        @tui.span(content: etichetta,
                  style: @tui.style(fg: attivo ? :yellow : :dark_gray,
                                    modifiers: attivo ? [:bold] : [])),
        @tui.span(content: valore)
      ]
    )
  end

  # Coordinate relative all'area del form (area_form):
  #   x = bordo(1) + padding sinistro(1) + etichetta + testo mostrato
  #   y = bordo(1) + padding superiore(1) + indice della riga
  private def cursore
    etichetta, mostrato, riga = if @campo == :utente
      [ETICHETTA_UTENTE, @utente, 0]
    else
      [ETICHETTA_PASSWORD, "•" * @password.length, 1]
    end

    @tui.cursor(
      x: 1 + 1 + @tui.text_width(etichetta) + @tui.text_width(mostrato),
      y: 1 + 1 + riga
    )
  end

  private def popup
    ok = @esito == :ok
    @tui.center(
      child: @tui.overlay(
        layers: [
          @tui.clear, # pulisce lo sfondo: senza, il form traspare
          @tui.paragraph(
            text: ok ? "Accesso riuscito.\nPremi q per uscire." : "Credenziali vuote.\nPremi Esc per riprovare.",
            alignment: :center,
            wrap: true,
            style: @tui.style(fg: ok ? :green : :red, modifiers: [:bold]),
            block: @tui.block(borders: [:all], border_type: :double,
                              border_style: @tui.style(fg: ok ? :green : :red))
          )
        ]
      ),
      width_percent: 40,
      height_percent: 25
    )
  end

  # --- input -----------------------------------------------------------------

  private def input
    case @tui.poll_event
    in { type: :key, code: "c", modifiers: ["ctrl"] }
      :quit

    in { type: :key, code: "q" } if @esito == :ok
      :quit

    in { type: :key, code: "esc" }
      return :quit if @esito.nil?

      @esito = nil

    in { type: :key, code: "enter" } if @esito.nil?
      @esito = (@utente.empty? || @password.empty?) ? :errore : :ok

    in { type: :key, code: "tab" } if @esito.nil?
      @campo = @campo == :utente ? :password : :utente

    in { type: :key, code: "backspace" } if @esito.nil?
      campo_corrente.chop!

    in { type: :key, code: } if @esito.nil? && code.length == 1
      campo_corrente << code

    else
      nil
    end
  end

  private def campo_corrente = @campo == :utente ? @utente : @password
end

FormLogin.new.run if __FILE__ == $PROGRAM_NAME
