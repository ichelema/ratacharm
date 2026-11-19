# frozen_string_literal: true

# Model-View-Update in un solo file.
#
# Mostra:
#   - Model immutabile (Data) come unica fonte di verità
#   - Msg semantici che disaccoppiano gli eventi grezzi dalla logica
#   - Update: funzione PURA (msg, model) -> model, testabile senza terminale
#   - View: rendering puro che riceve il model
#   - il runtime: draw → poll → map → update
#
# In un progetto reale questi quattro pezzi stanno in file separati
# (model/, update.rb, view/). Qui sono insieme per leggibilità.
#
#   ruby mvu_counter.rb
#   ruby mvu_counter.rb --test    # esegue i test della logica pura, senza TUI

require "ratatui_ruby"

# --- Model -------------------------------------------------------------------

class AppModel < Data.define(:contatore, :passo, :storico, :dimensione)
  MAX_STORICO = 12

  def self.initial
    new(contatore: 0, passo: 1, storico: [], dimensione: [80, 24])
  end

  def registra(azione)
    with(storico: (storico + [azione]).last(MAX_STORICO))
  end
end

# --- Msg ---------------------------------------------------------------------

module Msg
  Incrementa   = Data.define
  Decrementa   = Data.define
  Azzera       = Data.define
  CambiaPasso  = Data.define(:delta)
  Ridimensiona = Data.define(:width, :height)
  Ignora       = Data.define
  Esci         = Data.define
end

# --- Update (puro) -----------------------------------------------------------

module Update
  extend self

  def call(msg, model)
    case msg
    in Msg::Esci | Msg::Ignora
      model
    in Msg::Incrementa
      model.with(contatore: model.contatore + model.passo).registra("+#{model.passo}")
    in Msg::Decrementa
      model.with(contatore: model.contatore - model.passo).registra("-#{model.passo}")
    in Msg::Azzera
      model.with(contatore: 0).registra("reset")
    in Msg::CambiaPasso(delta:)
      nuovo = (model.passo + delta).clamp(1, 100)
      model.with(passo: nuovo).registra("passo=#{nuovo}")
    in Msg::Ridimensiona(width:, height:)
      model.with(dimensione: [width, height])
    end
  end
end

# --- View --------------------------------------------------------------------

module View
  module_function

  def call(model, tui, frame, area)
    testata, corpo, piede = tui.split(
      area, direction: :vertical,
      constraints: [tui.fixed(3), tui.flex(1), tui.fixed(1)]
    )

    testata(model, tui, frame, testata)
    corpo(model, tui, frame, corpo)
    piede(tui, frame, piede)
  end

  def testata(model, tui, frame, area)
    frame.render_widget(
      tui.paragraph(
        text: tui.line(
          spans: [
            tui.span(content: model.contatore.to_s,
                     style: tui.style(fg: colore(model.contatore), modifiers: [:bold])),
            tui.span(content: "   passo ", style: tui.style(fg: :dark_gray)),
            tui.span(content: model.passo.to_s, style: tui.style(fg: :cyan))
          ],
          alignment: :center
        ),
        block: tui.block(title: " Contatore ", title_alignment: :center,
                         borders: [:all], border_type: :rounded)
      ),
      area
    )
  end

  def corpo(model, tui, frame, area)
    frame.render_widget(
      tui.list(
        items: model.storico.reverse,
        direction: :top_to_bottom,
        style: tui.style(fg: :dark_gray),
        block: tui.block(title: " Storico ", borders: [:all])
      ),
      area
    )
  end

  def piede(tui, frame, area)
    frame.render_widget(
      tui.paragraph(
        text: " ↑↓ ±passo   ←→ valore   r azzera   q esci",
        style: tui.style(fg: :dark_gray)
      ),
      area
    )
  end

  def colore(n)
    return :green if n.positive?
    return :red if n.negative?

    :white
  end
end

# --- Runtime -----------------------------------------------------------------

class App
  def run
    RatatuiRuby.run do |tui|
      model = AppModel.initial

      loop do
        tui.draw { |frame| View.call(model, tui, frame, frame.area) }

        msg = mappa(tui.poll_event)
        break if msg.is_a?(Msg::Esci)

        model = Update.call(msg, model)
      end
    end
  end

  # L'UNICO punto che conosce gli eventi del terminale.
  private def mappa(event)
    case event
    when RatatuiRuby::Event::Key
      case event.code
      when "q"     then Msg::Esci.new
      when "c"     then event.ctrl? ? Msg::Esci.new : Msg::Ignora.new
      when "right" then Msg::Incrementa.new
      when "left"  then Msg::Decrementa.new
      when "up"    then Msg::CambiaPasso.new(delta: 1)
      when "down"  then Msg::CambiaPasso.new(delta: -1)
      when "r"     then Msg::Azzera.new
      else Msg::Ignora.new
      end
    when RatatuiRuby::Event::Resize
      Msg::Ridimensiona.new(width: event.width, height: event.height)
    else
      Msg::Ignora.new
    end
  end
end

# --- Test della logica pura (nessun terminale coinvolto) ---------------------

def esegui_test
  m = AppModel.initial
  raise "contatore iniziale" unless m.contatore.zero?

  m = Update.call(Msg::Incrementa.new, m)
  raise "incrementa" unless m.contatore == 1

  m = Update.call(Msg::CambiaPasso.new(delta: 4), m)
  m = Update.call(Msg::Incrementa.new, m)
  raise "passo" unless m.contatore == 6

  m = Update.call(Msg::CambiaPasso.new(delta: -100), m)
  raise "clamp passo" unless m.passo == 1

  m = Update.call(Msg::Azzera.new, m)
  raise "azzera" unless m.contatore.zero?
  raise "storico" unless m.storico.last == "reset"

  originale = AppModel.initial
  Update.call(Msg::Incrementa.new, originale)
  raise "Update deve essere puro" unless originale.contatore.zero?

  puts "ok: tutti i test della logica passano"
end

if __FILE__ == $PROGRAM_NAME
  ARGV.include?("--test") ? esegui_test : App.new.run
end
