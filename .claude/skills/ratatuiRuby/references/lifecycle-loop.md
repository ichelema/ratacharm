# Ciclo di vita e main loop

Come si apre, si guida e si chiude una sessione TUI.

## Le tre forme del ciclo di vita

### 1. `RatatuiRuby.run` — la forma standard

```ruby
RatatuiRuby.run do |tui|
  loop do
    tui.draw { |frame| ... }
    break if tui.poll_event == "q"
  end
end
# qui il terminale è già ripristinato
```

Firma completa:

```ruby
RatatuiRuby.run(focus_events: true, bracketed_paste: true, viewport: nil, height: nil) { |tui| ... }
```

| Parametro | Default | Significato |
|---|---|---|
| `focus_events` | `true` | abilita `Event::FocusGained`/`FocusLost` |
| `bracketed_paste` | `true` | abilita `Event::Paste` (incolla come singolo evento) |
| `viewport` | `nil` (= `:fullscreen`) | `:fullscreen` (schermo alternativo) o `:inline` |
| `height` | `nil` (= 8 se inline) | righe del viewport inline |

`run` fa `init_terminal`, yielda un `TUI` nuovo, e chiama `restore_terminal` in
un `ensure` — quindi il ripristino è garantito anche su eccezione.

Solleva `Error::Invariant` se è attiva la modalità headless.

### 2. Gestione manuale

Serve quando l'inizializzazione non coincide con un blocco (es. framework,
oggetti long-lived).

```ruby
RatatuiRuby.init_terminal
begin
  loop do
    RatatuiRuby.draw { |frame| ... }
    break if RatatuiRuby.poll_event == :ctrl_c
  end
ensure
  RatatuiRuby.restore_terminal
end
```

`RatatuiRuby.terminal_active?` dice se la sessione è aperta.

### 3. Modalità headless (CLI/batch senza TUI)

```ruby
if ARGV.include?("--no-tui")
  RatatuiRuby.headless!      # guard_io diventa un no-op silenzioso
  processa_in_batch
else
  RatatuiRuby.run { |tui| ... }
end
```

In headless, `run` e `init_terminal` **sollevano** un errore: è una guardia
esplicita contro l'apertura accidentale della TUI in una pipeline.

---

## L'oggetto `TUI`

`run` yielda un `RatatuiRuby::TUI`. Non tiene stato applicativo: è un
aggregato di factory + alias.

```ruby
tui.paragraph(...)  # == RatatuiRuby::Widgets::Paragraph.new(...)
tui.style(...)      # == RatatuiRuby::Style::Style.new(...)
tui.draw { ... }    # == RatatuiRuby.draw { ... }
tui.poll_event      # == RatatuiRuby.poll_event
```

Cachalo in una ivar se ti serve nei metodi privati:

```ruby
def run
  RatatuiRuby.run do |tui|
    @tui = tui
    loop { render; break if handle_input == :quit }
  end
end
```

Non è Ractor-shareable: non metterlo dentro Model o messaggi.

---

## Le due API di disegno

### Frame API (imperativa)

```ruby
tui.draw do |frame|
  frame.area                                   # Rect dell'intera area disegnabile
  frame.render_widget(widget, rect)            # disegna
  frame.render_stateful_widget(widget, rect, state)
  frame.set_cursor_position(x, y)              # cursore lampeggiante visibile
end
```

Nulla appare finché il blocco non termina: niente flicker.

Quando ti serve: layout dinamici, hit testing del mouse (ti servono i `Rect`),
composizione algoritmica.

### Tree API (dichiarativa)

```ruby
RatatuiRuby.draw(
  RatatuiRuby::Layout::Layout.new(
    direction: :vertical,
    constraints: [RatatuiRuby::Layout::Constraint.length(3), RatatuiRuby::Layout::Constraint.fill(1)],
    children: [header, body]
  )
)
```

`children[i]` viene renderizzato nell'area calcolata da `constraints[i]`.
Si annida con `Overlay(layers:)`, `Center(child:)`, `Block(children:)`.

Quando ti serve: UI statiche o quasi, modali centrate, codice che legge come
una struttura. (usa `rrdoc.sh RatatuiRuby::Widgets::Overlay`)

**Vincolo:** `draw` accetta un albero **oppure** un blocco, mai entrambi
(`ArgumentError`), e mai nessuno dei due.

---

## `poll_event`

```ruby
RatatuiRuby.poll_event(timeout: 0.016)   # default ~60fps
RatatuiRuby.poll_event(timeout: nil)     # bloccante: attende un evento
RatatuiRuby.poll_event(timeout: 0.0)     # non bloccante
```

Ritorna sempre un oggetto: `Event::None` quando scade il timeout senza input.
`timeout` negativo → `ArgumentError`.

Dettagli sugli eventi: (usa `rrdoc.sh RatatuiRuby::Event`).

---

## Output sicuro: `guard_io`

```ruby
RatatuiRuby.guard_io do
  GemChiacchierone.fai_qualcosa    # puts/warn interni vengono inghiottiti
end
```

Bypass consapevole (raggiunge la destinazione, ma corrompe il display):

```ruby
RatatuiRuby.guard_io do
  Object::STDOUT.puts "output strutturato per il tool a valle"
end
```

In modalità headless `guard_io` è un no-op: l'output scorre normalmente.

Alternative complete: (usa `rrdoc.sh RatatuiRuby.guard_io`).

---

## Viewport inline

Invece dello schermo alternativo, la TUI occupa N righe in fondo al terminale e
lascia visibile lo scrollback della CLI.

