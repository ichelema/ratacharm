# Bug aperti e limiti accettati

Qui stanno solo i bug ancora aperti e i limiti accettati che nessun altro file riporta. Quando un
bug è corretto, la sua riga esce: causa e correzione restano in git, nella PR, in Linear e in
Hindsight. Un limite che resta dopo la correzione va in «Limiti accettati». Le issue aperte fuori
dalla revisione completa sono in [piano.md](piano.md), i limiti per gli utenti della gem in
«Known limits» del [README](../README.md).

## Revisione completa del 2026-11-06: bug aperti

Scenario, prova e correzione proposta di ogni riga sono in
[REPORT_REVIEW.md](../REPORT_REVIEW.md), con lo stesso ID senza il prefisso RC-.

| ID | Gravità | Bug | File | Stato |
|---|---|---|---|---|
| RC-ENV-3 | medium | crossterm accende sempre ?1003h (ogni movimento del mouse): coalesce_input smette di scartare le ripetizioni e all'uscita restano report del mouse nella shell (MOUSE-2 incompleto) | `backend.rb:119` | aperto (ICH-375, PR #55) |
| RC-ENV-5 | medium | Renderer#invalidate e Backend#clear non fanno nulla: dopo un resize che torna alla stessa dimensione, o un SIGCONT, lo schermo non viene ridisegnato; Charming invece lo pulisce e lo ridipinge | `renderer.rb:23` | aperto (ICH-376; prova solo dell'agente) |
| RC-CORE-7 | low | Una view senza draw fa uscire l'app invece di mostrare l'ErrorScreen | `patches.rb:77` | aperto (ICH-377) |
| RC-CORE-9 | low | La cache di Theme cresce senza limiti e non si invalida mai | `theme.rb:15` | aperto (ICH-379) |
| RC-CORE-13 | low | Backend::Size: i rami Hash e passthrough sono codice morto | `backend.rb:180` | aperto (ICH-378) |
| RC-DEP-5 | low | "Result.changed non serve handler" regge solo finché Charming non usa il tipo riservato: con on_change, come Charming annuncia, sei componenti sollevano a ogni tasto | `README.md:189` | aperto (ICH-417; plausibile, non riproducibile qui) |
| RC-ENV-6 | low | examples/animation: se il terminale ha 0 colonne all'avvio, la view solleva ArgumentError e lo schermo resta vuoto anche dopo il resize, finché non si preme un tasto | `examples/animation/app.rb:19` | aperto (ICH-387; prova solo dell'agente) |
| RC-GEN-6 | low | I generatori scrivono in qualsiasi cartella con un *.gemspec: nel checkout di ratacharm, generate screen lascia 6 file e rompe la suite | `generators/screen_generator.rb:11` | aperto (ICH-381) |
| RC-GEN-7 | low | L'app generata, impacchettata come gem, va in crash all'avvio: il gemspec esclude i .keep e Zeitwerk rifiuta app/components (fix di GEN-01 incompleto) | `generators/templates/app/root_file.template:15` | aperto (ICH-380) |
| RC-GEN-10 | low | Seguendo il Quick start (root "home#show") e poi generate layout, la sidebar mostra "Home" due volte | `README.md:54` | aperto (ICH-385) |
| RC-GEN-13 | low | Gli errori della CLI indicano ancora comandi `charming` ("Run `charming db:install sqlite3` first"): correzione di CLI-1 parziale | `cli.rb:26` | aperto (ICH-382) |
| RC-GEN-14 | low | examples/audio scrive /tmp/ratacharm-chime.wav con un nome fisso al caricamento: un secondo utente riceve Errno::EACCES | `examples/audio/app.rb:19` | aperto (ICH-386) |
| RC-HOS-6 | low | Viewport conta i caratteri di controllo come colonne: righe vuote fantasma con wrap e scroll orizzontale oltre il testo | `components/viewport.rb:185` | aperto (ICH-401) |
| RC-INP-6 | low | Form: un help: che non è una String fa sollevare TypeError al draw | `components/form.rb:260` | aperto (ICH-388) |
| RC-INP-7 | low | Form: con un Select senza opzioni, invio non avanza né invia | `components/select.rb:133` | aperto (ICH-392) |
| RC-INP-8 | low | Select chiuso perde lo stile di un'etichetta ListItem, contro il commento della classe | `components/select.rb:156` | aperto (ICH-393) |
| RC-INP-9 | low | TextInput senza focus: un valore largo quanto il pane si vede senza il primo carattere | `components/text_input.rb:138` | aperto (ICH-396) |
| RC-INP-10 | low | Nell'esempio del commento di Select il pane si chiama color ma il componente è color_select | `components/select.rb:26` | aperto (ICH-394) |
| RC-INP-13 | low | Spec di MultiSelectList: le etichette ListItem (riga 63) non vengono mai eseguite | `components/multi_select_list.rb:63` | aperto (ICH-413) |
| RC-INP-14 | low | Codice morto in Editing#follow: la guardia su size non scatta mai | `components/text_input.rb:70` | aperto (ICH-397) |
| RC-NAV-4 | low | Viewport follow: dopo un log svuotato o accorciato non segue più, anche se at_bottom? è true | `components/viewport.rb:141` | aperto (ICH-399) |
| RC-NAV-5 | low | Tree.new(nodes: nil) solleva NoMethodError; il Tree di Charming accetta nil | `components/tree.rb:171` | aperto (ICH-391) |
| RC-NAV-8 | low | Test: viewport.rb:275 (Span in plain) non è mai eseguita; se la si cancella si ottiene TypeError e la suite passa | `components/viewport.rb:275` | aperto (ICH-400) |
| RC-NAV-9 | low | Test: i bordi delle colonne nel click sull'header non sono testati; togliere le colonne di spazio passa la suite | `components/table.rb:160` | aperto (ICH-410) |
| RC-NAV-10 | low | Test: la spec «esaustiva» della Scrollbar copre 3 configurazioni; quattro mutazioni realistiche passano la suite | `components/scrollbar.rb:152` | aperto (ICH-416) |
| RC-NAV-12 | low | Test: column: insieme a wrap: true non è testato; senza il clamp le righe a capo perdono le prime colonne | `components/viewport.rb:142` | aperto (ICH-398) |
| RC-NAV-13 | low | Test: lo scorrimento indietro di Tabs quando i titoli stanno esattamente nel pane non è testato (< passa la suite) | `components/tabs.rb:96` | aperto (ICH-412) |
| RC-NAV-14 | low | Test: l'ordinamento della Table con decimali e il terzo toggle sulla stessa colonna non sono testati | `components/table.rb:189` | aperto (ICH-411) |
| RC-NAV-15 | low | Test: un nodo del Tree con children: [] non è testato; trattarlo come ramo passa la suite | `components/tree.rb:181` | aperto (ICH-390) |
| RC-OVL-4 | low | Tab persi in Modal, Toast, HelpOverlay, EmptyState, Palette e nel titolo di Block; un tab nella StatusBar nasconde il segmento di destra | `components/modal.rb:72` | aperto (ICH-409) |
| RC-OVL-5 | low | Block attorno a una View semplice è una fermata di Tab che non prende tasti | `components/block.rb:74` | aperto (ICH-408) |
| RC-OVL-8 | low | Calendar: nessuna spec copre il limite della colonna (weekday > 6) | `components/calendar.rb:129` | aperto (ICH-414) |
| RC-OVL-9 | low | Sidebar: un title: non String (per esempio un Symbol) solleva TypeError a ogni draw | `components/sidebar.rb:31` | aperto (ICH-389) |
| RC-VIS-4 | low | Progressbar: il gradient ignora Charming::UI::ColorSupport.level e manda sempre colori a 24 bit | `components/progressbar.rb:83` | aperto (ICH-403) |
| RC-VIS-5 | low | Chart: etichette e lettura arrotondate a 2 decimali danno 0 per dati piccoli e '-0' per negativi piccoli | `components/chart.rb:148` | aperto (ICH-406) |
| RC-VIS-7 | low | Timer, Stopwatch, Spinner, Gauge e Audio mostrano come testo gli escape di un'etichetta con lo stile di Charming | `components/timer.rb:43` | aperto (ICH-407) |
| RC-VIS-8 | low | Chart: un valore solo, o una serie costante, oltre 2**53 non si disegna, perché l'allargamento di ±1 si perde nei Float | `components/chart.rb:189` | aperto (ICH-405) |
| RC-VIS-9 | low | L'esempio nel commento di Paragraph usa Paragraph senza namespace e nel controller dà NameError | `components/paragraph.rb:17` | aperto (ICH-395) |
| RC-VIS-10 | low | chart_spec non intercetta tre mutazioni realistiche di Chart: base delle barre con dataset misti, guardia sui limiti degeneri, '2.0' → '2' | `spec/components/chart_spec.rb:138` | aperto (ICH-404) |
| RC-VIS-11 | low | image_spec non intercetta un'Image che disegna sotto il pane quando questo è più basso di rows (regressione di IMG-2) | `spec/components/image_spec.rb:28` | aperto (ICH-415) |
| RC-VIS-12 | low | progressbar_spec non intercetta un gradient con una cella in più (round invece di floor) | `spec/components/progressbar_spec.rb:83` | aperto (ICH-402) |

