# Bug

Stato: `aperto`, `corretto` (nel repo dal commit del 2026-10-25), `limite` (noto e
documentato). "e2e" = riprodotto con il runtime reale sul terminale di test. I percorsi
`scratchpad/...` erano nello scratchpad della sessione `b5d4f5ed` e possono non esistere più.

## Fondamenta (corrette da me nella copia di lavoro)

| ID | Bug | File | Stato |
|---|---|---|---|
| ENV-1 | `Gemfile` con path Windows assoluto: `bundle install` fallisce su Linux | `Gemfile` | corretto (nel repo) |
| ENV-2 | `exe/ratacharm` tracciato come `100644`: non eseguibile in un clone Linux | `exe/ratacharm` | corretto (bf1967b: modo `100755`) |
| ENV-3 | In un worktree sotto `.claude/worktrees/<nome>` il `Gemfile` non trova il fork di charming (`../../Fork/…` punta dentro `.claude`) e Bundler usa in silenzio charming 0.4.0 di rubygems: la suite di una PR gira su un Charming diverso da `master` | `Gemfile` | corretto (bc0c707, 2026-12-07, senza issue: `root` toglie `/.claude/worktrees/<nome>` da `__dir__` e i percorsi del fork partono da lì. Provato in un worktree: fork caricato, tre suite verdi. Non provato su Windows/MSYS2) |
| KEY-1 | i chord ctrl/alt conservano `char`: `ctrl+a` non associato scrive `a` nel TextInput (e2e) | `backend.rb`, `component.rb` | corretto |
| KEY-2 | lo spazio arriva come `:" "`: `key "space"` e Select con spazio non funzionano (e2e) | `backend.rb` | corretto |
| KEY-3 | le maiuscole arrivano con `shift: true`: `key "G"` non scatta (e2e) | `backend.rb` | corretto |
| MOUSE-1 | un drag sopra un pane agisce come click (charming main perde `motion`) (e2e) | `patches.rb` | corretto |
| MOUSE-2 | i movimenti senza tasto arrivano sempre, anche senza `mouse_motion :all` | `backend.rb` | corretto |
| MOUSE-3 | i click attraversano Modal e Palette aperti (INP-04, INP-05) | `controller_helpers.rb` | corretto (overlay) |
| MOUSE-4 | i bersagli del mouse di una view precedente restano attivi | `controller_helpers.rb` | corretto |
| FOCUS-1 | il focus ring implicito esclude i componenti ratacharm | `controller_helpers.rb` | corretto |
| DRAW-1 | `Palette#draw`: `clamp(5, area.height)` solleva `ArgumentError` con meno di 5 righe | `components/palette.rb` | delegato (fix input) |
| DRAW-2 | Error screen e Welcome mostrano gli escape ANSI come testo (e2e) | `renderer.rb` | corretto |
| DRAW-3 | `Clear` fuori dal buffer: panic di ratatui, `fatal`, l'app muore (INP-01) | `renderer.rb` | corretto (`ClippedFrame`) |
| TEST-1 | il resize non ridimensiona il terminale di test | `backend.rb` | corretto |
| AUDIO-1 | Windows con charming 0.4.0: `Audio::System#which?` non trova `ffplay.exe`, `terminate` manda TERM (EINVAL) | `patches.rb` | corretto (`WindowsAudioSystem`) |
| GEN-1 | `ratacharm generate` accettava solo `screen`; `component`/`view`/`controller` di charming generano view a stringhe | `cli.rb`, `generators/` | corretto |
| GEN-2 | l'app generata non trova ratacharm (non è su rubygems): `bundle install` fallisce | `generators/app_generator.rb` | corretto (voci `path:`) |
| GEN-3 | `db:install` di charming non aggiunge activerecord/sqlite3 a un'app ratacharm (cerca la riga `charming` nel gemspec) | `generators/app_generator.rb` | corretto |
| FOCUS-2 | il ring implicito ammette Modal e Palette: Tab dà il focus a un dialog nascosto e `y` lo conferma | `controller_helpers.rb`, `component.rb` | corretto (`focusable?`) |
| THEME-1 | `View#paint_background` disegna un Block con i bordi di default: cornice su ogni schermata con tema | `view.rb` | corretto |
| DRAW-4 | `Gauge`/`LineGauge` con ratio fuori da 0..1 o NaN: panic di ratatui, l'app muore | `renderer.rb` | corretto (`ClippedFrame#safe`) |
| TEST-2 | la suite passa solo con `COLORTERM=truecolor`: 47 esempi falliscono in CI/tmux | `spec/spec_helper.rb` | corretto (`ColorSupport.level`) |
| TEST-3 | il test end-to-end dei generatori installava il binstub `demo` nella bin dir globale di Ruby | `spec/generators_spec.rb` | corretto (`GEM_HOME` nell'app) |
| GEN-01 | un'app appena generata va in crash all'avvio: `app/views` non esiste e Zeitwerk la rifiuta | `generators/app_generator.rb` | corretto (`app/views/.keep`) |
| GEN-07 | gli screen generati dopo il primo non sono raggiungibili (nessuna palette) | `shell.rb`, generatori | corretto (Shell disegna la palette, comando per screen) |
| RUN-1 | un'app con `coalesce_input true` va in crash al primo tasto: il Backend non ha `input_pending?` (e2e) | `backend.rb` | corretto (lettura in anticipo) |
| RUN-2 | SIGTSTP ferma l'app senza rendere il terminale: la shell resta in raw mode sull'alt screen; dopo `fg` nessun ridisegno | `backend.rb` | corretto (`suspend`/`resume`/`notify_resize`) |
| RUN-3 | un errore nel `draw` di una view al primo frame, o dopo la chiusura dell'ErrorScreen, fa crashare l'app (e2e) | `patches.rb` | corretto (`SafeRender`) |
| MOUSE-5 | la rotella orizzontale viene scartata; il TTY di Charming manda 66/67, che Charming legge come scroll verticale | `backend.rb` | limite (scelta voluta) |
| TEST-4 | un `run_app` andato in crash lascia gli eventi iniettati nella coda globale: i test successivi li ricevono | `test_helper.rb` | corretto (`clear_events`) |
| FOCUS-3 | i pane sostituiscono il `focus_ring` esplicito: ordine e membri di Tab cambiano (INT-04) | `controller_helpers.rb` | corretto (ring ∩ pane) |
| FOCUS-4 | al primo frame il bordo di focus è su un componente e i tasti vanno a un altro (INT-09) | `controller_helpers.rb` | corretto (nuovo sync dopo il commit) |
| FOCUS-5 | il flag `focused` segue il nome dell'assign: lo stesso componente sotto un altro nome perde il focus (INT-23) | `controller_helpers.rb` | corretto (identità) |
| FOCUS-6 | `:content` nel focus ring: `NoMethodError content_focused?` a ogni tasto, anche in Charming puro (INT-08) | `patches.rb` | corretto (`ContentFocus`) |
| SLOT-1 | un pane di layout con il nome di un metodo (`format`, `sleep`, `display`) viene chiamato come componente (INT-19) | `controller_helpers.rb` | corretto (`ratacharm_app_slot?`) |
| SLOT-2 | un pane nascosto (`pane: open? && rect`) solleva `NoMethodError` (INT-20) | `controller_helpers.rb` | corretto |
| VIEW-1 | un assign con il nome di un metodo privato di Kernel (`select`, `test`) non si legge; un assign `panes` fa crashare il draw (INT-21) | `view.rb` | corretto |
| VIEW-2 | `draw` accetta solo `Ratacharm::View`: una lambda solleva `NoMethodError` (INT-26) | `controller_helpers.rb` | corretto |
| GEN-08 | uno screen chiamato come un metodo di ogni oggetto (`display`, `test`) genera codice che va in crash (VINT-02) | `generators/screen_generator.rb` | corretto (nome rifiutato) |
| GEN-10 | app `--database`: `generate screen presence` accettato, ma a runtime ActiveSupport aggiunge `Object#presence` (anche `try`, `to_param`…): ArgumentError al draw e nelle spec generate (trovato provando a mano un'app `--database`, 2026-10-26) | `view.rb`, `generators/screen_generator.rb` | corretto: la View legge l'assign sopra i metodi pubblici che una libreria aggiunge a `Object` (come per i privati di Kernel); `View.reserved?` e `generate screen` vietano solo i metodi di Ruby (owner `Kernel` o `BasicObject`, `View.ruby_method?`). Prima versione (caricare `active_record` nel generatore) sostituita: non copriva le altre gem |
| KEY-4 | ctrl+\ e ctrl+] arrivano come ctrl+4 e ctrl+5 (INT-24) | `backend.rb` | corretto |
| RESIZE-1 | Windows: il payload del resize differisce dalla dimensione disegnata, il hit-testing dei pane sbaglia (INT-16) | `backend.rb` | corretto (dimensione da `size`) |
| DRAW-5 | un componente o una view passati a `frame.render_widget` non disegnano nulla (COV-04) | `renderer.rb` | corretto (`ClippedFrame`) |
| IMG-1 | con `NO_COLOR` l'`Image` non mostra nulla: crossterm toglie il colore con l'id (COV-08) | `components/image.rb` | corretto (testo di fallback) |
| IMG-2 | `Image` con più di 297 righe o colonne: `TypeError` opaco al draw; ogni draw costruisce tutto il blocco (NAV-25) | `components/image.rb` | corretto (`ensure_in_range!`, solo le celle visibili) |
| DRAW-6 | un rect di dimensione negativa (`area.width - 4` su un terminale stretto) arriva a ratatui: `RangeError`, l'ErrorScreen non si chiude con ctrl+c (EX-01) | `renderer.rb` | corretto (`ClippedFrame#clip`) |
| DRAW-7 | un componente disegnato su un'area negativa o con origine negativa solleva un errore (StatusBar, EmptyState, HelpOverlay, Image, Sparkline, TextInput/TextArea) | `component.rb`, `text_input.rb`, `text_area.rb` | corretto (`Component::NonNegativeArea`, dalla PR #26 `Component::VisibleArea`) |
| TEXT-1 | `Ansi.text` e Paragraph perdono i `\t` (Embed, Paragraph, ErrorScreen) | `ansi.rb` | corretto (tab stop ogni 8 colonne) |
| CLI-1 | gli errori della CLI dicono `Usage: charming ...` (GEN-09) | `cli.rb` | corretto |
| PKG-01 | il gemspec dichiara MIT e impacchetta `LICENSE.txt`, che manca | `LICENSE.txt` | corretto (al merge) |
| XP-01 | il `Gemfile` richiede il checkout locale di charming: `bundle install` fallisce senza | `Gemfile` | corretto al merge (path solo se la cartella esiste) |
| KEY-5 | `key "+"` solleva `NoMethodError` (nil.downcase) quando la classe controller si carica; `"alt+ctrl++"` perde il tasto; `key_event("+")` di `Charming::TestHelper` va in crash (trovato dalla galleria) | `patches.rb`, `test_helper.rb` | corretto (`Patches::PlusKey`, `TestHelper#key_event`) |
| DOC-B1 | il commento di Breadcrumbs diceva "Tab stop", ma `focusable?` è false (corretto anche il commento in spec) | `components/breadcrumbs.rb` | corretto |
| EX-02 | tree e widgets: il valore della riga di stato parte dopo la colonna 76, a 80 colonne la scelta non si vede | `examples/` | corretto (valore prima dei suggerimenti) |
| EX-03 | widgets: a 80 colonne il TextInput copre i tab; click e testo vanno al pane sbagliato | `examples/widgets` | corretto |
| EX-06 | sidebar_animation: con la sidebar chiusa down + invio navigano lo stesso (senza pane Charming torna al `focus_ring`) | `examples/sidebar_animation` | corretto (`go`); limite: le frecce muovono l'evidenziazione nascosta |
| EX-07 | widgets: invio sulla barra dei tab emette `Result.selected` (NAV-18) e manca `on_select :tabs`: ErrorScreen | `examples/widgets` | corretto |
| LAYOUT-1 | `layout AppLayout` in un controller non ha effetto su `draw`, senza errori né avvisi | `controller_helpers.rb`, `layout.rb` | corretto (`Ratacharm::Layout`, decisione 8) |
| EX-x | esempi: hello non contava i tasti, textarea contava una riga in meno, animation non tornava indietro sotto 15 colonne, audio solo Windows e in italiano, image in italiano, stato di textarea tagliato a 80 colonne | `examples/` | corretto |

## Componenti di input (audit `components-input`, 38 finding)

Workflow `ratacharm-fix-input-components` completata il 2026-10-25: tutti i finding chiusi.
Eccezioni alla correzione:

- già risolti dalle fondamenta: INP-01, INP-04, INP-20, INP-33;
- scartati per parità con Charming: MF-palette-session-state, MF-modal-content,
  MF-modal-buttons-style, MF-button-disabled;
- INP-16 (dopo un submit fallito il focus va al primo campo non valido): applicato da me
  durante la divisione di `widgets_spec.rb`.

Elenco completo con repro: `scratchpad/fix/input-findings.json`. Principali:

- INP-01 critico: tendina di Select fuori dal buffer → panic (anche corretto da DRAW-3).
- INP-02/03: Select e Form non trattengono Tab e tasti mentre la tendina è aperta.
- INP-06: `ctrl+p` con la palette aperta apre un secondo scope.
- INP-07/08: cursore e click usano l'indice del carattere, non la larghezza di display.
- INP-09: TextInput senza scroll orizzontale.
- INP-15: validatori del Form invertiti per i lambda booleani.

## Componenti nuovi, batch 1 (workflow `ratacharm-components-batch-1`)

17 componenti con review avversaria; i reviewer hanno corretto 24 problemi nei loro file.
Restano, con il motivo:

- corretti dai fix di navigazione: `Tabs#title_index_at` misurava i titoli con
  `String#length` (click sbagliati su CJK/emoji, NAV-04); `List#draw` usava `FOCUS_STYLE`
  invece di `focus_style`, quindi ignorava il tema (extra-b);
- limiti di Charming upstream, non corretti: `ActivityIndicator` conta un glifo largo come
  una colonna; `Timer` accumula l'errore dei float (con tick di 0,1 `expired?` arriva un tick
  dopo: usare tick interi o `Rational`); l'esempio di `Badge` nella doc di Charming solleva
  un errore senza tema; il Runtime trattiene le risposte mentre arrivano altri eventi task,
  quindi l'ultimo frame di progresso non si vede se l'handler esce subito;
