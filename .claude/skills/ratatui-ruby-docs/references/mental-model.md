# Modello mentale, regole d'oro ed errori comuni

## Mental model

Come ragiona chi conosce bene ratatui_ruby:

- **Immediate mode, non retained.** Non esiste un albero persistente da mutare.
  A ogni frame ricostruisci i widget da zero a partire dal tuo stato Ruby. Un
  widget è un valore usa-e-getta, non un oggetto vivo con metodi setter.
- **I widget sono `Data` — immutabili e congelati.** `Paragraph`, `Block`,
  `List`… sono `class X < Data.define(...)`. Non hanno setter. Per "cambiarli"
  ne costruisci di nuovi (o usi `#with`, il metodo di `Data`). Sono congelati
  (`frozen?`), ma `Ractor.shareable?` è vero solo se lo sono anche tutti i
  membri (stringhe, array, `Style`): `Paragraph.new(text: "x")` risulta `false`,
  `Ractor.make_shareable(widget)` lo rende shareable.
- **Due API di disegno, una sola per volta.** *Frame API*:
  `draw { |frame| frame.render_widget(w, rect) }` — imperativa, ti dà i `Rect` e
  quindi l'hit testing del mouse. *Tree API*: `draw(albero)` — dichiarativa, con
  `Layout::Layout.new(children: [...])`, `Widgets::Overlay`, `Widgets::Center` che si annidano. Passare
  entrambi a `draw` solleva `ArgumentError`.
- **Il layout è calcolo puro, non un contenitore.** `Layout::Layout.split(area, direction:, constraints:, flex:)`
  (`constraints:` è obbligatorio; `RatatuiRuby::Layout.split` non esiste, da `tui`
  c'è l'alias `tui.split`) prende un `Rect` (o un Hash `x/y/width/height`) e
  ritorna un `Array<Rect>`. Non disegna niente. Perciò puoi
  chiamarlo anche fuori dal draw per capire dove hai cliccato.
- **Configurazione vs stato runtime.** Il widget è l'*input* immutabile. Per
  List/Table/Scrollbar lo *stato* (selezione, offset di scroll) vive in un
  oggetto mutabile separato (`ListState`, `TableState`, `ScrollbarState`) che
  passi a `render_stateful_widget`. Quando usi lo state object, **lui vince**:
  `selected_index`/`offset` del widget sono ignorati (per la Scrollbar
  `position`/`content_length`). Su 1.5.2 i costruttori richiedono un argomento:
  `ListState.new(nil)`, `TableState.new(nil)`, `ScrollbarState.new(content_length)`;
  senza argomenti sollevano `ArgumentError` (anche `tui.list_state`).
