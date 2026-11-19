# Architettura applicativa

Uno script lineare va benissimo per una TUI piccola. Oltre le ~200 righe serve
struttura. Due architetture di riferimento, più le regole su async, thread e
debugging.

---

## Quando strutturare

| Dimensione | Forma consigliata |
|---|---|
| < 100 righe, un pannello | script lineare dentro `RatatuiRuby.run` |
| una classe, stato in ivar | classe con `run` / `render` / `handle_input` (vedi [lifecycle-loop.md](lifecycle-loop.md)) |
| stato complesso, molte transizioni | **Model-View-Update** |
| interattività ricca, mouse, pannelli riusabili | **Component-based** |

Non anticipare: partire dalla classe singola e promuovere a MVU quando lo stato
diventa difficile da seguire è la strada normale.

---

## Model-View-Update (MVU)

Flusso di dati unidirezionale ispirato a The Elm Architecture. Quattro pezzi:

- **Model** — un `Data` immutabile con **tutto** lo stato dell'applicazione.
- **Msg** — value object semantici che disaccoppiano gli eventi grezzi dalla
  logica di business.
- **Update** — funzione **pura**: `Update.call(msg, model) -> Model`. Nessun
  I/O, nessuna mutazione, nessun disegno.
- **View** — rendering puro che riceve il Model immutabile.

Struttura di file tipica:

```
app.rb                  # runtime MVU: draw → poll → map → update
model/app_model.rb      # il Model
model/msg.rb            # i tipi di messaggio
update.rb               # la funzione pura
view/app_view.rb        # la view radice
view/log_view.rb        # sotto-view
```

### Il Model

```ruby
class AppModel < Data.define(:selezione, :voci, :filtro, :dimensione_finestra, :focus)
  def self.initial
    new(selezione: 0, voci: [], filtro: "", dimensione_finestra: [80, 24], focus: true)
  end
end
```

`Data#with` produce il modello successivo senza mutare:

```ruby
model.with(selezione: model.selezione + 1)
```

### I messaggi

```ruby
module Msg
  Input       = Data.define(:event)
  Resize      = Data.define(:width, :height, :previous_size)
  Focus       = Data.define(:gained)
  NoneEvent   = Data.define
  Quit        = Data.define
end
```

Il valore dei `Msg` è il disaccoppiamento: `Update` ragiona su
`Msg::AvantiSelezione`, non su `code == "down"`. Cambiare i tasti non tocca la
logica.

### La funzione `Update`

```ruby
module Update
  extend self

  def call(msg, model)
    case msg
    in Msg::Quit                 then model
    in Msg::NoneEvent            then model
    in Msg::Focus(gained:)       then model.with(focus: gained)
    in Msg::Resize(width:, height:, previous_size: _)
      model.with(dimensione_finestra: [width, height])
    in Msg::Input(event:)        then gestisci_input(event, model)
    end
  end

  private def gestisci_input(event, model)
    case event.code
    when "down" then model.with(selezione: [model.selezione + 1, model.voci.size - 1].min)
    when "up"   then model.with(selezione: [model.selezione - 1, 0].max)
    else model
    end
  end
end
```

Pura ⇒ testabile senza terminale:

```ruby
def test_giu
  m = Update.call(Msg::Input.new(event: RatatuiRuby::Event::Key.new(code: "down")), AppModel.initial)
  assert_equal 1, m.selezione
end
```

### Il runtime

```ruby
class App
  def run
    RatatuiRuby.run do |tui|
      model = AppModel.initial

      loop do
        tui.draw { |frame| View::App.new.call(model, tui, frame, frame.area) }

        msg = mappa_evento(tui.poll_event, model)
        break if msg.is_a?(Msg::Quit)

        model = Update.call(msg, model)
      end
    end
  end

  private def mappa_evento(event, model)
    case event
    when RatatuiRuby::Event::Key
      return Msg::Quit.new if event.code == "q"
      return Msg::Quit.new if event.code == "c" && event.modifiers.include?("ctrl")
      Msg::Input.new(event:)
    when RatatuiRuby::Event::Resize
      Msg::Resize.new(width: event.width, height: event.height, previous_size: model.dimensione_finestra)
    when RatatuiRuby::Event::FocusGained then Msg::Focus.new(gained: true)
    when RatatuiRuby::Event::FocusLost   then Msg::Focus.new(gained: false)
    when RatatuiRuby::Event::None        then Msg::NoneEvent.new
    else Msg::Input.new(event:)
    end
  end
end
```

**Punto chiave:** `mappa_evento` è l'unico posto che conosce gli eventi del
terminale. `Update` e le view non ne sanno nulla.

### Le view

Ogni view è un oggetto (o modulo) con `call(model, tui, frame, area)`:

```ruby
module View
  class App
    def call(model, tui, frame, area)
      header, body, footer = tui.split(area, direction: :vertical,
        constraints: [tui.fixed(1), tui.flex(1), tui.fixed(1)])

      Header.new.call(model, tui, frame, header)
      Body.new.call(model, tui, frame, body)
      Footer.new.call(model, tui, frame, footer)
    end
  end
end
```