- limiti accettati: EmptyState non va a capo (come Charming); Badge, Breadcrumbs e Toast
  mostrano gli escape ANSI come testo (solo StatusBar li converte); `Block#height` solleva
  un errore se il figlio non ha `height`; `Embed` passa il tema scrivendo negli assigns
  privati del componente Charming (dipende dagli interni di Charming).

## Navigazione (workflow `ratacharm-nav-fixes`, 2026-10-25)

Fix e review avversaria per gruppo (List/Sidebar, Table/Tabs, Tree, Viewport): ogni fix ha
una spec che fallisce con il codice originale. Elenco completo: `scratchpad/fix/nav-summary.txt`
e il journal del workflow `wf_de48b8bf-f83`.

- List/Sidebar: offset vecchio dopo un refresh (NAV-07), home/end (NAV-11), paging per
  altezza (NAV-13), tab (NAV-16), opzioni Charming `selected_index:`, `keymap:`, `filter:`
  (NAV-18), righe stilizzate (NAV-27), click sopra le righe, tema `:selected`; la review ha
  corretto la Sidebar con `filter:` (evidenziava la route sbagliata).
- Table/Tabs: righe che arrivano dopo un inizio vuoto (NAV-02), click sull'header (NAV-03),
  larghezza di display nei titoli (NAV-04/05), offset (NAV-06/07), rotella (NAV-10), pagine e
  home/end (NAV-11), righe Hash/String (NAV-19), righe alte (NAV-23), barra che scorre
  (NAV-24), ordinamento (`sort_by!`, `toggle_sort`, click sull'header), invio sui Tabs →
  `selected(index)`; la review ha corretto i margini dell'header, `keymap:` e i titoli non
  stringa.
- Tree: offset (NAV-06), left al padre e chiave `id:` (NAV-08), `expand_all!` (NAV-09), pagine
  (NAV-11), tab (NAV-16), scrollbar su pane stretti (NAV-17/21/22/28), Line/Span (NAV-27),
  indentazione limitata (NAV-29), `expanded:` e `cursor_index:`; la review ha corretto la
  scrollbar su pane bassi e il seme `expanded:` sui nodi aggiunti nello stesso array.
- Viewport: offset oltre 65535 (NAV-01), overscroll (NAV-12), paging (NAV-13), scroll
  orizzontale e `wrap:` (NAV-14), contenuto Array/Line/Span (NAV-15), tab (NAV-16), pane a
  larghezza zero (NAV-17), `follow:`, `offset:`, `column:`, `keymap:` (NAV-18), scrollbar
  (NAV-21/22), focus visibile (NAV-30). La review ha corretto: `column:` negativo (crash u16),
  glifi larghi (CJK, emoji) persi con `wrap:` o spostati dallo scroll orizzontale, contenuto
  binario o non UTF-8 (scrub a U+FFFD), `follow:`/`offset:`/`column:` attivi già prima del
  primo draw (`at_bottom?` subito vero, come Charming), elementi Array con a capo, cache delle
  righe a capo per i log che crescono. Dopo la review (da me): colori ANSI nel contenuto
  String e contenuto con `render` (parità Charming); ogni riga ANSI si converte una volta per
  stato SGR in ingresso, così un log colorato che cresce converte solo le righe nuove.

Dopo il workflow (da me): MultiSelectList usa `draw` di List (paging, tab, righe
stilizzate) e tiene le spunte come indici della lista completa, così `filter:` non le sposta;
List legge `label: nil` come `to_s` (parità Charming); Table, Tabs e Tree colorano la
selezione non a fuoco con `:selected` del tema (`Component#selection_kwargs`), come Charming;
`examples/widgets` riporta il Viewport in cima al cambio di tab.

Limiti accettati: un albero con più di ~5000 livelli supera lo stack (flatten ricorsivo);
`expanded: true` su un nodo già presente non lo apre a ogni `nodes=`; colonne oltre 65535
non raggiungibili nel Viewport (u16 di ratatui); hash `keymap:` personalizzati non
supportati (solo `nil` per spegnere le lettere vim). Viewport, differenze volute da Charming:
End tiene la colonna (Charming salta alla colonna più larga) e il click non porta la riga in
cima. Viewport, costi: scroll orizzontale ~40 ms a tasto su 70k righe (ogni riga misurata di
nuovo); il primo `wrap:` di un documento CJK di 70k righe ~1,3 s.

## Review finale (workflow `ratacharm-final-review` + `ratacharm-final-fixes`, 2026-10-25)

Review avversaria in 6 dimensioni, ogni finding con un verificatore: 71 finding, 70
confermati, T-01 confutato (`run_app` che continua dopo un errore a metà: Charming fa lo
stesso). Elenco completo con repro: `scratchpad/fix/final-review.json`; esito dei fix:
`scratchpad/fix/final-fixes.json`. Ogni fix ha una spec che fallisce sul codice vecchio, ogni
lacuna dei test una spec che fa fallire la sua mutazione.

- Core: click su un altro slot di un dialog con più slot (CORE-01), palette di Shell su body
  String e draw-only (CORE-02), `render` di Charming con un `Ratacharm::Layout` (CORE-03),
  layout che leggono gli slot in `panes`/`content_area` (CORE-04), SIGTSTP durante un draw
  (CORE-05, `Patches::DeferredSuspend`), tema di una view disegnata più volte (CORE-06),
  azioni String dei `command` (CORE-07), assign con nomi di metodi di Object (CORE-08 =
  DOC-1), `keystroke("ctrl+backslash")`/`("ctrl+square_close")` (CORE-09), slot del layout
  che vince sull'assign omonimo (GE-01).
- Input: tema ai campi del Form (CI-01 = DOC-3), suggerimento scelto di Autocomplete nel Form
  (CI-02), Select con etichette non String (CI-03), escape su Autocomplete annulla il Form
  (CI-04), campi senza valore rifiutati con ArgumentError (CI-05), rotella su
  Form::Multiselect (CI-06), Modal cattura i tasti stampabili come HelpOverlay (DOC-2).
- Display: Paragraph con testo binario o non UTF-8 (CD-01, `Ansi.utf8` in `Ansi.text`),
  Gauge con NaN (CD-02), BarChart/Sparkline oltre u64 (CD-03), Chart con campioni ~1e307
  (CD-04, blocco dentro ratatui), pagine di Table con righe alte (CD-05), pagine di Markdown
  per altezza (CD-06), lettura di Chart su pane stretti (CD-07), tab nei titoli di Tabs,
  Breadcrumbs e Badge (CD-08).
- Generatori ed esempi: nomi di schermata che non si caricano (GE-02), spec del controller
  generato che non poteva fallire dopo `generate layout` (GE-03 = DOC-4), test degli esempi
  che non potevano fallire (GE-04, T-09, T-17), widgets sotto 62 colonne (GE-05), tasto `d`
  del Modal nei suggerimenti (GE-06), tasto di uscita visibile a 80x24 (GE-07).
- Test: 30 lacune chiuse (T-02 `NO_COLOR`, T-10 locale C, `Ratacharm.run` in suite T-03, …).
  La suite passa anche con `NO_COLOR=1` e con `LANG=C LC_ALL=C`.
- Dopo il workflow (da me): sfondo dei dialog con pane (`ControllerHelpers::BACKDROP`, il click
  accanto ai Button non preme niente, come Charming), Markdown con stringhe US-ASCII (locale
  C) via `Ansi.utf8`, `max:` NaN di BarChart/Sparkline → scala automatica, guardia
  `include?("\t")` in `Tabs#drawn` (layout O(n²)).

Limiti accettati: pagine di Table con righe di altezze diverse possono ancora saltare una
riga che ratatui non mostra insieme alla selezione (CD-05, commento ponytail in
`Table#page`); `x_bounds:`/`y_bounds:` espliciti verso 1e307 sollevano in
`Chart#highlight_cursor`; UTF-16 e codifiche non ASCII-compatibili sollevano in `Ansi.text`;
`StatusBar` con testo binario solleva dentro Charming (parità); i matcher `render_text` e
`render_match` non fanno lo scrub (parità con i matcher di Charming); nomi di
schermata come `initialize_copy` o `active_record` ancora accettati.

## Review della fase di fix (revisore + verificatore, 2026-10-25)

Review avversaria mirata sul commit bf1967b: un revisore su tutto il patch dei fix (62 file,
interazioni tra i 5 gruppi, Viewport ANSI/render) e un verificatore che ha provato a
confutare ogni finding. 5 finding, nessuno confutato, tutti `low`; ognuno corretto con una
spec che fallisce sul codice vecchio. Repro e verdetti: scratchpad della sessione `d953ac91`
(`review/findings.json`, `verify/verdicts.json`). Nessun difetto in: mouse degli overlay,
DeferredSuspend/SafeRender, nomi di `keystroke`, Form negli esempi, nomi dei generatori.

| ID | Bug | File | Stato |
|---|---|---|---|
| FR-01 | Badge con etichetta letta in locale C (US-ASCII con byte UTF-8): ArgumentError al draw; regressione di CD-08 (`expand_tabs` senza `Ansi.utf8`) | `components/badge.rb` | corretto |
| FR-02 | Select con opzione letta in locale C: CompatibilityError sul campo chiuso (regressione di CI-03: freccia UTF-8 separata); la tendina sollevava già prima | `components/select.rb` | corretto (campo e tendina) |
| FR-03 | Tabs con titolo letto in locale C: EncodingError di ratatui (preesistente) | `components/tabs.rb` | corretto |
| FR-04 | il layout prendeva il `theme:` fissato dalla view: cornice con due temi; Charming dà al layout il tema del controller | `controller_helpers.rb` | corretto (`except(:theme)`) |
| FR-05 | Viewport con contenuto Array: una String elemento cambiata sul posto non si vede con `wrap:` né con un `\n` aggiunto (cache con copia superficiale) | `components/viewport.rb` | corretto (copia anche delle String) |

- FR-05, costo misurato su un log Array di 70k righe: ridisegno da 1,3 a 4,2 ms, frame con
  append da 24 a 38 ms (prima della fase di fix: 10,4 e 45,3 ms).
- Fonti in locale C (Ruby 4.0.7): `File.read`, `IO.popen` e backtick danno US-ASCII con byte
  alti; `ENV`, `Dir.children` e `ARGV` danno BINARY. Su BINARY anche Charming solleva in
  Badge, TabBar e Form::Select.

Corretti dopo la review (2026-10-26), stessa causa di FR-01..03 (testo letto in locale C o
come byte che arriva a ratatui senza `Ansi.utf8`), preesistenti, mentre Charming mostra lo
stesso testo; ognuno con una spec che fallisce sul codice vecchio: TextInput sollevava già
alla costruzione (`sanitize`), Spinner perdeva l'etichetta, Progressbar sollevava
EncodingError (fix in `Gauge#label_text`, vale anche per Gauge e LineGauge), Stopwatch e
Timer sollevavano TypeError (`Ansi.utf8` sul `render` di Charming).

Corretti con ICH-199 (2026-10-26), stessa causa, anche dove Charming solleva sullo stesso
testo (decisione 3); ognuno con una spec che fallisce sul codice vecchio: Breadcrumbs, List
(anche il filtro), MultiSelectList, Table (anche ordinamento e colonna per nome), Tree,
Toast, Modal, EmptyState, TextArea, Autocomplete (anche il placeholder di TextInput),
HelpOverlay, StatusBar (segmenti convertiti prima di Charming), Block, Button, Filepicker
(con una root US-ASCII `Dir.children` dà BINARY i nomi non ASCII e `File.join` solleva) e
Form::Select di Charming dentro Embed (patch `Utf8SelectValue`). `Ansi.utf8` transcodifica
anche UTF-16 e UTF-32 (`Ansi.text`, Viewport) e restituisce invariato ciò che non è una
String; `render_text` e `render_match` leggono come UTF-8 un body BINARY o US-ASCII.
Restano fuori: Line, Span, Cell e Row di ratatui costruiti dall'app, gli altri campi del
Form di Charming. Costo misurato su un log di 70k righe: con contenuto Array il frame con
append passa da ~29 a ~31 ms (controllo della codifica di ogni riga, per l'UTF-16); con
contenuto String e nel ridisegno nessuna differenza oltre il rumore. Il Viewport transcodifica
subito solo l'UTF-16: i byte letti restano a `shown`, che legge solo le righe visibili.

Corretti con ICH-212 (2026-10-26), stessa causa, componenti che ICH-199 non elencava; ognuno
con una spec che fallisce sul codice vecchio: Sidebar (`title:` e titolo della route
corrente, che sollevava Encoding::CompatibilityError unito al marker `"● "`), Form (`note`,
`help`, `label`, che non disegnava nulla, e i messaggi dei validatori, convertiti prima del
join), Form::Multiselect di ratacharm, ActivityIndicator (`label:` e `fallback_label:`
convertiti solo nella copia che Charming misura: `label` resta l'oggetto dell'app), BarChart
(label delle barre), Chart (`x_title:`, `y_title:`, `x_labels:`, `y_labels:` e `name` dei
dataset) e Form::Multiselect di Charming dentro Embed (patch `Utf8MultiselectValue`, che
converte ogni label prima del join: con opzioni di encoding diversi il join di Charming
sollevava già, quindi `Ansi.utf8(super)` come in `Utf8SelectValue` non basta). Restano fuori
gli altri campi del Form di Charming (oltre a Select e Multiselect).

## Revisione completa (workflow `ratacharm-full-review`, 2026-11-06)

Revisione di tutto il codice: 7 revisori per area e 3 verificatori che hanno provato a
smentire ogni finding. Poi 3 revisioni avversarie delle parti critiche (runtime, generatori,
`test_helper.rb`, `viewport.rb`, `select.rb`), una per domanda: terminale reale (RC-ENV),
dipendenze (RC-DEP), input ostile (RC-HOS). La revisione ha dato 93 finding: 3 smentiti,
INP-1 unito a CORE-1, NAV-3 unito a CORE-3. Le revisioni avversarie ne hanno dati 17, con
HOS-2 unito a CORE-4. Ho rieseguito le prove di tutti i finding critical e high e di 13
finding avversari su 17: RC-ENV-4, RC-ENV-5 e RC-ENV-6 hanno solo la prova dell'agente.
Gravità cambiate da me: RC-ENV-2 e RC-HOS-1 da high a medium (condizioni rare), RC-DEP-5 da
medium a low (rischio futuro). Scenari, prove e correzioni proposte:
[REPORT_REVIEW.md](../REPORT_REVIEW.md) nella radice del repo. Gli script di prova citati come
`$R/...` e `review/result.json` stanno
nello scratchpad della sessione `3d0dfa1f` e possono non esistere più. Ogni riga ha una issue
nel progetto Linear Ratacharm (ICH-314…ICH-417), con gravità, effort, ordine e fase: l'ordine
di lavoro è in [piano.md](piano.md).

Nessun difetto in: escape presi dai dati che arrivano al terminale (ratatui toglie C0 e C1
dalle celle, Ansi toglie gli OSC); ripristino del terminale all'uscita, con i segnali e dopo
SIGTSTP/SIGCONT; terminali da 1x1 a 300x100; CPU a riposo; fuzz con i seed da 1 a 5; path
traversal nei NAME di `new` e `generate` (l'ACTION di `generate view` invece no: RC-GEN-1).
La suite passa contro la PR #26 di Charming, contro charming 0.4.0 di rubygems e contro
ratatui_ruby 1.5.0 e 1.5.1 (1019 esempi, 0 fallimenti).

| ID | Gravità | Bug | File | Stato |
|---|---|---|---|---|
| RC-ENV-1 | critical | Quando il terminale si chiude (finestra, SSH, pane tmux) l'app resta viva al 100% di CPU, ignora SIGHUP e SIGTERM e non salva la sessione | `backend.rb:35` | corretto (ICH-314, PR #4, `0fcdc37`: attesa in Ruby sul tty, crossterm solo con byte o eventi residui) |
| RC-CORE-1 | high | AltGr su Windows: i caratteri arrivano come ctrl+alt senza char e non si possono digitare; unito a INP-1 | `backend.rb:115` | corretto (ICH-324, PR #11, `8044b50`: su Windows `Backend#key_event` toglie ctrl e alt da un tasto visibile che non è lettera o cifra ASCII; le cifre restano chord per scelta dell'utente, anche se i layout che le scrivono con AltGr (lituano) non possono digitarle; provato con l'evento simulato, la prova su un host Windows resta aperta) |
| RC-MVC-1 | high | Shell#screen_exited costruisce il focus all'uscita: uno slot che solleva rompe quit e navigazione | `shell.rb:118` | corretto (ICH-315, PR #5, `51d9415`: `screen_exited` chiude la palette solo se il focus esiste già, senza costruire il ring) |
| RC-MVC-2 | high | run_app scrive sul terminale reale le sequenze OSC dell'app (appunti, notifiche, titolo, immagini) | `test_helper.rb:86` | corretto (ICH-317, PR #7, `66b596c`: `HeadlessBackend#write_escape` registra le sequenze invece di scriverle su stdout; `run_app` le espone in ordine in `frames.escapes`) |
| RC-VIS-1 | high | BarChart passa a ratatui tutte le barre dopo l'offset: con migliaia di barre la larghezza u16 va in overflow e ratatui va in panic | `components/bar_chart.rb:89` | corretto (ICH-316, PR #6, `4eb54fb`: `draw` passa a ratatui solo le barre che entrano, `first(fitting)`) |
| RC-CORE-2 | medium | Gauge o LineGauge annidato in Block, Layout, Overlay o Center con ratio fuori da 0..1: panic di ratatui, l'app muore | `renderer.rb:71` | corretto (ICH-334, PR #18, `525bd95`): `ClippedFrame#safe` scende nei figli dei quattro contenitori |
| RC-CORE-3 | medium | Pane con origine negativa: il click colpisce la riga sbagliata; unito a NAV-3 | `component.rb:33` | corretto (ICH-341, PR #26, `d2e2f78`): `ControllerHelpers#ratacharm_mouse_target` registra `Component.visible_area(rect, ratacharm_screen_area)`, la stessa area che il prepend `VisibleArea` passa al draw; spec su `rect` e `inner_rect`, colonna con x negativa ed e2e 26x4 (picked=alpha) |
| RC-CORE-4 | medium | SGR truecolor con componenti omessi: ArgumentError al disegno; unito a HOS-2 | `ansi.rb:126` | corretto (ICH-345, PR #29, `e775ce7`): `Ansi.apply` divide con `split(";", -1)` ed `extended_color` legge sempre tre componenti, 0 per quelli vuoti o mancanti (`\e[38;2;255;;mx` → `#ff0000`; `\e[38;2mx` → `#000000`, decisione 17). Il vuoto finale vale 0: `\e[1;m` è grassetto e poi reset, come vuole ECMA-48; libghostty-vt invece lo scarta e ignora un truecolor incompleto. Dalla review: un 38, 48 o 58 senza selettore noto (`58;9`, `58` da solo) lascia il colore in uso, prima lo azzerava. Spec in `ansi_spec`, `paragraph_spec`, `viewport_spec` e, per HOS-2, in `runtime_spec` (errore con `\e[38;2;255mboom`). Le mutazioni della correzione falliscono tutte; quella sul limite a 255 passava finché `ansi_spec` non ha avuto `\e[38;2;300;0;0mx` |
| RC-CORE-5 | medium | Gli escape registrati durante il draw vanno persi: un Image di Charming dentro Embed non compare mai | `renderer.rb:14` | corretto (ICH-372, PR #52, `707d9f4`: `Patches::DrawEscapes` raccoglie gli escape registrati nel render con `Charming::Escape.collecting` e li scrive con `backend.write_escape` subito dopo il frame; gli escape del dispatch escono ancora prima. Catena `DeferredSuspend → DrawEscapes → SafeRender → Runtime#render`: un Ctrl+Z nel draw sospende dopo la scrittura, un errore nel draw tiene la trasmissione. Nessun redraw: Kitty 0.51.1 risolve i placeholder disegnati prima dell'immagine (byte reali nel motore di Kitty, 10 righe su 10). 4 mutanti fermati su 4. Limiti: con `NO_COLOR` l'Image di Charming in Embed mostra celle vuote (ICH-768); un error screen che fallisce a sua volta perde la trasmissione) |
| RC-CORE-6 | medium | Escape non CSI restano nel testo: «(B» di tput sgr0, «7» e «8» di ESC 7/ESC 8, payload DCS e APC | `ansi.rb:12` | corretto (ICH-347, PR #30, `bc1c1fc`): `OTHER_ESCAPES` toglie anche gli escape nF (`\e(B`, `\e#8`), Fp e Fs (`\e7`, `\e8`, `\e=`, `\ec`) e le stringhe DCS, APC, PM e SOS fino al loro ST, payload compreso. L'alternativa delle stringhe viene prima di quella di due byte. Una stringa senza ST perde solo l'introduttore, e un ESC chiude il payload (`a\ePx\e]0;t\e\\b` → `axb`). Restano come prima: BEL dopo un DCS o un APC, le forme C1 a 8 bit, un CSI senza byte finale, e un payload su più righe in `Ansi.text` e Viewport, che convertono per riga (`Ansi.strip` lo toglie). Dalla review: `Ansi.strip` fa un solo `gsub` sulla stringa originale; prima toglieva gli SGR e poi il resto, e con le alternative nuove `cut \e(\e[31mBeta` dava `cut eta`. La costante `SGR` non c'è più. Spec in `ansi_spec`, `paragraph_spec` e `viewport_spec`; 26 mutazioni della regex e di `strip` falliscono tutte |
| RC-DEP-1 | medium | In modalità errore Charming scarta i resize: dopo la chiusura dell'ErrorScreen i pane hanno la dimensione vecchia e il click va al componente sbagliato | `controller_helpers.rb:177` | corretto (ICH-338, PR #22, `2c9aa58`): `Patches::ErrorModeResize` (prepend su `Charming::Runtime#process_error_event`) con un `ResizeEvent` aggiorna `@screen` e chiama `@controller&.update_screen`, senza dispatch. Le spec di `runtime_spec` ("error screen and a resize") fanno click dopo resize e tasto, allargando e restringendo; una terza spec ferma un dispatch sul resize e un resize che chiude l'errore (il ctrl+c finale di `run_app` deve trovare l'ErrorScreen e sollevare l'errore). Durante l'errore l'ErrorScreen non si ricentra alla dimensione nuova (fuori scope) |
| RC-DEP-2 | medium | Modal passa a ratatui uno scroll senza limite u16: con un messaggio oltre ~65535 righe RangeError a ogni draw e l'app resta nell'ErrorScreen | `components/modal.rb:91` | corretto (ICH-337, PR #21, `4db4446`): `@max_scroll` ha il tetto `MAX_SCROLL = 65_535` in `Modal#draw`; le righe oltre 65_535 più l'altezza del corpo non sono raggiungibili (commento ponytail, README "Known limits"). L'esempio di Scrollbar passa solo le righe visibili. Le spec fissano la prima riga dopo End (`file 65536`): un tetto a 65_536 o a 65_534 le fa fallire |
| RC-DEP-3 | medium | run_app esce con ctrl+c, ma nell'ErrorScreen di Charming ctrl+c chiude solo l'errore: il test resta appeso e solleva Timeout::Error al posto dell'errore dell'app | `test_helper.rb:82` | corretto (ICH-320, PR #9, `4bea589`: sull'ErrorScreen la `HeadlessRuntime` esce con ogni `ctrl+c` non associato, e `run_app` solleva l'errore dell'app con `Exception#exception` e l'ultimo frame nel messaggio) |
| RC-DEP-4 | medium | press e key_event di Charming::TestHelper non producono gli eventi del Backend: con press("space") un test unitario dice il contrario dell'app | `test_helper.rb:53` | corretto (ICH-322, PR #10, `8f78d32`: `key_event` costruisce l'`Event::Key` di `keystroke` e lo passa a `Backend#key_event`; spec di parità su 18 tasti) |
| RC-ENV-2 | medium | Se init_terminal fallisce a metà (stdout non scrivibile), Ratacharm.run lascia la shell in raw mode, senza eco | `lib/ratacharm.rb:71` | corretto (ICH-373, PR #53, `f0aa69f`: `Backend#enter_alt_screen` è l'unico punto che avvia il terminale, anche per `Ratacharm.run`. Legge il modo del dispositivo che crossterm mette in raw prima di `init_terminal`: il tty su POSIX (`Backend#tty`), `IO.console` (CONIN$) su Windows. Se `init_terminal` solleva, rimette quel modo, chiude la sessione con `restore_terminal` e rilancia lo stesso errore, anche se la pulizia solleva. `Backend#resume` conserva l'errore. Lo rilanciano `read_event` e `input_pending?`, prima di un resize in coda o di un tasto già letto, e `leave_alt_screen`, dove finisce ogni runtime. Un SIGCONT dentro un'azione finiva nel rescue di `Runtime#process`, e l'app restava viva senza terminale e usciva con 0; lo stesso accadeva se l'azione catturava l'errore e chiamava `quit`. Spec PTY con `/dev/full` (saltata dove manca, per esempio su macOS), una pipe senza lettore, stdout chiuso (Ruby mette su fd 1 una pipe senza lettore: EPIPE) e SIGCONT, a riposo e dentro un'azione. 22 mutanti fermati su 22. Limiti: dopo il fallimento crossterm crede ancora che il raw mode sia attivo, e un nuovo `init_terminal` nello stesso processo non lo riaccende (ICH-770); una scrittura parziale su un tty vero non è gestita) |
| RC-ENV-3 | medium | crossterm accende sempre ?1003h (ogni movimento del mouse): coalesce_input smette di scartare le ripetizioni e all'uscita restano report del mouse nella shell (MOUSE-2 incompleto) | `backend.rb:119` | aperto (ICH-375) |
| RC-ENV-4 | medium | run_app con ctrl+z e poi fg in un terminale vero: l'app di test passa al terminale reale e run_app solleva RatatuiRuby::Error::Terminal | `test_helper.rb:86` | corretto (ICH-318, PR #8, `0a97bc1`: `HeadlessBackend` toglie `suspend` e `resume`, quindi il Runtime non installa i trap TSTP e CONT; riprodotto prima su PTY) |
| RC-ENV-5 | medium | Renderer#invalidate e Backend#clear non fanno nulla: dopo un resize che torna alla stessa dimensione, o un SIGCONT, lo schermo non viene ridisegnato; Charming invece lo pulisce e lo ridipinge | `renderer.rb:23` | aperto (ICH-376; prova solo dell'agente) |
| RC-GEN-1 | medium | generate view: un'ACTION con ../ scrive fuori dall'app, e con --force sovrascrive file altrui | `generators/view_generator.rb:7` | corretto (ICH-326, PR #13, `774e484`: `ActionNameCheck` in `generators.rb`, incluso da view e controller, rifiuta ogni ACTION fuori da `Name::VALID_NAME` prima di scrivere; con `--force` il file fuori dall'app resta intatto) |
| RC-GEN-2 | medium | generate controller/view: ACTION non valide (edit-item, 1st, --bogus) producono Ruby con errori di sintassi, ma l'exit è 0 | `generators/controller_generator.rb:13` | corretto (ICH-327, PR #13, `774e484`, stessa correzione di RC-GEN-1: `edit-item`, `1st` e `--bogus` danno exit 1 con «Invalid action». Resta ICH-563, low: un'ACTION con il nome di un metodo del controller, come `initialize`, passa `VALID_NAME` e il controller generato non si costruisce) |
| RC-GEN-3 | medium | App --database: uno screen con il nome di un modello (task) dichiara `module Task` sopra la classe del modello: TypeError | `generators/screen_generator.rb:21` | corretto (ICH-329, PR #15, `0638fba`: `ModuleNameCheck` rifiuta un nome se un file in `lib/APP/` o in `app/*/` dà la stessa costante con l'inflessione del loader, `Zeitwerk::Inflector` con `version` → `VERSION` (`task_` e `task.rb`, `task_2` e `task2.rb`, `api_client` e `API_client.rb`), e il messaggio nomina il file. Anche un file che dichiara `module <Costante>` (namespace esplicito) è un conflitto: per distinguerlo da una classe serve un parser Ruby. Un nome di file non UTF-8 è confrontato come byte. `active_record` è rifiutato come `file`. Il `ModelGenerator` di ratacharm rifiuta la costante di una directory `app/views/*/`, di un `app/controllers/NOME_controller.rb` e di ogni altro file dell'app, ma non il proprio `app/models/NOME.rb` (anche `TASK.rb` su Windows, ma non un link da un'altra directory), quindi `--force` rigenera il modello; con `--force` rifiuta `application_record`, la base di ogni modello. Il path nel messaggio passa da `scrub`, quindi una directory non UTF-8 dà exit 1; 19 mutanti fermati. Restano ICH-574, medium: un namespace esplicito è rifiutato, serve un parser Ruby; e ICH-575, medium: screen e controller non confrontano `NOMEState` e `NOMEController` con i file dell'app) |
| RC-GEN-4 | medium | ratacharm new accetta nomi d'app che non si installano o non partono (monitor, time, logger, json, file, timeout, ratacharm, charming) | `generators/app_generator.rb:45` | corretto (ICH-332, PR #16, `01204c6`: `AppGenerator#initialize` rifiuta, prima di scrivere e quindi anche con `--force`, un nome che è una gem dell'app (lista fissa `APP_GEMS`: charming, ratacharm, ratatui_ruby, irb, rake, rspec, activerecord, sqlite3, activemodel, activesupport), una costante top-level o di `ModuleNameCheck::HIDDEN` (`File`, `Monitor`, `ActiveRecord`), un file che `require` trova nel load path (`timeout`, `json`, `yaml`, `socket`) o una gem tolta dalla stdlib (`Gem::BUNDLED_GEMS::SINCE`: `csv`, `ostruct`). `yaml` e `socket` partivano, ma l'app nascondeva la libreria: rifiutati per scelta dell'utente. La review Sonnet ha trovato 2 finding, corretti nella PR. `Gem::BUNDLED_GEMS::SINCE` è interno a Ruby: se sparisce, `new` solleva `NameError` (rischio accettato) |
| RC-GEN-5 | medium | generate model file\|version passa dalla CLI di ratacharm senza ModuleNameCheck: l'app non parte o la spec del modello non carica | `cli.rb:15` | corretto (ICH-330, PR #15, `0638fba`: `Ratacharm::Generators::ModelGenerator`, il generatore di Charming con `ModuleNameCheck`, sta in `CLI::GENERATORS`; `generate model file` esce con 1 e non scrive file; README e commento della CLI aggiornati) |
| RC-GEN-8 | medium | Il gemspec accetta charming fino a 0.99 (`~> 0.4`), ma ratacharm aggancia interni privati che cambiano tra le minor | `ratacharm.gemspec:23` | corretto (ICH-325, PR #12, `b38bbf4`: il gemspec dichiara `~> 0.4.0`, cioè solo charming 0.4.x; una spec carica il gemspec e rifiuta 0.3.9 e 0.5.0. Il vincolo si alza dopo la suite sulla nuova minor e dopo ICH-417) |
| RC-HOS-1 | medium | Canvas con limiti enormi: il draw non torna mai, l'app ignora TERM e INT e il terminale resta rotto | `components/canvas.rb:56` | corretto (ICH-335, PR #19, `1f1a480`): con un limite NaN, infinito o con `abs >= 1e300` Canvas non passa forme a ratatui e ignora il mouse (ICH-585) |
| RC-HOS-3 | medium | Ansi.utf8 non converte ISO-8859-1, Windows-1252 né Shift_JIS: Select, Sidebar, Tree e StatusBar sollevano, TextInput e TextArea perdono caratteri | `ansi.rb:43` | corretto (ICH-353, PR #35, `157a37a`): `Ansi.utf8` transcodifica ogni String che non è UTF-8, dopo aver letto come UTF-8 i byte BINARY e US-ASCII; i caratteri senza mapping (`\x81\xAD` in Windows-31J) e i byte rotti diventano U+FFFD. Ruby 4.0.7 non ha un convertitore verso UTF-8 per Windows-1258, EUC-TW, GB1988, Emacs-Mule, macCentEuro, macThai, MacJapanese, UTF-7 e ISO-2022-JP-2: `Ansi.transcode` intercetta `Encoding::ConverterNotFoundError`, tiene l'ASCII e mette un U+FFFD per ogni altro carattere; UTF-7 e ISO-2022-JP-2 hanno solo byte ASCII e restano nella forma codificata (dalla review, decisioni nel commento su ICH-353). Markdown non ripete più la conversione; i controlli `ascii_compatible?` di Viewport restano per UTF-16. Copre anche i messaggi ISO-8859-1 dell'ErrorScreen |
| RC-HOS-4 | medium | Tendina aperta sopra un altro pane: il click su un'opzione visibile va al componente nascosto sotto | `controller_helpers.rb:128` | corretto (ICH-369, PR #47, `376d0fa`: `ratacharm_register_view_artifacts` mette in fondo ai bersagli i pane con una tendina aperta, letta dal memo `@slots`; i focus slot restano nell'ordine dei pane. Nuovi `Form#open?` (campo attivo) e `Block#open?` (il figlio); Autocomplete resta fuori, perché non ha uno stato aperto. Dopo la verifica su `rcvt`, un Form o un Block aperto copre tutto il suo pane (`Component.cover`: Clear e sfondo del tema), perché prima la riga di spaziatura e il rientro del Form lasciavano vedere la Table che non riceveva più i click. Dopo la review, `Toast#open?` vale sempre true: un Toast registrato per ultimo resta sopra una tendina aperta; il controller legge `@slots` con `name.to_sym` (pane con nomi String) e il README descrive il protocollo `open?`. Dopo la seconda review un `open?` che vuole argomenti vale chiuso (prima sollevava a ogni draw), e il README dichiara due limiti: contano solo gli slot dichiarati con `slot`, e con `Charming::Shell::Sidebar` il click sopra le route va alla sidebar (ICH-687). Spec end to end per Select sopra List, Form sopra Table e Toast sopra tendina, spec dell'ordine per Select, Form e Block, con overlay, con due tendine e con nomi String, spec della copertura per Form e Block, spec per lo scope overlay, il Block con un Form e un `open?` con argomenti. 22 mutanti fermati su 22) |
| RC-HOS-5 | medium | Un errore con un messaggio non UTF-8 fa uscire l'app: l'ErrorScreen di Charming solleva e nessuna patch lo copre | `/Dati/Sviluppo/Vendor/charming/lib/charming/presentation/ui/width.rb:33` | corretto (ICH-352, PR #34, `babf928`): `Patches::Utf8ErrorScreen` (prepend su `Charming::Components::ErrorScreen`) legge con `Ansi.utf8` il messaggio mostrato (`wrapped_message`), ogni riga del backtrace (`shorten`) e la `root` tolta dalle righe, perché in locale C `Dir.pwd` è BINARY. I byte non validi diventano U+FFFD. `error_response` resta quello di Charming: il log riceve il messaggio originale (decisioni nel commento su ICH-352). Dalla review: `run_app` legge il messaggio dell'errore con `Ansi.utf8` prima di unirlo all'ultimo frame, perché un messaggio BINARY sollevava `Encoding::CompatibilityError` e perdeva l'errore dell'app. Il log che solleva con un'app in una cartella non ASCII e un messaggio non ASCII in un'altra codifica resta a ICH-641, dichiarato in «Known limits» del README; i messaggi ISO-8859-1 li copre ICH-353 (PR #35) |
| RC-INP-2 | medium | Autocomplete e Select sull'ultima riga: la lista non si vede, e invio sceglie un suggerimento mai mostrato | `components/autocomplete.rb:111` | corretto (ICH-370, PR #49, `45d4a8d`: `Select#rect(field)` e `Autocomplete#rect(field)` danno il pane da `Component.dropdown(field, rows, screen)`: la lista va sopra il campo quando sotto ci sono meno righe della lista e sopra più righe che sotto, tagliata al bordo alto dello schermo. Un campo oltre l'ultima riga dello schermo apre sotto. Con la lista sopra il pane è un `Component::DropdownAbove` (sottoclasse di `Rect`, che il clipping conserva): il draw legge il lato dalla classe del pane e la riga del campo da `field_y`, che il clipping conserva (uno schermo più corto nasconde il campo invece di spostarlo), e `handle_mouse` segue l'ultimo draw; un pane da `height`, anche uguale per valore, disegna il campo in cima. L'Autocomplete copre con `Component.cover` e il solo sfondo di `:text` (senza i suoi modificatori), o senza quello lo sfondo che la view ha dipinto (`ClippedFrame#background`, scritto da `View#paint_background` solo quando dipinge uno sfondo), solo le righe dei suggerimenti sopra il campo. Un pane da `height` tiene la lista sotto: Form e Block restano sotto, limite nel README e in ICH-712; il README dice anche che `rect` conta come libere le righe di chrome sotto il campo e che senza `@screen_area` (componente non assign della view) la lista resta sotto. Spec per i confini del lato, click sopra il campo, e2e di un Select in fondo sopra una List e di un Autocomplete in fondo. 40 mutanti fermati su 40, compresi quelli dei fix delle sei review). Lo sfondo delle righe pulite segue `Component.cleared_background(frame, text)`: `Component.cover` ripiega su quello della view quando lo stile che riceve non ha sfondo (Select, Form e Block con il loro `:text`, l'Autocomplete sopra il campo con il solo sfondo) |
| RC-INP-3 | medium | Select e Form::Multiselect tengono un offset di scroll vecchio: le opzioni restano nascoste sopra righe vuote | `components/select.rb:100` | corretto (ICH-364, PR #42, `6923726`: il corpo di `List#rewind` è diventato `List.rewind(state, count, height)`, che List, `Select#draw` (altezza della tendina) e `Form::Multiselect#draw` (altezza del pane) chiamano prima del render. Spec in `select_spec` e `form_spec` per `options=` più corto, pane che cresce di una riga e poi di molte, e il confine `<=` con `end` + `up`. Limite: la finestra torna all'evidenziazione in fondo, non allo spostamento minimo, perché `ListState` di RatatuiRuby 1.5.2 non ha un setter dell'offset: ICH-672) |
| RC-INP-4 | medium | Autocomplete invia una copia convertita del suggerimento: i byte non UTF-8 diventano U+FFFD | `components/autocomplete.rb:38` | corretto (ICH-354, PR #36, `e92e362`): `Autocomplete` tiene i suggerimenti come li dà l'app (`to_s`) e li legge come UTF-8 (`Ansi.utf8`) solo nel filtro e nel disegno: Invio, click e `filtered_suggestions` restituiscono l'originale. `value=`/`value:` con un suggerimento (dopo `to_s`, stessi byte ed encoding) è una scelta: `value` la restituisce finché il testo non cambia, e la scelta resta tra i match ed evidenziata; Invio o click su un suggerimento uguale al testo digitato lo scelgono. `Form#take` confronta anche l'encoding delle String; `Form#blank?` legge la copia `Ansi.utf8`, e questo corregge anche un `Select` required con un'opzione UTF-8 non valida. Dalle otto review: le stringhe che l'app cambia sul posto sono supportate (decisione 18: evidenziazione per suggerimento, copia dei byte scelti, click confrontato con l'ultimo disegno), `validate:` riceve il valore inviato (decisione 19), conversioni tenute per testo (Invio da 25 a 3,8 ms su 20.000 nomi senza match) |
| RC-INP-5 | medium | TextInput con masked: un click porta il cursore dentro un grafema e la password cambia senza che si veda | `components/text_input.rb:124` | corretto (ICH-365, PR #43, `81d7318`: con `masked` `shown(text = @value)` disegna un `*` per grafema; `draw` misura la colonna del cursore come `columns(shown(@value[0...cursor]))`, e `handle_mouse` converte gli asterischi cliccati nell'offset del valore con `value_offset` (somma delle lunghezze dei primi N grafemi). Senza masked i due metodi lasciano tutto com'era. Spec in `text_input_spec` per NFD, famiglia ZWJ, U+200B, caratteri larghi, click oltre la fine, scroll orizzontale masked e click senza masked su un grafema di più code point; 14 mutanti su 14 fermati dopo tre review. Prova su terminale vero con `rcvt`. Limite: un segno combinante o uno ZWJ digitato con masked non aggiunge un asterisco, perché il grafema resta uno) |
| RC-MVC-3 | medium | Uno slot chiamato compose rompe ogni draw | `controller_helpers.rb:32` | corretto (ICH-357, PR #39, `d0739b7`: i dieci helper privati di `ControllerHelpers` e i tre di Shell (`DrawsPalette#compose`, `open_palette_with`, `close_palette_scope`) hanno il prefisso `ratacharm_`; `layout_body`, `commit_render_artifacts` e `resolved_focus_ring` restano, perché Charming li chiama per nome. Spec: `slot(:compose)` con e senza Shell, e uno slot per ogni vecchio nome sotto un layout (draw, click, Tab, palette); 12 mutanti su 12 fermati. Il README elenca i nomi che uno slot non può prendere) |
| RC-MVC-4 | medium | La palette di Shell non si vede sulle schermate che usano render, ma cattura i tasti | `shell.rb:42` | corretto (ICH-366, PR #44, `3d6c2f1`: il prepend `Shell::DrawsPalette` sovrascrive quattro hook privati di Charming. `render_with_layout` avvolge in `PaletteOverlay` la stringa di `render`, `render_view`, `render_template` e del `render("")` implicito; `commit_render_artifacts` toglie il bersaglio del mouse della palette e, a palette aperta, lo rimette per ultimo sullo schermo corrente, senza toccare i focus slot; `render_default_action` risponde con `render("")` se l'azione non disegna nulla e la palette è aperta o era nell'ultimo frame; `mouse_response` salta la sidebar di Charming a palette aperta. Una schermata che non apre mai la palette resta invariata e non costruisce il focus. `open_palette`, `open_theme_palette` e `close_palette` rispondono per l'azione: il README lo dichiara. Spec in `shell_spec`, 22 mutanti su 22 fermati) |
| RC-MVC-5 | medium | Un def al top level nasconde l'assign omonimo della View (GEN-10 e VIEW-1 incompleti) | `view.rb:71` | corretto (ICH-360, PR #40, `51bdd82`: `View.kernel_private?` diventa `View.object_private?`, che accetta ogni privato di `Object` con un identificatore che non inizia con maiuscola, anche non ASCII (`età`, `名前`), ed esclude gli hook di `BasicObject`, `initialize*` e `respond_to_missing?`. La regola intera è `View.reads_over_object?`, usata da `read_over_object` e dal layout di prova; `generate screen` usa `object_private?`. Un metodo della classe della view o di un suo modulo vince sull'assign (decisione approvata). Spec in `view_spec` e `layout_spec`) |
| RC-MVC-6 | medium | Gli slot che il layout legge con controller.component_for, come consiglia il README, restano senza tema né focus | `README.md:247` | corretto (ICH-363, PR #41, `e83ac80`: `ControllerHelpers#component_for` dà a ogni lettura di un componente Ratacharm il tema dell'app e il flag `focused`. Il flag è vero per lo slot a fuoco letto con il suo nome, per il suo componente sotto un altro nome e per i `child` della sua catena di Block; il componente a fuoco viene solo dal memo `@slots`, senza costruirlo. Prima del focus la lettura dà solo il tema; una guardia di rientro protegge un `theme` del controller che legge slot o focus. `commit_render_artifacts` rilegge gli slot già costruiti prima di `ratacharm_sync_view`. Spec in `layout_spec`, `controller_helpers_spec` e `shell_spec`) |
| RC-MVC-7 | medium | Un content_area negativo arriva alla view del contenuto e Layout.split solleva RangeError | `layout.rb:30` | corretto (ICH-342, PR #26, `d2e2f78`): `Layout#draw` e `Layout#panes` passano `Component.visible_area(content_area(area))`, senza schermo: un content_area valido resta invariato anche oltre l'area del layout |
| RC-NAV-1 | medium | Viewport: con content Array le stringhe ANSI mostrano i codici di escape come testo | `components/viewport.rb:224` | corretto (ICH-355, PR #37, `faae812`): il ramo Array di `Viewport#lines` passa le sue righe da `ansi`, la cache per `[riga, stato]` del content String. Si convertono solo le String con un escape o sotto uno stato SGR lasciato aperto (`all: false`): le altre restano String, e un Array senza `\e` salta il passaggio. `Text::Line`, `Text::Span` e gli altri oggetti restano come sono e non chiudono il colore (decisione 20 di [decisioni.md](decisioni.md)). La chiave della cache è la riga letta come UTF-8 (`Ansi.utf8`, solo se la riga non è ASCII): BINARY, US-ASCII e UTF-8 rotto si convertono, e la stessa riga riletta in un'altra codifica ritrova la sua conversione. Un content senza ANSI svuota la cache. Dalle review: `Ansi.line` (`whole_graphemes` in `ansi.rb`) tiene intero, nello span e nello stile dove comincia, il grafema che un SGR taglia, con i confini di `each_grapheme_cluster` sul testo intero della riga, e misura i tab dopo. Prima `caf\e[31me\e[0m` più U+0301 mostrava «cafe», in ogni componente con testo ANSI |
| RC-NAV-2 | medium | Pane che esce dallo schermo: Viewport, List, Table e Tree misurano l'area intera, non quella disegnata | `components/viewport.rb:90` | corretto (ICH-343, PR #26, `d2e2f78`): il prepend `Component::VisibleArea` (ex `NonNegativeArea`) passa a ogni componente `Component.visible_area(area, frame.area)`, quindi tutti i componenti misurano la parte visibile; spec di contratto in `contract_spec` (pane 40x20 su schermo 16x6 uguale al pane 16x6) |
| RC-OVL-1 | medium | Palette: con una label letta in locale C o come byte il draw e il filtro sollevano; con Shell l'app resta bloccata nella schermata d'errore | `components/palette.rb:148` | corretto (ICH-351, PR #33, `c92b26c`): `Palette#filtered` e `Palette#draw_rows` passano `command[:label].to_s` da `Ansi.utf8`, come la List. I byte BINARY e US-ASCII si leggono come UTF-8 e i byte non validi diventano U+FFFD, nel draw e nel filtro; il filtro ignora maiuscole e minuscole anche sulle lettere accentate. I comandi restano gli oggetti dell'app, anche con una label `Pathname`: `filtered` e Invio restituiscono lo stesso hash (decisioni nel commento su ICH-351). La query non passa da `Ansi.utf8`: `TextInput#sanitize` la restituisce già in UTF-8. Il README elenca `Palette` fra i componenti che disegnano il testo letto come byte. Dalla review: la spec cerca «�» nella label con il byte non valido e controlla con `equal` il comando restituito da Invio, perché due mutanti passavano. Tab e codici ANSI nelle label restano a ICH-409 e ICH-204 |
| RC-OVL-2 | medium | Toast chiuso con un click: il focus salta al primo pane e i tasti successivi agiscono sul componente sbagliato | `components/toast.rb:18` | corretto (PR #51, `cd0809f`: `ControllerHelpers#commit_render_artifacts` ricorda il focus del layout e il pane che lo aveva prima; quando il pane a fuoco sparisce e nello stesso draw non compare nessuna fermata di Tab nuova (il pane di un componente `open?`, come un Toast, anche reso da un metodo del controller, non conta; una voce del `focus_ring` senza componente conta), il focus torna al pane di prima, se è rimasto sullo schermo, altrimenti vale Charming: primo pane. Cambia solo lo scope del layout. 18 mutanti fermati su 18. Limiti: memoria di un solo livello; la memoria vive con il controller; con Tab «prima» è l'ultimo pane attraversato; un Toast che lascia il posto a un'altra notifica sullo stesso slot tiene il focus) |
| RC-VIS-2 | medium | Audio: un'etichetta letta come byte o in locale C solleva Encoding::CompatibilityError al draw | `components/audio.rb:45` | corretto (ICH-349, PR #32, `5424296`): `Audio#draw` passa `label.to_s` da `Ansi.utf8` prima di unirlo al glifo. I byte BINARY e US-ASCII si leggono come UTF-8 e i byte non validi diventano U+FFFD. `label` restituisce ancora l'oggetto dell'app, anche un `Pathname` (decisione nel commento su ICH-349). Il README elenca `Audio` fra i componenti che disegnano il testo letto come byte. Gli SGR dentro l'etichetta restano testo: li tratta ICH-407 |
| RC-VIS-3 | medium | Image: il fallback arriva a ratatui senza conversione: con i byte solleva TypeError, con l'ANSI mostra frammenti di escape | `components/image.rb:54` | corretto (ICH-348, PR #31, `5a47e09`): `Image#draw` passa il fallback da `Ansi.text` prima di darlo al Paragraph di ratatui, con `wrap: true` come prima. I byte BINARY e US-ASCII si leggono come UTF-8, i byte non validi diventano U+FFFD, gli SGR diventano stile e i tab arrivano alla colonna 8. Vale anche per il fallback con `NO_COLOR` su un terminale Kitty. Come in Paragraph, un tab occupa le sue colonne prima dell'a capo: `a\t\nb` a larghezza 4 mostra `b` sulla terza riga, prima sulla seconda. Dalla review: l'esempio di `NO_COLOR` usa un fallback in byte, perché una conversione fatta solo senza Kitty passava la suite; il README promette il testo letto come byte, non ogni testo non UTF-8. Fuori dalla PR, poi chiusi: l'SGR dentro un grafema decomposto (PR #37) e il carattere senza mapping UTF-8 (ICH-353, PR #35) |
| RC-CORE-7 | low | Una view senza draw fa uscire l'app invece di mostrare l'ErrorScreen | `patches.rb:77` | aperto (ICH-377) |
| RC-CORE-8 | low | SGR 58/59 (colore della sottolineatura) non riconosciuto: i parametri diventano blink, dim, reset o colori | `ansi.rb:113` | corretto (ICH-346, PR #29, `e775ce7`): il 58 passa da `extended_color` come 38 e 48 (tabella `EXTENDED`) e scrive `underline_color` nello stato SGR e nello `Style`; il 59 lo azzera, e lo azzera anche il reset `0`. Lo stato SGR ha un campo in più: la cache delle righe del Viewport usa lo stato intero come chiave, e un esempio in `viewport_spec` lo fissa (dalla review: una chiave senza `underline_color` passava la suite). La forma con i due punti (`\e[58:5:31m`) resta fuori: punto 16 di [punti-aperti.md](punti-aperti.md) |
| RC-CORE-9 | low | La cache di Theme cresce senza limiti e non si invalida mai | `theme.rb:15` | aperto (ICH-379) |
| RC-CORE-10 | low | renderer_spec non verifica che i body con solo draw e i componenti annidati ricevano il ClippedFrame | `spec/renderer_spec.rb:12` | corretto (ICH-333, PR #17, `11be268`: tre esempi in `renderer_spec`. Un `double(draw: nil)` controlla con `have_received(:draw).with(an_instance_of(ClippedFrame), anything)` che i body con solo draw e i componenti passati a `render_widget` ricevano il `ClippedFrame`; un rect con `y: 2, height: -1` in un buffer di 3 righe viene saltato. Con `y: 0`, o con un buffer di 2 righe, `Rect#intersects?` è già falso e il controllo sull'altezza non si raggiunge. Ognuna delle tre mutazioni fa fallire il suo esempio, senza panic) |
| RC-CORE-11 | low | ansi_spec non fissa né il colore 37 né il reset con SGR vuoto | `spec/ansi_spec.rb:21` | corretto (ICH-344, PR #28, `1d4a196`): solo spec in `ansi_spec`. `\e[37mx` deve dare `:gray`; un esempio nuovo vuole che `\e[m` tolga colore, sfondo e grassetto (`\e[31mr\e[mp` e `\e[1;31;42mr\e[mp`). Quattro mutazioni di `ansi.rb` falliscono ciascuna in un solo esempio: `BASIC[7]` `:white`, `30..36`, riga `codes = [0]` tolta, `[0]` → `[39]`. L'ultima viene dalla review: con il solo `\e[31m` un reset del solo colore del testo passava |
| RC-CORE-12 | low | backend_spec accetta un hover tradotto come drag del tasto sinistro | `spec/backend_spec.rb:104` | corretto (ICH-374, PR #54, `c7abc74`: solo spec. Con `mouse_motion :all` l'esempio del `moved` controlla anche `drag?` false e `button_name` `:release`; dopo `enable_mouse_tracking` senza argomento lo stesso hover torna `nil`. 8 mutanti fermati su 8, anche quelli che ignorano `motion:` o cambiano il default in `:all`. Equivalente: `!= :drag` al posto di `== :all`, perché Charming accetta solo `:drag` e `:all`) |
| RC-CORE-13 | low | Backend::Size: i rami Hash e passthrough sono codice morto | `backend.rb:180` | aperto (ICH-378) |
| RC-DEP-5 | low | "Result.changed non serve handler" regge solo finché Charming non usa il tipo riservato: con on_change, come Charming annuncia, sei componenti sollevano a ogni tasto | `README.md:189` | aperto (ICH-417; plausibile, non riproducibile qui) |
| RC-ENV-6 | low | examples/animation: se il terminale ha 0 colonne all'avvio, la view solleva ArgumentError e lo schermo resta vuoto anche dopo il resize, finché non si preme un tasto | `examples/animation/app.rb:19` | aperto (ICH-387; prova solo dell'agente) |
| RC-GEN-6 | low | I generatori scrivono in qualsiasi cartella con un *.gemspec: nel checkout di ratacharm, generate screen lascia 6 file e rompe la suite | `generators/screen_generator.rb:11` | aperto (ICH-381) |
| RC-GEN-7 | low | L'app generata, impacchettata come gem, va in crash all'avvio: il gemspec esclude i .keep e Zeitwerk rifiuta app/components (fix di GEN-01 incompleto) | `generators/templates/app/root_file.template:15` | aperto (ICH-380) |
| RC-GEN-9 | low | Test: togliere `**super` dai pane del layout generato passa la suite dell'area, ma i componenti degli screen non ricevono più i click | `generators/templates/layout/sidebar/application_layout.rb.template:10` | corretto (ICH-383, PR #14, `c5205e4`: un esempio della boot spec nell'app generata della prova end-to-end si aspetta da `Layouts::ApplicationLayout#panes` le chiavi `[:sidebar, :counter]` e per `:counter` il rettangolo di `content_area`; il mutante senza `**super` dà `[:sidebar]`, quello che non sposta il pane dà `x=0 y=0 w=80 h=24`) |
| RC-GEN-10 | low | Seguendo il Quick start (root "home#show") e poi generate layout, la sidebar mostra "Home" due volte | `README.md:54` | aperto (ICH-385) |
| RC-GEN-11 | low | Test: togliere `Ratacharm::View::RESERVED` dal controllo di generate screen passa la suite; `generate screen panes` torna accettato e lo screen solleva ArgumentError | `spec/generators_spec.rb:79` | corretto (ICH-328, PR #14, `c5205e4`: `panes` nella lista della spec, con «panes is a Ratacharm::View method»; il mutante senza `RESERVED` fallisce) |
| RC-GEN-12 | low | Test: togliere il binding ctrl+t dal chrome di generate layout passa la suite dell'area | `spec/cli_spec.rb:82` | corretto (ICH-384, PR #14, `c5205e4`: la spec di generate layout si aspetta `key "ctrl+t", :open_theme_palette, scope: :global` nell'ApplicationController; falliscono sia il mutante senza binding sia quello senza `scope: :global`) |
| RC-GEN-13 | low | Gli errori della CLI indicano ancora comandi `charming` ("Run `charming db:install sqlite3` first"): correzione di CLI-1 parziale | `cli.rb:26` | aperto (ICH-382) |
| RC-GEN-14 | low | examples/audio scrive /tmp/ratacharm-chime.wav con un nome fisso al caricamento: un secondo utente riceve Errno::EACCES | `examples/audio/app.rb:19` | aperto (ICH-386) |
| RC-GEN-15 | low | Test: `ratacharm new NAME --force` non ha test; se Ratacharm::CLI#new_app ignora --force, la suite passa | `spec/cli_spec.rb:22` | corretto (ICH-331, PR #14, `c5205e4`: un secondo `new demo` esce con 1 e «File already exists», con `--force` esce con 0; il mutante `force = false` fallisce) |
| RC-HOS-6 | low | Viewport conta i caratteri di controllo come colonne: righe vuote fantasma con wrap e scroll orizzontale oltre il testo | `components/viewport.rb:185` | aperto (ICH-401) |
| RC-INP-6 | low | Form: un help: che non è una String fa sollevare TypeError al draw | `components/form.rb:260` | aperto (ICH-388) |
| RC-INP-7 | low | Form: con un Select senza opzioni, invio non avanza né invia | `components/select.rb:133` | aperto (ICH-392) |
| RC-INP-8 | low | Select chiuso perde lo stile di un'etichetta ListItem, contro il commento della classe | `components/select.rb:156` | aperto (ICH-393) |
| RC-INP-9 | low | TextInput senza focus: un valore largo quanto il pane si vede senza il primo carattere | `components/text_input.rb:138` | aperto (ICH-396) |
| RC-INP-10 | low | Nell'esempio del commento di Select il pane si chiama color ma il componente è color_select | `components/select.rb:26` | aperto (ICH-394) |
| RC-INP-11 | low | Spec di Select: nessun test per il click oltre l'ultima opzione e per il Clear sotto la tendina | `components/select.rb:80` | corretto (ICH-367, PR #45, `4dc79a0`: due esempi in `select_spec.rb`, `lib/` non cambia. Il click cade sulla prima riga oltre l'ultima opzione; la tendina è disegnata sopra un fondo di «X» e le righe sotto la lista conservano il fondo. 6 mutanti fermati su 6) |
| RC-INP-12 | low | Spec del Form: nessun test per il primo campo dopo una nota, per il paste su un campo senza testo e per il click oltre le opzioni di Form::Multiselect | `components/form.rb:56` | corretto (ICH-368, PR #46, `39ba158`: quattro esempi in `form_spec.rb`, `lib/` non cambia. Il Form con due note in testa ha due campi; il paste percorre un campo per ognuno dei sei tipi incorporati: arriva a TextInput, TextArea e Autocomplete, restituisce handled anche se l'input risponde submitted, e restituisce handled su Select, Confirm e Multiselect; due componenti su misura con `value` fissano che il Form decide con `respond_to?(:handle_paste)` e non con la classe o con `cursor`; il click cade su tutte e due le righe oltre le opzioni e poi sull'ultima opzione; un Form senza campi ha `active_index` 0. 27 mutanti fermati su 27) |
| RC-INP-13 | low | Spec di MultiSelectList: le etichette ListItem (riga 63) non vengono mai eseguite | `components/multi_select_list.rb:63` | aperto (ICH-413) |
| RC-INP-14 | low | Codice morto in Editing#follow: la guardia su size non scatta mai | `components/text_input.rb:70` | aperto (ICH-397) |
| RC-MVC-8 | low | Il layout di prova salta gli slot che hanno il nome di un metodo aggiunto a Object da una libreria (GEN-10) | `controller_helpers.rb:54` | corretto (ICH-361, PR #40, `51bdd82`: `ratacharm_layout_slots` salta lo slot solo se `View.reads_over_object?(probe.class, name)` è falso, quindi legge gli slot sopra i pubblici che una libreria aggiunge a `Object`. Il lettore del layout di prova ha la forma di quello della View (argomenti, keyword e blocco vanno al metodo nascosto) e con uno slot nil legge l'assign della view, come `ratacharm_compose`. I metodi propri del layout, anche da un modulo incluso, vincono nel probe e nel layout finale) |
| RC-MVC-9 | low | Il lettore degli assign passa le keyword al metodo nascosto come Hash posizionale | `view.rb:74` | corretto (ICH-362, PR #40, `51bdd82`: il lettore di `read_over_object` prende `*args, **kwargs, &block` e chiama `super(*args, **kwargs, &block)`; senza argomenti, keyword e blocco legge l'assign. Spec: `warn(..., category: :deprecated)` e un metodo con sole keyword su `Object`. Limite: il lettore è un frame in più per `warn(uplevel:)` e `caller`) |
| RC-MVC-10 | low | Uno slot :palette dell'app sostituisce quello di Shell e ctrl+p solleva NoMethodError | `shell.rb:32` | corretto (ICH-358, PR #39, `d0739b7`: rinomina, non errore chiaro. Lo slot, lo scope di focus e gli handler di Shell passano da `:palette` a `:ratacharm_palette`, e una schermata può dichiarare il suo `slot(:palette)`. I metodi pubblici di Shell non cambiano. Spec in `shell_spec`: schermata con `slot(:palette)` di colori, ctrl+p apre la palette e invio sceglie ancora il colore) |
| RC-MVC-11 | low | type con "\n" inietta il carattere invece di Invio e l'a capo si perde | `test_helper.rb:104` | corretto (ICH-323, PR #10, `8f78d32`: `"\n"`, `"\r"` e `"\t"` stanno in `CODES`, quindi `type`, `keystroke` e `key_event` mandano Invio e Tab) |
| RC-MVC-12 | low | Ogni run_app resta in memoria fino alla fine del processo | `test_helper.rb:86` | corretto (ICH-319, PR #8, `0a97bc1`: `run_app` usa `HeadlessRuntime`, con `install_exit_hook` vuoto) |
| RC-MVC-13 | low | Nessuna spec copre il timeout: di run_app | `test_helper.rb:85` | corretto (ICH-321, PR #9, `4bea589`: spec in `test_helper_spec` con ctrl+c associato e `timeout: 0.2`, anche sull'ErrorScreen, protetta da un thread con `join` a tempo) |
| RC-MVC-14 | low | La spec di GEN-10 copre solo i metodi definiti su Object, non quelli aggiunti con un modulo (try) | `spec/view_spec.rb:26` | corretto (ICH-359, PR #40, `51bdd82`: spec in `view_spec` con `try` scritto in Ruby e `public_call` scritto in C, mescolati in `Object` da un modulo. Dopo ICH-209 il solo `try` in Ruby non ferma il mutante `owner != Object`, perché `ruby_method?` controlla anche il file sorgente: lo ferma il metodo in C) |
| RC-MVC-15 | low | Nessuna spec disegna sotto un Ratacharm::Layout un body che risponde solo a draw | `controller_helpers.rb:34` | corretto (ICH-356, PR #38, `6be08a3`: solo un esempio in `layout_spec`. Un `Object` con solo `draw`, sotto l'`AppLayout` della spec, è il body della risposta, riceve tutto il frame 20x2 e disegna senza la barra laterale. Fanno fallire l'esempio `respond_to?(:draw)` e `return view unless layout` in `ratacharm_compose`, e `respond_to?(:draw)` in `ratacharm_sync_view`) |
| RC-NAV-4 | low | Viewport follow: dopo un log svuotato o accorciato non segue più, anche se at_bottom? è true | `components/viewport.rb:141` | aperto (ICH-399) |
| RC-NAV-5 | low | Tree.new(nodes: nil) solleva NoMethodError; il Tree di Charming accetta nil | `components/tree.rb:171` | aperto (ICH-391) |
| RC-NAV-7 | low | Test: nessuna spec clicca una riga di Table o Tree scrollati; un click che ignora l'offset passa tutta la suite. Per la List (`list.rb:88`) la suite dell'area passa, e la suite completa ferma la mutazione solo con due spec indirette (`filepicker_spec.rb:252`, `multi_select_list_spec.rb:113`) | `components/table.rb:133` | corretto (ICH-339, PR #25, `8464b17`): solo spec in `list_spec`, `table_spec` e `tree_spec`; ognuna va in fondo con `end`, disegna e clicca la prima riga visibile. Ogni mutazione che ignora l'offset fa fallire la sua spec, e per la List basta `list_spec` |
| RC-NAV-8 | low | Test: viewport.rb:275 (Span in plain) non è mai eseguita; se la si cancella si ottiene TypeError e la suite passa | `components/viewport.rb:275` | aperto (ICH-400) |
| RC-NAV-9 | low | Test: i bordi delle colonne nel click sull'header non sono testati; togliere le colonne di spazio passa la suite | `components/table.rb:160` | aperto (ICH-410) |
| RC-NAV-10 | low | Test: la spec «esaustiva» della Scrollbar copre 3 configurazioni; quattro mutazioni realistiche passano la suite | `components/scrollbar.rb:152` | aperto (ICH-416) |
| RC-NAV-11 | low | Test: l'off-by-one di rewind in List, Table e Tree passa la suite (end + up fa scorrere la finestra) | `components/list.rb:146` | corretto (ICH-340, PR #25, `8464b17`): solo spec in `list_spec`, `table_spec` e `tree_spec`; con le righe che riempiono esattamente il pane fanno `end`, draw, `up`, draw e confrontano la finestra disegnata. `<` in `list.rb` e `tree.rb` e `>` in `table.rb` fanno fallire la spec del componente |
| RC-NAV-12 | low | Test: column: insieme a wrap: true non è testato; senza il clamp le righe a capo perdono le prime colonne | `components/viewport.rb:142` | aperto (ICH-398) |
| RC-NAV-13 | low | Test: lo scorrimento indietro di Tabs quando i titoli stanno esattamente nel pane non è testato (< passa la suite) | `components/tabs.rb:96` | aperto (ICH-412) |
| RC-NAV-14 | low | Test: l'ordinamento della Table con decimali e il terzo toggle sulla stessa colonna non sono testati | `components/table.rb:189` | aperto (ICH-411) |
| RC-NAV-15 | low | Test: un nodo del Tree con children: [] non è testato; trattarlo come ramo passa la suite | `components/tree.rb:181` | aperto (ICH-390) |
| RC-OVL-4 | low | Tab persi in Modal, Toast, HelpOverlay, EmptyState, Palette e nel titolo di Block; un tab nella StatusBar nasconde il segmento di destra | `components/modal.rb:72` | aperto (ICH-409) |
| RC-OVL-5 | low | Block attorno a una View semplice è una fermata di Tab che non prende tasti | `components/block.rb:74` | aperto (ICH-408) |
| RC-OVL-7 | low | Modal: tre mutazioni realistiche passano la suite dell'area (direzione della rotella, clamp dello scroll nel draw, confine del padding) | `components/modal.rb:65` | corretto (ICH-336, PR #20, `7d5f2e9`): solo spec in `modal_spec.rb`; la rotella parte da metà messaggio, un messaggio callable si accorcia dopo «end», un box con `height: 6` è confrontato riga per riga. Ogni mutazione fa fallire la sua spec |
| RC-OVL-8 | low | Calendar: nessuna spec copre il limite della colonna (weekday > 6) | `components/calendar.rb:129` | aperto (ICH-414) |
| RC-OVL-9 | low | Sidebar: un title: non String (per esempio un Symbol) solleva TypeError a ogni draw | `components/sidebar.rb:31` | aperto (ICH-389) |
| RC-VIS-4 | low | Progressbar: il gradient ignora Charming::UI::ColorSupport.level e manda sempre colori a 24 bit | `components/progressbar.rb:83` | aperto (ICH-403) |
| RC-VIS-5 | low | Chart: etichette e lettura arrotondate a 2 decimali danno 0 per dati piccoli e '-0' per negativi piccoli | `components/chart.rb:148` | aperto (ICH-406) |
| RC-VIS-6 | low | Spinner: i frame personalizzati letti come byte spariscono, ma il README promette che Spinner disegna testo non UTF-8 | `components/spinner.rb:51` | corretto (ICH-350, PR #32, `5424296`): `Spinner#line` passa il frame da `Ansi.utf8`, come già l'etichetta. I byte BINARY e US-ASCII si leggono come UTF-8 e i byte non validi diventano U+FFFD. `frame` e `frames` restituiscono ancora le stringhe dell'app: la conversione resta nel disegno. Dal verify: in locale C `File.read(...).split` solleva `ArgumentError` sui byte alti prima di arrivare a Spinner; i frame in byte arrivano da `File.readlines` |
| RC-VIS-7 | low | Timer, Stopwatch, Spinner, Gauge e Audio mostrano come testo gli escape di un'etichetta con lo stile di Charming | `components/timer.rb:43` | aperto (ICH-407) |
| RC-VIS-8 | low | Chart: un valore solo, o una serie costante, oltre 2**53 non si disegna, perché l'allargamento di ±1 si perde nei Float | `components/chart.rb:189` | aperto (ICH-405) |
| RC-VIS-9 | low | L'esempio nel commento di Paragraph usa Paragraph senza namespace e nel controller dà NameError | `components/paragraph.rb:17` | aperto (ICH-395) |
| RC-VIS-10 | low | chart_spec non intercetta tre mutazioni realistiche di Chart: base delle barre con dataset misti, guardia sui limiti degeneri, '2.0' → '2' | `spec/components/chart_spec.rb:138` | aperto (ICH-404) |
| RC-VIS-11 | low | image_spec non intercetta un'Image che disegna sotto il pane quando questo è più basso di rows (regressione di IMG-2) | `spec/components/image_spec.rb:28` | aperto (ICH-415) |
| RC-VIS-12 | low | progressbar_spec non intercetta un gradient con una cella in più (round invece di floor) | `spec/components/progressbar_spec.rb:83` | aperto (ICH-402) |

## Altre issue

| ID | Gravità | Bug | File | Stato |
|---|---|---|---|---|
| ICH-209 | low | `generate screen` accetta nomi il cui codice generato fallisce: privati di ogni oggetto che la View non legge (`initialize_copy`, `singleton_method_added`), accessor `<nome>_state` che sostituisce un metodo di `Charming::Controller` (`with_dispatch`, `component`), metodi pubblici che una gem aggiunge a `Kernel` (`View.new` solleva). `active_record` era già rifiutato | `generators/screen_generator.rb:21`, `view.rb:24` | corretto (PR #23, `eb21abb`: `generate screen` rifiuta i privati con `Object.private_method_defined?` e senza `View.kernel_private?` (dalla PR #40 `View.object_private?`), e gli accessor che `Charming::Controller` ha già; `View.ruby_method?` riserva solo i metodi senza file o in `<internal:`. Limite: un alias o un metodo C che una gem aggiunge a `Kernel` resta riservato) |
| ICH-589 | low | Dopo un tasto e un resize visto da inattivo, il primo tasto resta non letto finché non arriva un altro byte (`q` non chiude l'app): crossterm 0.29 restituisce il suo resize in coda e, con epoll edge-triggered, non rilegge il tty | `backend.rb:99` | corretto (PR #24, `c758b05`: `Backend#poll` prende la `winsize` di riferimento alla prima attesa, la confronta intera con `TIOCGWINSZ`, pixel compresi, e al cambio chiama subito `poll_now(0.0)`, così crossterm consuma il suo resize mentre nessun tasto aspetta. Limite: un tasto entro circa 50 ms dal resize, o un resize che torna alla dimensione di prima entro 50 ms) |
| ICH-629 | medium | Toast su un'area che esce dallo schermo: il box disegnato e il bersaglio del mouse non coincidono, e un click sul box preme il componente sotto. `Toast#rect` ancora il box sull'area intera, il draw sulla parte visibile | `components/toast.rb:66` | corretto (PR #27, `2e4083e`: `Toast#rect` taglia l'area con `Component.visible_area(area, @screen_area)` e poi ancora il box; lo schermo arriva dal controller in `ControllerHelpers#ratacharm_sync_view` e nel probe di `ratacharm_layout_slots`, prima della lettura dei pane; il draw ancora nell'area già tagliata sul frame. Limite: un Toast figlio di un `Block` non riceve lo schermo, e `rect` porta solo l'origine negativa a 0) |
| ICH-687 | low | Con `Charming::Shell::Sidebar` il click su un'opzione di una tendina aperta sopra le route va alla route: l'app naviga e il campo resta sul valore vecchio. `Controller#mouse_response` di Charming chiede alla sidebar prima dei bersagli, per nome (`:sidebar`, con `find`) | `controller_helpers.rb:164` (charming `controller.rb:337`) | corretto (PR #48, `af030e8`: `ControllerHelpers#mouse_response` chiede alla sidebar di Charming solo quando il bersaglio `:sidebar` è l'ultimo sotto il click, con lo stesso `rfind` di `ComponentDispatch`; altrimenti decidono i bersagli. Vale per ogni bersaglio sopra la sidebar: tendina aperta, Toast, dialog. Con la palette di Charming aperta e senza la sidebar di Charming passa a Charming come prima. Tolta la voce dei «Known limits». Spec end to end per tendina aperta, chiusa e route non coperta, spec della palette di Charming con `render`. Dopo la review la spec della tendina aperta gira anche con la palette di Charming inclusa e chiusa, e due spec su `dispatch_mouse` coprono un dialog sopra le route e un click fuori da ogni bersaglio. 8 mutanti fermati su 9, il nono, senza la guardia sulla sidebar, è equivalente. `Shell::DrawsPalette#mouse_response` resta, ma nessuna spec lo distingue più dal metodo nuovo. Limite accettato: il bersaglio viene da `ComponentDispatch#mouse_target_for_event`, privato in Charming (`send`); una copia del `rfind` potrebbe divergere in silenzio, una rinomina fa fallire le spec e ogni evento del mouse) |
| ICH-202 | low | Un click destro o centrale su un'opzione aperta di Select o su un suggerimento di Autocomplete la sceglie, e dentro un Form diventa il valore del campo | `components/select.rb:92`, `components/autocomplete.rb:148` | corretto (PR #50, `e64d301`: Select ignora ogni click non sinistro, aperto o chiuso, come Button; Autocomplete ignora i click non sinistri sui suggerimenti prima di `clamp_selection`, così l'evidenziazione non si sposta e un invio dopo non sceglie la riga cliccata; la riga del testo sposta ancora il cursore con ogni tasto, come TextInput. Il click ignorato restituisce `nil`. 8 mutanti fermati su 8. Limite: `Form::Confirm`, `Form::Multiselect`, List, Table, Tree, Tabs e altri componenti reagiscono ancora a ogni tasto) |
