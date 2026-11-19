# Gotchas ad alto impatto

Digest prioritario. Scorrilo **prima** di scrivere o rivedere codice
ratatui_ruby: sono gli errori che si fanno anche conoscendo bene la libreria,
perché quasi nessuno di loro produce un'eccezione.

---

## 1. Il terminale non ripristinato rompe la shell dell'utente

`init_terminal` entra in raw mode e nello schermo alternativo. Se il processo
esce senza `restore_terminal`, l'utente si ritrova senza cursore, senza echo dei
tasti, e deve digitare `reset` alla cieca.

In 1.5.2 la libreria registra un `at_exit` e dei `trap` per `INT`/`TERM` che
chiamano `restore_terminal` se la sessione è ancora attiva, quindi un'eccezione
non gestita o un `exit` normale di solito non lasciano il terminale rotto. È
una rete di sicurezza, non un sostituto: `run` / `ensure` restano la forma
corretta (l'`at_exit` non copre `exit!` né i crash del processo).

```ruby
# ❌ nessun ensure: il ripristino dipende solo dall'at_exit della libreria
RatatuiRuby.init_terminal
loop { ... }
RatatuiRuby.restore_terminal

# ✅ run ha l'ensure dentro
RatatuiRuby.run { |tui| loop { ... } }

# ✅ oppure a mano, con ensure
RatatuiRuby.init_terminal
begin
  loop { ... }
ensure
  RatatuiRuby.restore_terminal
end
```

**Segnali:** l'utente riferisce "dopo il crash il terminale è impazzito".
**Verifica:** `init_terminal` senza un `ensure` che lo bilancia.

Segnali che **non** puoi coprire: `SIGKILL` (`kill -9`) non è intercettabile.
`SIGTERM` e `SIGINT` inviati da fuori sono gestiti dai `trap` della libreria
(ripristinano il terminale e chiamano `exit(128 + numero_segnale)`), quindi
l'`ensure` gira. Se installi un tuo `trap("INT")`/`trap("TERM")` sostituisci
quello della libreria e il ripristino diventa affar tuo.

---

## 2. `puts` durante la sessione corrompe lo schermo

In raw mode qualunque scrittura su `$stdout`/`$stderr` bypassa il buffer di
Ratatui: caratteri in posizioni casuali, sequenze ANSI spezzate, layout
distrutto. Vale per `puts`, `print`, `p`, `pp`, `warn`, e per qualunque gem
chiacchierone.

```ruby
# ❌
RatatuiRuby.run { |tui| puts "debug: #{model.inspect}" }

# ✅ log su file
require "logger"; require "tmpdir"
LOG = Logger.new(File.join(Dir.tmpdir, "app.log"))
RatatuiRuby.run { |tui| LOG.debug(model.inspect) }

# ✅ accumula e stampa dopo
msgs = []
RatatuiRuby.run { |tui| msgs << "successo qualcosa" }
msgs.each { |m| puts m }

# ✅ inghiotti l'output di terzi
RatatuiRuby.run { |tui| RatatuiRuby.guard_io { GemChiacchierone.call } }
```

Escape hatch consapevole (corrompe comunque il display, ma bypassa `guard_io`
— utile per output strutturato verso una pipeline): `Object::STDOUT.puts data`.

Le *warning della libreria stessa* (quelle sulle feature sperimentali e le
info di panic Rust) sono già gestite: vengono accodate e stampate dopo
`restore_terminal`.

---

## 3. Chiavi sconosciute ignorate in silenzio (Hash nudo)

Le factory `tui.*` passano per `CoerceableWidget.coerce_args`. Con kwargs
normali un typo solleva subito `ArgumentError: unknown keyword: :titel` (è il
`Data.new` del widget). Ma se passi un **Hash nudo** come primo argomento
posizionale, in modalità produzione `coerce_args` **scarta le chiavi non
riconosciute senza dire niente**: il typo non solleva nulla e la proprietà
semplicemente non ha effetto.

```ruby
tui.block(titel: "Log", borders: [:all])     # ArgumentError: unknown keyword: :titel
tui.block({ titel: "Log", borders: [:all] })  # nessun errore. nessun titolo.
tui.paragraph({ text: "x", allignment: :center })  # allineamento a sinistra, in silenzio
```

**Antidoto:** abilita la debug mode, che trasforma ogni chiave sconosciuta di
un Hash nudo in `ArgumentError: RatatuiRuby::Widgets::Block: unknown keys [:titel]`.
Senza gem `debug` usa `RatatuiRuby::Debug.enable!` (o `RatatuiRuby.debug_mode!`)
all'avvio dell'app.

`RR_DEBUG=1 ruby app.rb` abilita la stessa modalità, ma in 1.5.2 richiede la
gem `debug` (senza, `require "ratatui_ruby"` solleva `LoadError`) e ferma
l'app all'avvio in attesa di un debugger remoto (quest'ultimo punto: non
verificato su 1.5.2, letto dal sorgente `debug.rb`).

**Nota:** la coercizione DWIM scatta solo quando passi un Hash *nudo* come
primo argomento posizionale (`tui.table(config)`); con `**config` o kwargs
espliciti vale il comportamento normale di Ruby (chiavi sconosciute =
`ArgumentError`).

---

## 4. State object: precedenza e ciclo di vita

Due errori distinti, entrambi frequentissimi.

**4a — ricreare lo state ogni frame** azzera selezione e scroll:

```ruby
# ❌ dentro il loop
loop do
  tui.draw do |frame|
    state = RatatuiRuby::ListState.new(nil)     # riparte da zero ogni volta
    frame.render_stateful_widget(list, frame.area, state)
  end
end

# ✅ una volta, fuori
@list_state = RatatuiRuby::ListState.new(nil)
loop { tui.draw { |f| f.render_stateful_widget(list, f.area, @list_state) } }
```

In 1.5.2 `ListState.new`, `TableState.new` e `ScrollbarState.new` (e le
factory `tui.list_state`/`tui.table_state`) richiedono **un argomento**:
`ListState.new` senza argomenti solleva `ArgumentError (given 0, expected 1)`.
Passa `nil` (o l'indice iniziale; per `ScrollbarState` il content length).

**4b — impostare la selezione sul widget in modalità stateful.** Con
`render_stateful_widget` lo **state object è l'unica fonte di verità**:
`selected_index` (List), `selected_row`/`selected_column` (Table) e `offset`
del widget vengono **ignorati**.

```ruby
# ❌ mostra l'elemento 5 (quello dello state), non lo 0
frame.render_stateful_widget(tui.list(items:, selected_index: 0), area, state_con_5_selezionato)

# ✅
@state.select(0)
frame.render_stateful_widget(tui.list(items:), area, @state)
```

Se non ti serve leggere l'`offset` calcolato dal backend, usa
`render_widget` + `selected_index:` e salta del tutto gli state object.

---

## 5. `case ... in` sugli eventi senza `else`

`poll_event` ritorna anche `Event::Mouse`, `Event::Resize`, `Event::Paste`,
`Event::FocusGained`/`FocusLost` e — soprattutto — `Event::None` a ogni tick
senza input. Senza un ramo `else`, Ruby solleva `NoMatchingPatternError` quasi
subito.

```ruby
# ❌ crasha al primo tick a vuoto
case tui.poll_event
in { type: :key, code: "q" } then break
end

# ✅
case tui.poll_event
in { type: :key, code: "q" } then break
else nil
end
```

---

## 6. Ctrl+C non è `SIGINT`

In raw mode il terminale non genera il segnale: Ctrl+C arriva come normale
evento tastiera. Un `trap("INT")` non scatta mai e l'app diventa impossibile da
chiudere se non gestisci il tasto.

```ruby
# ✅ una delle due forme
break if event == :ctrl_c
# oppure
in { type: :key, code: "c", modifiers: ["ctrl"] } then break
```

---

## 7. Hit testing sfasato: manca l'offset o il bordo

L'indice cliccato non è `mouse_y - area.y`. Devi sottrarre le decorazioni
(bordo del `Block`, header della `Table`) e **sommare l'offset di scroll**, che
è calcolato dal backend e leggibile solo dopo il draw.

```ruby
# List dentro un Block con bordi
riga = (mouse_y - @list_area.y - 1) + @list_state.offset

# Table dentro un Block con bordi + header di 1 riga
riga = (mouse_y - @table_area.y - 1 - 1) + @table_state.offset
```

E salva i `Rect` durante il draw invece di ricalcolare la geometria
nell'handler: due copie della stessa matematica divergono sempre.

```ruby
tui.draw do |frame|
  @list_area, @table_area = tui.layout_split(frame.area, direction: :horizontal, constraints: [...])
  # ...
end
```

---

## 8. `draw` con albero *e* blocco

```ruby
# ❌ ArgumentError: Cannot provide both a tree and a block to draw
tui.draw(albero) { |frame| ... }
```

Scegli un'API per frame: **Frame API** (blocco, ti dà i `Rect` — necessaria per
il mouse) o **Tree API** (albero dichiarativo, con `Layout(children:)`,
`Overlay`, `Center`). Chiamare `draw` senza né albero né blocco è pure un
`ArgumentError`.

---

## 9. Thread + comandi shell in raw mode = deadlock

I sottoprocessi ereditano lo stato del terminale del padre. Git/SSH provano a
leggere credenziali da uno stdin in raw mode: bloccano per sempre o tornano
vuoti. Il comando funziona in sincrono e fallisce in un thread — sintomo
classico e disorientante.

```ruby
# ❌
Thread.new { @tags = `git ls-remote --tags origin` }

# ✅ processo separato + file + poll non bloccante
require "tmpdir"
CACHE = File.join(Dir.tmpdir, "tags.txt")
@pid = Process.spawn("git ls-remote --tags origin > #{CACHE}")
# ...più tardi, nel loop:
_pid, status = Process.waitpid2(@pid, Process::WNOHANG)
@tags = File.read(CACHE) if status
```

I thread vanno bene per calcolo puro in Ruby. Mai per shell/rete che tocca il
terminale.

---

## 10. Il `Frame` è valido solo dentro il blocco

`Frame` è un handle di I/O, non un dato: non è `Ractor.shareable?` e non
sopravvive al `draw`. Passarlo a metodi helper durante il disegno va bene;
salvarlo in una ivar per usarlo dopo, no.

Lo stesso vale per l'oggetto `TUI`: cachalo pure in `@tui` per comodità, ma non
metterlo dentro un Model immutabile o un messaggio destinato a un Ractor.

Sono invece frozen e `Ractor.shareable?` (verificato): `Event::*` prodotti da
`poll_event`, `Cell`, `Rect`. I widget sono `Data` frozen, ma frozen non
significa shareable: con i default `Ractor.shareable?` è `false` per
`Paragraph`, `Block`, `List`, `Table` (contengono `Style`/array non frozen),
`true` per es. `Gauge`. Se devi metterli in un Model immutabile condiviso con
un Ractor usa `Ractor.make_shareable(widget)`.

---

## 11. I widget non hanno setter

Sono `Data`. Per variarne uno usa `#with` o ricostruiscilo.

```ruby
# ❌ NoMethodError
para.text = "aggiornato"

# ✅
para = para.with(text: "aggiornato")
```

In immediate mode di solito non serve nemmeno: ricostruisci il widget da zero
a ogni frame partendo dallo stato applicativo.

---

## 12. `poll_event` e il consumo di CPU

| timeout | comportamento | quando |
|---|---|---|
| `0.016` (default) | attende fino a ~16ms, poi ritorna `Event::None` | app che animano o aggiornano su timer (~60fps) |
| `nil` | blocca finché non arriva un evento | app puramente reattive: zero CPU a riposo |
| `0.0` | ritorna subito | solo se hai un tuo throttling; altrimenti brucia una CPU |

Se l'app non deve ridisegnare senza input, `timeout: nil` è quasi sempre la
scelta giusta e non costa nulla.