```ruby
RatatuiRuby.run(viewport: :inline, height: 8) do |tui|
  ...
end
```

Oppure con l'oggetto esplicito:

```ruby
vp = RatatuiRuby::Terminal::Viewport.inline(8)   # .fullscreen per l'altro caso
RatatuiRuby.run(viewport: vp) { |tui| ... }
vp.inline?      # => true
vp.type         # => :inline
vp.height       # => 8
```

### `insert_before` — scrivere nello scrollback

Solo in viewport inline. Inserisce contenuto **sopra** il viewport, nella
storia del terminale, senza disturbare la TUI viva.

```ruby
RatatuiRuby.insert_before(2, tui.paragraph(text: "✓ Deploy completato"))

# o con blocco che ritorna il widget
RatatuiRuby.insert_before(1) { tui.paragraph(text: log_line) }
```

Solleva `Error::Invariant` se il viewport non è inline.

Utile per: log progressivi, output di comandi, messaggi di stato che devono
restare consultabili dopo la chiusura della TUI.

### Aree

```ruby
RatatuiRuby.terminal_area   # Rect dell'intero terminale (alias: terminal_size, get_terminal_size)
RatatuiRuby.viewport_area   # Rect del solo viewport (alias: viewport_size, get_viewport_area)
```

In fullscreen coincidono; in inline no.

---

## Uscire temporaneamente dalla TUI

Pattern "lazygit": aprire `$EDITOR`, poi tornare.

```ruby
RatatuiRuby.run do |tui|
  # ...

  if apri_editor?
    RatatuiRuby.restore_terminal          # torna al terminale normale
    system(ENV.fetch("EDITOR", "vi"), file)
    puts "Premi Invio per tornare alla TUI..."
    gets
    RatatuiRuby.init_terminal             # rientra
  end

  # ...
end
```

Il `restore_terminal` finale di `run` resta comunque valido.

---

## Cursore

Dentro il draw (Frame API):

```ruby
frame.set_cursor_position(x, y)
```

Fuori dal draw:

```ruby
RatatuiRuby.cursor_position = 10, 5
RatatuiRuby.cursor_position = RatatuiRuby::Layout::Position.new(x: 10, y: 5)
pos = RatatuiRuby.cursor_position   # => Layout::Position, ma solo nel terminale di test
```

Il setter dentro un `draw` solleva `Error::Invariant`. Il getter funziona solo
nel terminale di test: su un terminale reale (Crossterm) `get_cursor_position`
ritorna `nil` e `cursor_position` solleva `TypeError` (`can't convert nil into
Integer`). Non usarlo per leggere la posizione del cursore in produzione. Che il
cursore spostato con il setter fuori dal draw resti visibile dopo un `draw`
successivo non è verificato su 1.5.2: per un cursore visibile usa
`frame.set_cursor_position` dentro il draw.

Il widget `Cursor` funziona solo se lo renderizzi in un blocco frame, con
coordinate relative all'area:

```ruby
tui.draw do |frame|
  frame.render_widget(tui.cursor(x: 7 + name.length, y: 1), frame.area)
end
```

Con la Tree API (`RatatuiRuby.draw(albero)`, anche annidato in `Overlay`) il
`Cursor` è un no-op in 1.5.2: non sposta il cursore.

Senza cursore visibile, un campo di input non comunica il focus.

---

## Ispezione del buffer

```ruby
RatatuiRuby.get_cell_at(x, y)   # => Buffer::Cell (symbol, fg, bg, underline_color, modifiers) — utile nei test
RatatuiRuby.frame_count         # numero di frame disegnati
```

`get_cell_at` funziona solo sul terminale di test (`init_test_terminal`): su un
terminale reale solleva `Error::Terminal`. `frame_count` solleva `Error::Invariant`
se il terminale non è inizializzato.

---

## Scheletro completo di riferimento

```ruby
require "ratatui_ruby"
require "logger"
require "tmpdir"

class App
  LOG = Logger.new(File.join(Dir.tmpdir, "app.log"))

  def initialize
    @items = %w[Alpha Beta Gamma]
    @state = RatatuiRuby::ListState.new(0)   # fuori dal loop; l'argomento (selezione iniziale) è obbligatorio, nil = nessuna
  end

  def run
    RatatuiRuby.run do |tui|
      @tui = tui
      loop do
        render
        break if handle_input == :quit
      end
    end
  end

  private def render
    @tui.draw do |frame|
      body, footer = @tui.split(frame.area, direction: :vertical,
                                constraints: [@tui.flex(1), @tui.fixed(1)])
      @body_area = body                                   # salvato per l'hit testing

      list = @tui.list(items: @items,
                       block: @tui.block(title: " Voci ", borders: [:all]),
                       highlight_style: @tui.style(bg: :blue, modifiers: [:bold]))
      frame.render_stateful_widget(list, body, @state)
      frame.render_widget(@tui.paragraph(text: "q: esci  ↑↓: naviga"), footer)
    end
  end

  private def handle_input
    case @tui.poll_event
    in { type: :key, code: "q" } | { type: :key, code: "c", modifiers: ["ctrl"] }
      :quit
    in { type: :key, code: "down" }  then @state.select_next
    in { type: :key, code: "up" }    then @state.select_previous
    in { type: :mouse, kind: "down", x:, y: }
      riga = (y - @body_area.y - 1) + @state.offset
      @state.select(riga) if riga.between?(0, @items.size - 1)
    else
      nil
    end
  end
end

App.new.run if __FILE__ == $PROGRAM_NAME
```
