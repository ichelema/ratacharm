# frozen_string_literal: true

# Esempio minimo: il loop di base di una TUI ratatui_ruby.
#
# Mostra:
#   - RatatuiRuby.run (ripristino del terminale garantito)
#   - il ciclo immediate mode: draw → poll_event → ripeti
#   - un Paragraph dentro un Block
#   - pattern matching sugli eventi con l'else obbligatorio
#   - Ctrl+C gestito come evento tastiera (in raw mode NON è un segnale)
#
#   ruby hello_tui.rb

require "ratatui_ruby"

RatatuiRuby.run do |tui|
  contatore = 0

  loop do
    tui.draw do |frame|
      testo = tui.text_line(
        spans: [
          tui.span(content: "Ciao, Ratatui! Tasti premuti: "),
          tui.span(content: contatore.to_s, style: tui.style(fg: :green, modifiers: [:bold])),
          tui.span(content: "  —  premi "),
          tui.span(content: "q", style: tui.style(modifiers: [:bold, :underlined])),
          tui.span(content: " per uscire.")
        ],
        alignment: :center
      )

      frame.render_widget(
        tui.paragraph(
          text: testo,
          block: tui.block(
            title: " La mia TUI Ruby ",
            title_alignment: :center,
            borders: [:all],
            border_type: :rounded,
            border_style: tui.style(fg: :cyan)
          )
        ),
        frame.area
      )
    end

    case tui.poll_event
    in { type: :key, code: "q" } | { type: :key, code: "c", modifiers: ["ctrl"] }
      break
    in { type: :key }
      contatore += 1
    else
      nil # mouse, resize, focus, paste, none — l'else è obbligatorio
    end
  end
end
