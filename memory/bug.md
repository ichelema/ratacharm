# Bug

Stato: `aperto`, `corretto` (nel repo dal commit del 2026-10-25), `limite` (noto e
documentato). "e2e" = riprodotto con il runtime reale sul terminale di test. I percorsi
`scratchpad/...` erano nello scratchpad della sessione `b5d4f5ed` e possono non esistere più.

## Fondamenta (corrette da me nella copia di lavoro)

| ID | Bug | File | Stato |
|---|---|---|---|
| ENV-1 | `Gemfile` con path Windows assoluto: `bundle install` fallisce su Linux | `Gemfile` | corretto (nel repo) |
| ENV-2 | `exe/ratacharm` tracciato come `100644`: non eseguibile in un clone Linux | `exe/ratacharm` | corretto (bf1967b: modo `100755`) |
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
| SLOT-1 | un pane di layout con il nome di un metodo (`format`, `sleep`, `display`) viene chiamato come componente (INT-19) | `controller_helpers.rb` | corretto (`app_slot?`) |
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
| DRAW-7 | un componente disegnato su un'area negativa o con origine negativa solleva un errore (StatusBar, EmptyState, HelpOverlay, Image, Sparkline, TextInput/TextArea) | `component.rb`, `text_input.rb`, `text_area.rb` | corretto (`Component::NonNegativeArea`) |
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
`render_match` non fanno lo scrub (parità con i matcher di Charming); click destro o
centrale su un suggerimento di Autocomplete o su un'opzione di Select la sceglie; nomi di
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
