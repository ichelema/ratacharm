# frozen_string_literal: true

# Widget con stato: List + Table + Scrollbar, con click-to-row corretto.
#
# Mostra:
#   - ListState / TableState creati UNA VOLTA, fuori dal loop
#   - render_stateful_widget (lo state ha la precedenza sul widget)
#   - read-back di state.offset per convertire una coordinata mouse in un indice
#   - Rect salvati durante il draw per l'hit testing
#   - ScrollbarState derivata dall'offset della lista
#   - la trappola dell'indicizzazione ottimistica di select_next / select_previous
#
#   ruby stateful_browser.rb

require "ratatui_ruby"

class Browser
  CATEGORIE = ["Utenti", "Ordini", "Prodotti", "Fatture", "Log"].freeze

  INTESTAZIONI = {
    "Utenti"   => ["Nome", "Email", "Ruolo"],
    "Ordini"   => ["ID", "Stato", "Importo"],
    "Prodotti" => ["Prodotto", "SKU", "Scorte"],
    "Fatture"  => ["Numero", "Stato", "Importo"],
    "Log"      => ["Evento", "Azione", "IP"]
  }.freeze

  def initialize
    srand(1234) # dati riproducibili
    @dati = {
      "Utenti"   => Array.new(40) { |i| ["Utente #{i}", "u#{i}@esempio.it", %w[Admin Editor Lettore].sample] },
      "Ordini"   => Array.new(40) { |i| ["ORD-#{1000 + i}", ["Completato", "In attesa", "Fallito"].sample, "€ #{rand(10..900)}"] },
      "Prodotti" => Array.new(40) { |i| ["Prodotto #{i}", "SKU-#{2000 + i}", rand(0..99).to_s] },
      "Fatture"  => Array.new(40) { |i| ["FAT-#{i.to_s.rjust(5, '0')}", ["Pagata", "Da pagare"].sample, "€ #{rand(50..5000)}"] },
      "Log"      => Array.new(40) { |i| ["evt-#{i}", ["login", "logout", "errore"].sample, "10.0.0.#{rand(1..254)}"] }
    }.freeze

    # State object: UNA VOLTA, fuori dal loop. Ricrearli azzera selezione e scroll.
    @stato_lista = RatatuiRuby::ListState.new(0)
    @stato_tabella = RatatuiRuby::TableState.new(0)

    @pannello = :lista
  end

  def run
    RatatuiRuby.run do |tui|
      @tui = tui
      @attivo = tui.style(fg: :yellow, modifiers: [:bold])
      @inattivo = tui.style(fg: :dark_gray)
      @selezione = tui.style(bg: :blue, fg: :white, modifiers: [:bold])

      loop do
        render
        break if input == :quit
      end
    end
  end

  # --- rendering -------------------------------------------------------------

  private def render
    @tui.draw do |frame|
      principale, aiuto = @tui.split(
        frame.area, direction: :vertical,
        constraints: [@tui.flex(1), @tui.fixed(1)]
      )

      # I Rect vanno SALVATI qui: ricalcolarli nell'handler del mouse
      # significa avere due copie della stessa matematica, che divergono.
      @area_lista, @area_tabella = @tui.split(
        principale, direction: :horizontal,
        constraints: [@tui.percent(28), @tui.flex(1)]
      )

      render_lista(frame)
      render_tabella(frame)

      frame.render_widget(
        @tui.paragraph(
          text: " Tab pannello   ↑↓ naviga   Home/End estremi   click seleziona   q esci",
          style: @inattivo
        ),
        aiuto
      )
    end
  end

  private def render_lista(frame)
    lista = @tui.list(
      items: CATEGORIE,
      highlight_style: @selezione,
      block: cornice(" Categorie ", @pannello == :lista)
    )
    frame.render_stateful_widget(lista, @area_lista, @stato_lista)

    scrollbar(frame, @area_lista, CATEGORIE.size, @stato_lista.offset, @area_lista.height - 2)
  end

  private def render_tabella(frame)
    categoria = CATEGORIE[@stato_lista.selected || 0]
    righe = @dati[categoria]

    tabella = @tui.table(
      header: INTESTAZIONI[categoria],
      rows: righe,
      widths: [@tui.percent(35), @tui.flex(1), @tui.fixed(12)],
      row_highlight_style: @selezione,
      column_spacing: 2,
      block: cornice(" #{categoria} (#{righe.size}) ", @pannello == :tabella)
    )
    frame.render_stateful_widget(tabella, @area_tabella, @stato_tabella)

    scrollbar(frame, @area_tabella, righe.size, @stato_tabella.offset, @area_tabella.height - 4)
  end

  private def scrollbar(frame, area, totale, posizione, viewport)
    stato = RatatuiRuby::ScrollbarState.new(totale)
    stato.position = posizione
    stato.viewport_content_length = [viewport, 0].max

    # content_length e position del widget sono ignorati in modalità stateful.
    frame.render_stateful_widget(
      @tui.scrollbar(content_length: 0, position: 0,
                     orientation: :vertical_right,
                     track_symbol: nil, thumb_symbol: "▐"),
      area, stato
    )
  end

  private def cornice(titolo, attivo)
    @tui.block(title: titolo, borders: [:all],
               border_style: attivo ? @attivo : @inattivo)
  end

  # --- input -----------------------------------------------------------------

  private def input
    case @tui.poll_event
    in { type: :key, code: "q" } | { type: :key, code: "c", modifiers: ["ctrl"] }
      :quit
    in { type: :key, code: "tab" } | { type: :key, code: "left" } | { type: :key, code: "right" }
      @pannello = @pannello == :lista ? :tabella : :lista
    in { type: :key, code: "down" }  then avanti
    in { type: :key, code: "up" }    then indietro
    in { type: :key, code: "home" }  then primo
    in { type: :key, code: "end" }   then ultimo
    in { type: :mouse, kind: "down", x:, y: } then click(x, y)
    in { type: :mouse, kind: "scroll_down" }  then avanti
    in { type: :mouse, kind: "scroll_up" }    then indietro
    else
      nil
    end
  end

  # select_next incrementa OTTIMISTICAMENTE, anche oltre la fine: il renderer
  # riporta nel range al draw. Per sapere se la selezione è cambiata davvero,
  # controlla i limiti PRIMA.
  private def avanti
    if @pannello == :lista
      return if (@stato_lista.selected || 0) >= CATEGORIE.size - 1

      @stato_lista.select_next
      reset_tabella
    else
      return if (@stato_tabella.selected || 0) >= righe_correnti.size - 1

      @stato_tabella.select_next
    end
  end

  private def indietro
    stato = @pannello == :lista ? @stato_lista : @stato_tabella
    return if (stato.selected || 0) <= 0

    stato.select_previous
    reset_tabella if @pannello == :lista
  end

  private def primo
    if @pannello == :lista
      @stato_lista.select_first
      reset_tabella
    else
      @stato_tabella.select_first
    end
  end

  private def ultimo
    if @pannello == :lista
      @stato_lista.select(CATEGORIE.size - 1)
      reset_tabella
    else
      @stato_tabella.select(righe_correnti.size - 1)
    end
  end

  private def reset_tabella
    @stato_tabella.select(0)
    @stato_tabella.select_column(nil)
  end

  private def righe_correnti = @dati[CATEGORIE[@stato_lista.selected || 0]]

  # L'indice cliccato NON è mouse_y - area.y: bisogna sottrarre le decorazioni
  # e sommare l'offset di scroll, che il backend calcola durante il draw.
  private def click(x, y)
    if @area_lista.contains?(x, y)
      @pannello = :lista
      bordo = 1
      i = (y - @area_lista.y - bordo) + @stato_lista.offset
      return unless i.between?(0, CATEGORIE.size - 1)

      @stato_lista.select(i)
      reset_tabella

    elsif @area_tabella.contains?(x, y)
      @pannello = :tabella
      bordo = 1
      intestazione = 1
      i = (y - @area_tabella.y - bordo - intestazione) + @stato_tabella.offset
      @stato_tabella.select(i) if i.between?(0, righe_correnti.size - 1)
    end
  end
end

Browser.new.run if __FILE__ == $PROGRAM_NAME