- **Il terminale è una risorsa da restituire.** `init_terminal` entra in raw
  mode e, con il viewport fullscreen (il default), nello schermo alternativo. Se
  il processo esce senza `restore_terminal`, la shell dell'utente resta rotta.
  La gem registra un hook `at_exit` che ripristina se la sessione è attiva, ma
  non copre `exit!` né SIGKILL. Da qui la regola: `RatatuiRuby.run` (che ha
  l'`ensure` dentro) oppure `begin/ensure` a mano.
- **In raw mode `puts` è veleno.** Qualunque scrittura su stdout/stderr durante
  la sessione corrompe lo schermo. Si logga su file, si accumula per dopo, o si
  incapsula nella UI.
- **Ctrl+C non è un segnale.** In raw mode arriva come evento tastiera
  (`code: "c", modifiers: ["ctrl"]`). Se non lo gestisci, l'app non si chiude.
- **`tui` è zucchero, non un oggetto di scena.** L'oggetto `TUI` yieldato da
  `run` è solo un insieme di factory (`tui.paragraph` == `Widgets::Paragraph.new`)
  più alias dei metodi di modulo. Non tiene stato applicativo e non è
  Ractor-shareable.


## Regole d'oro

1. **Il terminale va sempre ripristinato.** Usa `RatatuiRuby.run`; se gestisci a
   mano, `init_terminal` deve stare fuori da un `begin` il cui `ensure` chiama
   `restore_terminal`. Senza, un'eccezione lascia la shell dell'utente in raw
   mode (si recupera solo con `reset`). Su 1.5.2 un'eccezione non gestita è
   coperta anche dall'hook `at_exit` della gem, ma `exit!` e SIGKILL no.
2. **Mai `puts`/`warn`/`p`/`print` dentro la sessione TUI.** Logga su file con
   `Logger`, accumula in un array e stampa dopo il `run`, o mostra il messaggio
   nella UI stessa. Per il codice di terzi usa `RatatuiRuby.guard_io { }`.
3. **Gestisci Ctrl+C come evento tastiera.** In raw mode non arriva `SIGINT`:
   `in { type: :key, code: "c", modifiers: ["ctrl"] }` oppure
   `event == :ctrl_c`. Non usare `trap("INT")`: la gem installa già i propri
   `trap` per INT e TERM (ripristinano il terminale ed escono con 128+segnale,
   utili per `kill -INT` dall'esterno) e sovrascriverli perde quel ripristino.
4. **Nel `case ... in` sugli eventi metti sempre l'`else`.** Arrivano anche
   mouse, resize, paste, focus, sync e `Event::None` (timeout senza input;
   non è il simbolo `:none`); senza `else` Ruby solleva
   `NoMatchingPatternError` al primo evento non previsto.
5. **Gli State object si creano una volta sola, fuori dal render loop.** Se li
   ricrei a ogni frame perdi selezione e scroll. E ricorda la precedenza: con
   `render_stateful_widget` lo state batte `selected_index`/`selected_row`/`offset`
   del widget, che vengono ignorati.
6. **`Layout.split` non disegna: calcola.** Salva i `Rect` che ti servono per
   l'hit testing (`@sidebar = sidebar_area`) invece di ricalcolare la geometria
   nell'handler del mouse — la duplicazione è la fonte n.1 di click sfasati.
7. **Le chiavi sconosciute nella forma Hash sono ignorate in produzione.**
   `tui.block(titel: "x")` (kwargs) solleva sempre `ArgumentError: unknown
   keyword`, ma `tui.block({titel: "x"})` o `tui.table(config_hash)` (Hash
   posizionale) scartano la chiave in silenzio e il titolo sparisce. Sviluppa
   con il debug mode (`RatatuiRuby.debug_mode!`) per far diventare
   `ArgumentError` ogni chiave non riconosciuta. `RR_DEBUG=1` fa lo stesso ma
   richiede la gem `debug` (senza, `LoadError` all'avvio) e ferma il programma
   al caricamento in attesa di un debugger remoto (non verificato su 1.5.2).
8. **I widget sono immutabili.** Nessun setter: costruisci un nuovo valore, o
   usa `widget.with(text: "nuovo")` (metodo di `Data`). Mutare non è
   un'opzione — e non serve, perché ridisegni tutto ogni frame.
9. **Nel click-to-row somma sempre l'`offset` dello state e sottrai le
   decorazioni.** `indice = (mouse_y - area.y - bordo - header) + state.offset`.
   L'`offset` va **letto dopo il draw**, perché lo calcola il backend.
10. **Un solo `draw` per frame, e il `Frame` vive solo dentro il blocco.** Non
    salvarlo in una ivar da riusare dopo: è un handle di I/O, non un dato
    (usarlo fuori dal blocco solleva `RatatuiRuby::Error::Safety`, un `draw`
    annidato `Error::Invariant`).
11. **Niente thread per i comandi shell in raw mode.** I sottoprocessi ereditano
    lo stato del terminale e restano appesi (non verificato su 1.5.2:
    `poll_event` rilascia il GVL, quindi la gem di per sé non affama i thread).
    Usa `Process.spawn` + file temporaneo + `Process.waitpid2(pid, Process::WNOHANG)`.
12. **`poll_event(timeout:)` decide il consumo di CPU.** Il default `0.016`
    (~60fps) va bene per app che animano; `timeout: nil` blocca finché non
    arriva input (ideale per app puramente reattive); `0.0` è non bloccante e
    brucia CPU se non lo abbini a uno sleep tuo.

## Errori comuni

- **La shell resta rotta dopo un crash.** Manca l'`ensure` (l'`at_exit` della
  gem copre l'eccezione non gestita, non `exit!` né SIGKILL).
  ```ruby
  # ❌ RatatuiRuby.init_terminal; loop { ... }; RatatuiRuby.restore_terminal
  # ✅ RatatuiRuby.run { |tui| loop { ... } }
  ```

- **Lo schermo si riempie di caratteri sparsi.** Qualcosa scrive su stdout.
  ```ruby
  # ❌ RatatuiRuby.run { |tui| puts "debug: #{state}" }
  # ✅ LOG = Logger.new(File.join(Dir.tmpdir, "app.log")); LOG.debug(state.inspect)
  ```

- **`NoMatchingPatternError` al primo movimento del mouse.**
  ```ruby
  # ❌ case tui.poll_event
  #    in { type: :key, code: "q" } then break
  #    end
  # ✅ ...aggiungi `else nil` prima di `end`
  ```

- **La selezione della lista torna sempre a zero.** State ricreato ogni frame.
  ```ruby
  # ❌ loop { state = RatatuiRuby::ListState.new(nil); frame.render_stateful_widget(l, a, state) }
  # ✅ @state = RatatuiRuby::ListState.new(nil)  # fuori dal loop; senza argomento è ArgumentError
  ```

- **`selected_index` ignorato.** Stai usando la modalità stateful.
  ```ruby
  # ❌ frame.render_stateful_widget(tui.list(items:, selected_index: 3), area, @state)
  # ✅ @state.select(3); frame.render_stateful_widget(tui.list(items:), area, @state)
  ```

- **Il titolo del blocco non compare.** Typo silenziato in produzione, solo
  con la forma Hash (con i kwargs è `ArgumentError`).
  ```ruby
  # ❌ tui.block({titel: "Log", borders: [:all]})   # nessun errore, nessun titolo
  # ✅ tui.block(title: "Log", borders: [:all])     # e sviluppa con RatatuiRuby.debug_mode!
  ```

- **Il click seleziona la riga sbagliata.** Manca l'`offset` o il bordo.
  ```ruby
  # ❌ riga = mouse_y - area.y
  # ✅ riga = (mouse_y - area.y - 1) + @state.offset   # -1 = bordo superiore
  ```

- **Ctrl+C non chiude l'app.** In raw mode non è un segnale.
  ```ruby
  # ❌ trap("INT") { exit }
  # ✅ break if event == :ctrl_c
  ```

- **`draw` solleva `ArgumentError`.** Hai passato albero *e* blocco.
  ```ruby
  # ❌ tui.draw(albero) { |frame| ... }
  # ✅ tui.draw(albero)   oppure   tui.draw { |frame| ... }
  ```

- **Il comando git nel thread ritorna stringa vuota.** Raw mode + sottoprocesso
  (non verificato su 1.5.2).
  ```ruby
  # ❌ Thread.new { @tags = `git ls-remote --tags origin` }
  # ✅ @pid = Process.spawn("git ls-remote --tags origin > #{CACHE}")
  #    _pid, status = Process.waitpid2(@pid, Process::WNOHANG)
  ```

- **`Widget.new` con un Hash fallisce o ignora la config.** Le factory `tui.*`
  fanno coercizione DWIM, i costruttori no: se ci sono kwargs obbligatori
  (`Paragraph`) è `ArgumentError`, altrimenti (`Table`, `Block`, `List`) l'Hash
  finisce in silenzio nel primo membro (`header`, `title`, `items`).
  ```ruby
  # ❌ RatatuiRuby::Widgets::Table.new(config_hash)
  # ✅ tui.table(config_hash)   oppure   RatatuiRuby::Widgets::Table.new(**config_hash)
  ```