## Limiti accettati

- Terminale: una scrittura parziale su un tty vero durante `init_terminal` non è gestita (ICH-373).
- ErrorScreen: durante l'errore un resize non la ricentra (ICH-338). Se fallisce dopo un draw che
  ha registrato un'immagine, la trasmissione dell'immagine va persa (ICH-372).
- Focus dopo un pane sparito (ICH-371): la memoria è di un solo livello e vive con il controller;
  con Tab il pane «di prima» è l'ultimo attraversato.
- Mouse sopra la sidebar di Charming (ICH-687): il bersaglio viene da
  `ComponentDispatch#mouse_target_for_event`, privato in Charming. Una rinomina fa fallire le spec.
- Toast figlio di un `Block`: non riceve lo schermo, e `rect` porta solo l'origine negativa a 0
  (ICH-629).
- TextInput con `masked`: un segno combinante o uno ZWJ digitato non aggiunge un asterisco, perché
  il grafema resta uno (ICH-365).
- `Ansi`: un BEL dopo un DCS o un APC, le forme C1 a 8 bit e un CSI senza byte finale restano come
  sono (ICH-347).
- `Ansi.utf8`: UTF-7 e ISO-2022-JP-2 restano nella forma codificata, perché hanno solo byte ASCII
  (ICH-353). Non converte `Line`, `Span`, `Cell` e `Row` costruiti dall'app, né i campi del Form di
  Charming diversi da Select e Multiselect.
- `ratacharm new`: usa `Gem::BUNDLED_GEMS::SINCE`, interno a Ruby. Se sparisce, `new` solleva
  `NameError` (ICH-332).
- `Embed`: passa il tema scrivendo negli assign privati del componente Charming.
- EmptyState non va a capo, come in Charming.
- Tree: `expanded: true` su un nodo già presente non lo apre a ogni `nodes=`.
- `keymap:`: gli hash personalizzati non sono supportati, solo `nil` per spegnere le lettere vim.
- Viewport, differenze volute da Charming: End tiene la colonna, e il click non porta la riga in
  cima. Il primo `wrap:` di un documento CJK di 70k righe costa ~1,3 s.
- Table: con righe di altezze diverse `page_down` può saltare una riga che ratatui non mostra
  insieme alla selezione (commento ponytail in `Table#page`).
- `examples/sidebar_animation`: con la sidebar chiusa le frecce muovono l'evidenziazione nascosta.

## Codifica del testo in locale C

Con Ruby 4.0.7 `File.read`, `IO.popen` e backtick danno US-ASCII con byte alti; `ENV`,
`Dir.children` e `ARGV` danno BINARY.
