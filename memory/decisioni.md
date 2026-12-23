# Decisioni

Ogni voce: data, decisione, motivazione. Le più recenti in fondo.

1. **Overlay, non fork** (scelta originale del progetto). Ratacharm è una gem sopra charming:
   nessun codice copiato, gli aggiornamenti upstream arrivano da soli. I punti di aggancio
   sono `Runtime.new(app, backend:, renderer:)` e i mixin del controller.
2. **2026-10-25 — Scope dei widget: entrambi** (scelta dell'utente). Ratacharm integra tutti
   i widget di RatatuiRuby, con un componente interattivo dove l'interazione ha senso. In più
   offre un equivalente ratatui di ogni componente Charming.
3. **2026-10-25 — Bug di charming: patch dentro ratacharm** (scelta dell'utente). Il checkout
   vendor resta intatto. Ogni patch indica il bug upstream in un commento e deve restare
   innocua quando charming contiene già la correzione (per esempio su Windows con la PR #26).
4. **2026-10-25 — Dipendenze.** charming con path relativo `../../Vendor/charming`
   (su Linux, dal 2026-11-17, `../../Fork/20261023_charming`, vedi [ambiente.md](ambiente.md));
   ratatui_ruby da rubygems (1.5.2 precompilata), non dal checkout locale.
5. **2026-10-25 — Documenti di sessione.** `handoff.md` e `memory/` sono in git e in
   italiano. Il README resta in inglese come il resto della gem.
6. **2026-10-25 — Test.** RSpec. I test end-to-end usano il `Charming::Runtime` reale sul
   terminale di test di RatatuiRuby (`init_test_terminal` + `inject_test_event`).
7. **2026-10-25 — Generatori e CLI.** `Ratacharm::CLI` è una sottoclasse di `Charming::CLI`.
   I generatori del livello view (`new`, `screen`, `component`, `view`, `controller`) sono di
   ratacharm. `model` è il generatore di Charming con il `ModuleNameCheck` di ratacharm
   (ICH-330). `migration`, `console` e `db:*` restano di Charming. Le app nuove non
   hanno layout; `generate layout [--style sidebar]` ne aggiunge uno (decisione 8).
   - Il gemspec generato dichiara `charming` e `ratacharm`: l'app usa entrambe le API, e
     `db:install` di Charming inserisce le dipendenze dopo la riga `charming`.
   - Il Gemfile generato riceve `gem "...", path:` per ratacharm e charming quando girano da
     un checkout (fuori da ogni `Gem.path`): ratacharm non è su rubygems.org.
   - Lo `spec_helper` generato include `Ratacharm::TestHelper`.
   - L'`ApplicationController` generato include `Ratacharm::Shell`: ctrl+p apre la palette,
     e ogni screen generato aggiunge il suo comando (GEN-07).
8. **2026-10-25 — DSL `layout` di Charming.** `draw` lo ignorava in silenzio. Ora
   `ControllerHelpers#ratacharm_compose` avvolge la view in `self.class.layout` quando è una sottoclasse
   di `Ratacharm::Layout`.
   - Il layout riceve gli assign di Charming: quelli della view, `content` (la view),
     `screen`, `controller`. Il `theme` della view non passa al layout: il layout
     dipinge con il tema dell'app, come in Charming (FR-04). Un pane del layout con il
     nome di uno slot del controller riceve il componente come assign: focus e tema
     arrivano anche a lui. Il componente vince su un assign della view con lo stesso
     nome (GE-01: `generate screen sidebar` disegna `ShowView.new(sidebar:
     sidebar_state)`). `panes` e `content_area` del layout possono leggere gli slot (il
     layout di prova li riceve pigri). Gli slot senza pane del layout, e quelli con un
     pane dal nome riservato (`display`, `hash`), non sono assign: il layout li legge
     con `controller.component_for`, che a ogni lettura dà al componente Ratacharm il
     tema dell'app e il flag `focused` (ICH-363). Il flag aspetta il focus: Charming
     costruisce il ring chiamando `component_for` su ogni slot. Il flag è vero per lo slot a
     fuoco letto con il suo nome, per il suo componente letto con un altro nome e, se quel
     componente è un Block, per i `child` della sua catena di Block (`Block#focused=` passa il
     flag). Il `child` degli altri componenti non conta. Il componente a fuoco viene solo
     dal memo di Charming (`@slots`): costruirlo nella lettura riesegue la sua factory mentre
     gira (`SystemStackError`). `commit_render_artifacts` rilegge gli slot già costruiti prima
     di `ratacharm_sync_view`, perché il commit può spostare il focus.
   - `Layout#draw` disegna la view in `content_area(area)`; `Layout#panes` sposta lì i pane
     della view. Le sottoclassi disegnano la cornice e chiamano `super`.
   - La palette di `Shell` resta sopra il layout: `DrawsPalette` avvolge `ratacharm_compose`, non `draw`.
   - I layout a stringhe di Charming valgono solo per `render`; lambda e stringhe passate a
     `draw` disegnano tutto il frame.
   - `ratacharm generate layout [--style sidebar]` (`Generators::LayoutGenerator`, sottoclasse
     di quello di Charming): scrive `app/views/layouts/application_layout.rb` (sidebar di 22
     colonne), inserisce nell'`ApplicationController` `layout`, lo slot `:sidebar`,
     `on_select :sidebar, :go_to`, ctrl+t per i temi, e registra i temi built-in. Non
     inserisce `focus_ring`: un ring esplicito toglierebbe da Tab i pane degli screen.
9. **2026-10-25 — Issue su Linear.** L'utente ha creato il progetto Linear **Ratacharm** per
   tenere traccia delle issue: bug nuovi, limiti da riprendere e lavoro futuro vanno lì.
   Dal 2026-12-21 (scelta dell'utente) [bug.md](bug.md) tiene solo i bug aperti e i limiti
   accettati: un bug corretto esce dal file, e la sua storia resta in git, nella PR, in Linear e
   in Hindsight.
10. **2026-11-20 — `run_app` sull'ErrorScreen: la forma semplice** (scelta dell'utente,
    ICH-320). In `run_app` ogni `ctrl+c` non associato sull'ErrorScreen ferma il run e
    solleva l'errore dell'app; un'app che associa `ctrl+c` finisce con `Timeout::Error`.
    Riconoscere solo il `ctrl+c` finale dalla sua posizione nella coda è stato scartato: il
    conteggio si confonde con `coalesce_input` e con gli eventi che il Backend scarta.
11. **2026-11-20 — ICH-322 e ICH-323 in una sola PR** (scelta dell'utente). Le due issue hanno
    label diverse, ma l'utente ha voluto un solo branch `improvments` e una sola PR (#10). È
    un'eccezione alla regola di [CLAUDE.md](../CLAUDE.md) («Workflow di un'issue»), che mette
    più issue nello stesso branch solo con la stessa label.
12. **2026-11-20 — AltGr su Windows: le cifre restano chord** (scelta dell'utente, presa due
    volte, ICH-324). crossterm manda lo stesso evento per AltGr e per un vero ctrl+alt
    (`get_char_for_key` in `parse.rs`), quindi ratacharm non li distingue: su Windows
    `Backend#key_event` tratta come testo i caratteri visibili che non sono lettere o cifre
    ASCII, e ctrl+alt+virgola scrive una virgola. Per le cifre vince il chord: l'utente lo ha
    confermato anche dopo il caso del layout lituano, che scrive le cifre con AltGr e così non
    le digita. Il README lo dichiara in "Known limits".
13. **2026-11-21 — `ratacharm new` rifiuta `yaml` e `socket`** (scelta dell'utente, ICH-332).
    Un'app con uno di questi nomi parte, ma il suo `lib/NOME.rb` nasconde la libreria a
    `require`. Il rifiuto vale anche con `--force`.
14. **2026-11-22 — Tre documenti di sessione, un ruolo ciascuno** (scelta dell'utente).
    `handoff.md` dice solo cosa fare nella prossima sessione. `memory/` tiene i fatti durevoli,
    con l'indice in [indice.md](indice.md). `CLAUDE.md` tiene le regole di comportamento:
    struttura delle cartelle, ripresa del lavoro, workflow, uso della memoria e di Hindsight.
    Motivo: `handoff.md` era diventato il registro di tutto il lavoro, e la sessione successiva
    doveva cercarci il prossimo passo. I tre documenti sono in italiano (decisione 5).
15. **2026-11-28 — Quando consultare la memoria** (scelta dell'utente). `CLAUDE.md` chiede la
    memoria in quattro momenti: la sezione «Memoria consultata» nel piano di `2_work-issue`,
    prima di una domanda all'utente, davanti a un fallimento inatteso e, con `reflect`, al passo
    4 della chiusura, sulla spec di contratto di una classe. Le pagine del bank si leggono con
    `search_pages` e `get_page`. Motivo: nelle 18 sessioni con `2_work-issue` il recall c'è
    solo in 9; nelle 32 sessioni dal 2026-11-17 `memory/test.md` e
    `memory/integrazione-charming.md` non risultano mai letti; `reflect` non è mai stato usato.
    Le stesse regole valgono in notcursesruby e in Ethereal.
16. **2026-12-01 — ICH-629: lo schermo al Toast** (scelta dell'utente, PR #27). Tra le tre
    correzioni dell'issue l'utente ha scelto di dare lo schermo a `Toast#rect`. Il controller
    lo passa a ogni componente (`Component#screen_area=`) prima di leggere i pane; la firma
    `rect(area)` non cambia. Scartate: tagliare allo schermo il `content_area` di `Layout`
    (cambia la decisione della PR #26 e non copre una view che calcola da sola un'area fuori
    schermo), dichiarare il limite nella doc, e la firma `rect(area, screen)` (sotto un Layout
    la view non conosce lo schermo). `Layout` continua a passare un `content_area` valido
    invariato, anche oltre l'area del layout.
17. **2026-12-01 — Truecolor incompleto: il componente mancante vale 0** (scelta dell'utente,
    ICH-345, PR #29). Vale una regola sola per 38, 48 e 58, anche quando mancano tutti e tre i
    componenti: `\e[38;2m` dà il nero `#000000`. Scartato: ignorare il colore, che i criteri
    dell'issue permettevano. libghostty-vt ignora questi SGR (review della PR #29): la regola
    segue ECMA-48 e i test richiesti dall'issue, non quel terminale. Il commento con questa
    decisione è su ICH-345 dal 2026-12-13.
18. **2026-12-04 — Autocomplete: suggerimenti cambiati sul posto dall'app** (scelta
    dell'utente, ICH-354, PR #36). `Autocomplete` tiene le String dei suggerimenti come le dà
    l'app e le legge a ogni filtro e disegno, quindi un `replace` dell'app su un suggerimento
    è un caso supportato:
    - la riga mostra il nome nuovo, e Invio e click inviano lo stesso oggetto;
    - l'evidenziazione resta sul suo suggerimento, non sul suo indice; una modifica del testo
      la tiene sulla sua riga, come in Charming;
    - una scelta (`value=`, `value:`) resta finché il testo non cambia; se l'app la cambia sul
      posto, `value` restituisce la copia dei byte presa alla scelta, cioè il nome che l'input
      mostra;
    - un click su una riga che ora contiene un testo diverso dall'ultimo disegno non fa niente;
      una riga con lo stesso testo, anche in un oggetto nuovo, viene inviata.

    Scartato: togliere questo stato, circa 35 righe e 6 spec, come proponeva la settima review
    perché né l'issue né le decisioni lo chiedevano. Le review 2–6 avevano trovato errori reali
    su questo caso, e 47 mutanti realistici di quel codice fanno fallire le spec.
19. **2026-12-04 — `Form`: `validate:` riceve il valore inviato** (scelta dell'utente,
    ICH-354, PR #36). Un validatore riceve il valore che il Form invia: un'opzione di `Select`
    o un suggerimento di `Autocomplete` scelto arriva come l'ha dato l'app, anche non UTF-8
    valido. Una regex su quel valore solleva `ArgumentError`: il README e il commento di
    `Form` dicono di usare `scrub` prima. Solo `required` legge la copia `Ansi.utf8`.
    Scartato: passare al validatore la copia `Ansi.utf8`, che valida un valore diverso da
    quello inviato.
20. **2026-12-05 — Viewport: colore aperto ed elementi dell'Array che non sono String** (scelta
    dell'utente, ICH-355, PR #37). In un content Array un colore lasciato aperto passa alle String
    successive. Una `Text::Line` o uno `Text::Span` in mezzo non lo chiude e resta com'è. Un
    altro oggetto (per esempio `42`) resta come prima: mostra il suo `to_s`, non prende il
    colore aperto e non lo cambia. L'issue non lo diceva. Il commento con questa decisione è
    su ICH-355 dal 2026-12-13.
21. **2026-12-05 — Nomi riservati agli slot: prefisso `ratacharm_`** (scelta dell'utente,
    ICH-357 e ICH-358, PR #39). Il reader di uno slot è un metodo privato del controller e
    nasconde il metodo omonimo dei mixin. Per questo gli helper privati di `ControllerHelpers` e
    `Shell` hanno il prefisso `ratacharm_`, e lo slot della palette di Shell è
    `:ratacharm_palette`: una schermata può dichiarare il suo `slot(:palette)`. I metodi
    pubblici (`draw`, `open_palette`, `close_palette`, …) e gli hook di Charming tengono il loro
    nome: il README (App shell) li elenca come nomi che uno slot non può prendere.
    Scartati: un errore chiaro su `slot(:palette)`, che lascerebbe il nome vietato alle app, e
    `:command_palette`, che è il nome della palette di Charming.
22. **2026-12-06 — ICH-359…ICH-362 in una sola PR** (scelta dell'utente). ICH-359 ha la
    label `Improvement` (sola spec), ICH-360, ICH-361 e ICH-362 hanno `Bug`, ma passano tutte
    dal punto comune `read_over_object` (`lib/ratacharm/view.rb`) e si citano come «Nella
    stessa PR». L'utente ha voluto un solo branch e una sola PR: è un'eccezione alla regola
    delle label di [CLAUDE.md](../CLAUDE.md), come la decisione 11.
23. **2026-12-09 — Palette di Shell sopra `render`** (piano approvato dall'utente, ICH-366,
    PR #44).
    - L'aggancio è `render_with_layout`, non `assign_response`: `draw` non ci passa, quindi la
      palette non si disegna due volte.
    - Dopo la chiusura un click non raggiunge più la palette: il primo commit senza palette
      toglie il suo bersaglio del mouse.
    - Su una schermata la cui azione non disegna nulla, Shell risponde con `render("")` finché
      la palette è aperta o era nell'ultimo frame. Quindi `open_palette`, `open_theme_palette`
      e `close_palette` rispondono sempre per l'azione che li chiama: un `render` dopo solleva
      `DoubleRenderError`, e il README lo dichiara.
    - Una schermata che non apre mai la palette non cambia: nessun bersaglio in più, nessun
      focus costruito.
    - Con la palette aperta il mouse è suo: i pane di un layout di Charming tengono il focus
      ma non ricevono click, e nemmeno la sidebar di `Charming::Shell::Sidebar`.
    - Scartati: un artifact per il bersaglio del mouse (porta focus slot vuoti e toglie lo
      scope di layout di un `draw` precedente) e un artifact a ogni render (cambia le
      schermate che non aprono la palette).
24. **2026-12-13 — Lint e coverage come in notcursesruby** (scelta dell'utente).
    - RuboCop al posto di `standardrb`, con la stessa `.rubocop.yml` di notcursesruby: config
      di Standard, plugin `rubocop-performance` e `rubocop-thread_safety`, `NewCops: enable`.
      Le 23 offense di quel giorno sono congelate in `.rubocop_todo.yml`, compresa quella della
      PR #49 allora aperta.
    - SimpleCov al posto della coverage con la stdlib: righe e branch di `lib/`, soglie 98 % in
      totale e 90 % per file. La suite con `COVERAGE=1` è la prima delle tre configurazioni
      della verifica prima della PR.
    - Versioni delle gem bloccate come in notcursesruby: `Gemfile.lock` non è in git e, con
      `NewCops`, una RuboCop più nuova porterebbe offense nuove.
    - Scartato `simplecov-cobertura`: in notcursesruby serve solo a Codecov nella CI, e
      ratacharm non ha CI.
25. **2026-12-22 — Le issue si lavorano a gruppi** (scelta dell'utente, per ridurre i cicli). Le
    72 issue aperte stanno nei 21 gruppi di «Gruppi di lavoro» in [piano.md](piano.md), uno per
    PR, anche con label diverse. Sostituisce la regola della stessa label e l'ordine del titolo;
    le eccezioni delle decisioni 11 e 22 diventano la norma.
    - Motivo: in [metriche.jsonl](metriche.jsonl) (PR #25–#57), con stime 1 e 2, una issue in un
      gruppo ha richiesto in media 26 minuti attivi e una issue singola 50. Il campione è
      piccolo: 5 PR di gruppo, al massimo 4 issue ognuna. I gruppi 1 (12 issue) e 5 (8 issue)
      superano questa misura.
    - I gruppi seguono il punto del codice e la difficoltà, non il numero di issue: le PR #36 e
      #49, con una sola issue, hanno richiesto 147 e 99 minuti di review.
    - Le sole spec stanno insieme nel gruppo 1 perché non cambiano codice di produzione e
      proteggono le correzioni dei gruppi seguenti.
26. **2026-12-22 — App generata: niente `root`, e controllo della radice nella CLI** (scelte
    dell'utente, ICH-381 e ICH-385).
    - La guida (README, README dell'app, commento di `config/routes.rb`) non chiede più
      `root "home#show"`: senza `root` il runtime apre la prima route (`Runtime#resolve_route`),
      e `navigate :root` porta lì. `root` accanto alla riga `screen` è una seconda voce nella
      Sidebar. Caso accettato: chi lo aggiunge, anche seguendo la schermata di benvenuto di
      Charming, vede ancora due «Home».
    - Scartati: nascondere nella Sidebar le route uguali (cambia un componente pubblico) e far
      sostituire a mano la riga `screen` e il comando della palette.
    - `Ratacharm::CLI#require_app_root` controlla `config/routes.rb` e
      `app/controllers/application_controller.rb` prima di ogni `generate` e di `db:install`. Sta
      nella CLI perché `ModuleNameCheck` non copre `component`, `layout` e `migration`; le classi
      dei generatori usate da Ruby restano senza controllo.
27. **2026-12-23 — Array in `help:`, `title:` e `placeholder:`: ogni elemento è una riga** (scelta
    dell'utente, finding della review della PR #64, ICH-388). Line e Span restano come sono, gli
    altri elementi usano il loro `to_s` in UTF-8, `nil` resta ignorato: la regola della decisione
    20. Vale anche per `label:` di Button, che usa lo stesso `Ansi.paragraph_text`. Caso
    accettato: `help: [1, "y"]` ha una sola riga e mostra «1», non più «y». Scartati: il `to_s`
    dell'Array intero, che mostra l'`inspect` di una Line, e il limite scritto solo nel commento.
    Altro caso accettato (review mirata della stessa PR): un Array annidato usa il suo `to_s`, come
    nel Viewport, quindi `[Ansi.text(x), line]` mostra l'`inspect` delle Line. Scartato appiattirlo:
    dividerebbe un Array usato come dato e sarebbe diverso dal Viewport.
28. **2026-12-23 — Slot senza pane: niente tasti solo se il pane è sparito** (scelta dell'utente,
    ICH-827, ancora da implementare). Uno slot del `focus_ring` smette di ricevere i tasti quando
    aveva un pane e l'ultimo `draw` non gliene dà uno. Non cambiano le view senza `panes` e gli
    slot aperti con `focus.push_scope`. Caso accettato: uno slot nascosto già dal primo frame
    riceve ancora i tasti. Scartata la regola «ogni slot fuori da `panes`»: renderebbe muto un
    campo che l'app disegna senza dargli un pane.
29. **2026-12-23 — Viewport: anche le Line allineate seguono scroll e `wrap`** (scelta dell'utente,
    ICH-208). Una Line allineata a destra o al centro si taglia come le altre. Caso accettato: una
    Line corta centrata perde le prime lettere mentre l'utente scorre a destra. Scartato tenerla
    ferma: la fine di una Line lunga allineata resterebbe irraggiungibile.