Le view ricevono il Model immutabile e non lo modificano mai.

**Usa MVU quando:** lo stato ha molte transizioni interconnesse, vuoi
undo/redo, o vuoi testare la logica senza terminale.

Riferimento nel repo upstream (non incluso nel gem): `examples/app_all_events/`.

---

## Component-based

Risponde a un problema diverso: interattività ricca, mouse, pannelli riusabili
con stato proprio.

### Il contratto

Ogni componente implementa:

```ruby
def render(tui, frame, area)   # disegna E memorizza la propria area
def handle_event(event)        # => Symbol semantico o nil
def tick                       # opzionale: aggiornamenti a tempo
```

### Hit testing incapsulato

Ogni componente **si ricorda la propria area** durante il render e la usa nel
proprio handler. Nessuno all'esterno deve conoscere la sua geometria.

```ruby
class Palette
  def render(tui, frame, area)
    @area = area                                   # ← memorizza
    frame.render_widget(costruisci(tui), area)
  end

  def handle_event(event)
    return nil unless event.mouse? && event.down?
    return nil unless @area&.contains?(event.x, event.y)

    seleziona(event.x - @area.x, event.y - @area.y)
    :consumed
  end
end
```

### Segnali simbolici

`handle_event` ritorna un `Symbol` semantico invece di un booleano:
`:consumed`, `:submitted`, `:cancelled`, `:copy_requested`, `nil`. Il
contenitore decide cosa farne.

### Il contenitore (Mediator + Chain of Responsibility)

```ruby
class MainContainer
  def initialize(tui)
    @input = Input.new
    @palette = Palette.new
    @dialogo = CopyDialog.new
  end

  def render(tui, frame, area)
    sinistra, destra = tui.split(area, direction: :horizontal,
                                 constraints: [tui.percent(40), tui.percent(60)])
    @input.render(tui, frame, sinistra)
    @palette.render(tui, frame, destra)
    @dialogo.render(tui, frame, area) if @dialogo.aperto?   # per ultimo: sta sopra
  end

  def handle_event(event)
    # dal più in alto al più in basso: il modale intercetta per primo
    return :consumed if @dialogo.aperto? && @dialogo.handle_event(event)

    case @input.handle_event(event)
    when :submitted then @palette.aggiorna(@input.valore); return :consumed
    when :consumed  then return :consumed
    end

    @palette.handle_event(event)
  end
end
```

Il contenitore è l'unico che conosce i figli e coordina gli effetti
incrociati. I componenti restano disaccoppiati.

**Usa il pattern component quando:** l'app ha molti pannelli interattivi,
click e drag, o pezzi di UI riusabili in più schermate.

Riferimento nel repo upstream (non incluso nel gem): `examples/app_color_picker/`.

---

## Async: cosa funziona e cosa no

In raw mode i sottoprocessi ereditano lo stato del terminale del padre.
Git/SSH e simili provano a leggere credenziali da uno stdin in raw mode e
restano appesi (o tornano vuoti). Il comando **funziona in sincrono e fallisce
in un thread**: sintomo classico e disorientante.

| Approccio | Caso d'uso | Sicuro in raw mode? |
|---|---|---|
| Sincrono prima della TUI | controlli veloci (<100ms) | ✅ |
| `Process.spawn` + file | comandi shell, rete | ✅ |
| `Thread` | calcolo puro in Ruby | ✅ |
| `Thread` + shell | comandi shell | ❌ |
| Ractor | calcolo parallelo | ⚠️ nessuno stato mutabile condiviso; problemi di I/O restano |

(non verificato su 1.5.2: la tabella e il paragrafo sopra vengono dalla guida
upstream `concepts/async`; il comportamento in raw mode richiede un terminale
reale.)

### Ricetta: `Process.spawn` + polling non bloccante

```ruby
require "tmpdir"

class ControlloAsincrono
  CACHE = File.join(Dir.tmpdir, "risultato.txt")

  def initialize
    @in_corso = true
    @risultato = nil
    @pid = Process.spawn("comando-lento > #{CACHE}")   # ritorna subito
  end

  def in_corso?
    return false unless @in_corso

    _pid, status = Process.waitpid2(@pid, Process::WNOHANG)   # non blocca
    if status
      @risultato = File.read(CACHE).strip
      @in_corso = false
    end
    @in_corso
  end

  attr_reader :risultato
end
```

Nel loop: chiama `in_corso?` a ogni frame e mostra "Caricamento…" finché è
`true`. La TUI parte istantaneamente e si aggiorna quando il risultato arriva.

`GIT_TERMINAL_PROMPT=0` evita che git chieda credenziali: fallisce subito
invece di bloccarsi. Non risolve il problema dei thread, lo rende solo meno
letale.

---

## Thread e Ractor safety

**Deeply frozen, `Ractor.shareable?`** — puoi metterli in Model immutabili e
messaggi:

| Oggetto | Origine |
|---|---|
| `Event::*` | `poll_event` |
| `Cell` | `get_cell_at` |
| `Rect` | `Layout.split`, `Frame#area` |

Un `Event::Key.new(...)` costruito a mano (per esempio nei test) **non** è
shareable: lo sono gli eventi restituiti da `poll_event`. Anche i widget
(`Data`) restituiti dalle factory sono congelati solo in superficie e
`Ractor.shareable?` dà `false` (contengono `String`, `Style` o `Array` non
congelati): servono `Ractor.make_shareable` o argomenti già congelati in
profondità prima di passarli a un altro Ractor.

**Handle di I/O, NON shareable:**

| Oggetto | Uso valido |
|---|---|
| `TUI` | cachalo in `@tui` durante il run loop. Mai in un Model. |
| `Frame` | passalo agli helper durante il draw. Invalido dopo il blocco. |

```ruby
# ✅
RatatuiRuby.run { |tui| @tui = tui; loop { render; input } }

# ❌ non funzionerà con i Ractor
Model = Data.define(:tui, :contatore)
```

---

## Debugging

### Il problema di base

Non puoi fare `puts`. Le opzioni:

1. **`Logger` su file** — la soluzione standard.
2. **Accumulare** e stampare dopo il `run`.
3. **Mostrare nella UI** — un pannello di debug attivabile con un tasto.
4. **`Object::STDERR.puts`** — escape hatch: raggiunge la destinazione, ma
   corrompe il display. Solo per emergenze.

```ruby
require "logger"; require "tmpdir"
LOG = Logger.new(File.join(Dir.tmpdir, "mia_app.log"))
LOG.level = Logger::DEBUG
# in un altro terminale: tail -f /tmp/mia_app.log
```

### Variabili d'ambiente

```bash
RR_DEBUG=1 ruby app.rb        # debug completo: backtrace Rust + debugging remoto (si ferma all'avvio)
RUST_BACKTRACE=1 ruby app.rb  # solo backtrace Rust, e solo per i panic
```

`RR_DEBUG=1` richiede il gem `debug` (senza, `require "ratatui_ruby"` solleva
`LoadError`), carica `debug/open`, **si ferma all'avvio** in attesa di un
debugger (`rdbg --attach` da un altro terminale) e apre un socket UNIX:
non usarlo in produzione. Con `RatatuiRuby.debug_mode!` (o
`RatatuiRuby::Debug.enable!`) il debugging remoto parte invece senza fermare
l'app (`debug/open_nonstop`). Le eccezioni Ruby (es. `TypeError`) mostrano
sempre il backtrace Ruby, con o senza questi flag.

I kwargs sconosciuti passati alle factory (`tui.paragraph(text: "x", typo: 1)`)
sollevano `ArgumentError` **sempre**, anche senza debug mode. La debug mode
cambia solo il caso della Hash nuda (`tui.table({ typo: 1 })`): senza debug
le chiavi sconosciute vengono scartate in silenzio, con debug mode sollevano
`ArgumentError`.

Programmaticamente: `RatatuiRuby::Debug.enable!`,
`RatatuiRuby::Debug.enable_rust_backtrace!`, `RatatuiRuby::Debug.enabled?`.

### Pannello di debug nella UI

```ruby
if @debug
  frame.render_widget(
    @tui.paragraph(
      text: [@tui.line(spans: [@tui.span(content: "sel=#{@state.selected} off=#{@state.offset}")]),
             @tui.line(spans: [@tui.span(content: "area=#{@area.inspect}")])],
      block: @tui.block(title: " debug ", borders: [:all],
                        border_style: @tui.style(fg: :magenta))
    ),
    frame.area.centered(@tui.percent(60), @tui.percent(30))
  )
end

# toggle
in { type: :key, code: "d", modifiers: ["ctrl"] } then @debug = !@debug
```

Riferimento nel repo upstream (non incluso nel gem): `examples/app_debugging_showcase/`.

---

## Checklist per un'app pronta

- [ ] `RatatuiRuby.run` (o `ensure` esplicito) — il terminale si ripristina sempre (tranne con SIGKILL)
- [ ] Ctrl+C gestito come evento tastiera
- [ ] `else` in ogni `case ... in` sugli eventi
- [ ] Nessun `puts`/`warn`; `Logger` su file per il debug
- [ ] `guard_io` attorno alle chiamate a gem chiacchieroni
- [ ] State object creati fuori dal loop
- [ ] `Rect` salvati durante il draw per l'hit testing
- [ ] Comandi shell via `Process.spawn`, non in thread
- [ ] Debug mode (`RR_DEBUG=1` o `RatatuiRuby.debug_mode!`) solo in sviluppo, mai in produzione
- [ ] Nessuno sfondo scuro codificato: rispetta il tema dell'utente
- [ ] Informazione mai affidata al solo colore (simboli o testo di supporto)
- [ ] Snapshot per le schermate principali, test puri per la logica
