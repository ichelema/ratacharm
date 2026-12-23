# Punti aperti

Controlli non ancora fatti e difetti sospetti che non sono ancora issue: sono candidati a issue
nel progetto Linear Ratacharm.

1. **Resize e ridisegno** (low). Nel verify di ICH-337 (rcvt, Linux, anche su `master`): dopo
   un resize il primo tasto (home nel Modal) cambia lo stato ma lo schermo non si ridisegna
   fino al tasto successivo. Non ricontrollato dopo ICH-589, che ha corretto il secondo
   `ResizeEvent` al primo input (F4 della review di ICH-314) e il primo tasto perso dopo un
   resize, anche sull'ErrorScreen (verify di ICH-338).
2. **Timeout di `run_app` e ctrl+z** (low). Finding 1 della review di ICH-318: il
   `Timeout.timeout` di `run_app` conta anche il tempo in cui il processo è fermo con ctrl+z,
   quindi dopo `fg` una spec lunga può finire con `Timeout::Error`. Basta una nota accanto al
   timeout o nel README; ICH-321 ha fissato il `timeout:` senza toccare questo punto.
3. **`run_app` e interni di Charming** (low). Review di ICH-320: un'eccezione che ridefinisce
   `message` non mostra l'ultimo frame nel messaggio di `run_app` (commento in
   `test_helper.rb`). `HeadlessRuntime` usa interni privati di Charming (`process_error_event`,
   `unbound_interrupt?`, `@error`): con una 0.x nuova va ricontrollata la spec dell'ErrorScreen
   in `test_helper_spec`.
4. **`type` con CRLF** (low). Review di ICH-323: `type("one\r\ntwo")` manda due Invii, perché
   `"\r"` e `"\n"` sono ognuno un Invio. Un testo letto da un file CRLF dà una riga vuota in più.
5. **Nomi di tasto sconosciuti** (low). Review di ICH-322: un nome che `keystroke` non conosce
   (`"pageup"` per `"page_up"`) costruisce ancora un tasto con quel nome, che il terminale non
   manda mai. Il README lo dichiara; un errore sui nomi sconosciuti chiuderebbe il caso.
6. **Flake di `spec/integration/hangup_spec.rb:228`** (stdin non terminale, lettura da
   `/dev/tty`, low). Il 2026-11-20 è fallita 1 volta su 4 suite con `NO_COLOR=1` nella review
   della PR #10, poi 0 su 10 da sola. Il 2026-11-23, nel worktree di ICH-209, è fallita 1 volta
   (seed 40595, `JSON::ParserError` sul file di sessione vuoto), poi 0 con lo stesso seed e 0 su
   5 da sola. Stessa famiglia del punto 7.
7. **Flake di `spec/integration/hangup_spec.rb:238`** (stdin su un altro terminale, low). Il
   2026-11-18 è fallita una volta sulla suite completa con il seed 42241 (`gone_within?(2)` è
   false), poi 0 su 20 da sola e 0 su 6 con lo stesso seed. Nella review della PR #5 un
   fallimento singolo con `LANG=C` non ha l'esempio registrato. Il 2026-11-20, nel worktree di
   ICH-325, è fallita alla prima suite (seed 63364), poi 0 su 5 suite (2 con lo stesso seed) e 0
   su 10 da sola. Il timeout di 2 s sotto carico o la race di ICH-534/ICH-535 sono le cause
   candidate.
8. **ctrl+alt+4 e ctrl+alt+5 su Windows** (low). Review di ICH-324: su Windows arrivano come
   `:backslash` e `:square_close`, perché `CTRL_NAMES` (codici legacy di Unix) vale su ogni
   piattaforma. Un binding `key "ctrl+alt+4"` non scatta mai su Windows. C'era già prima della
   PR #11.
9. **Percorsi solo Windows non provati**: resize, audio, AltGr di ICH-324 (provato solo con
   l'evento simulato), perché manca un host Windows. Con la PR #26 di Charming la suite passa su
   Linux (1019 esempi, 0 fallimenti, 2026-11-06).
10. **Performance su log enormi** (low). Lo scroll orizzontale del Viewport costa ~40 ms a tasto
    su 70k righe. `BarChart#bars` costruisce un `Bar` per ogni dato a ogni draw (R1 della review
    di ICH-316: 19 ms a frame con 16_390 barre, 310 ms con 200_000); basterebbe la finestra
    visibile più il `max:` letto dai valori. Un log con colori cerca in cache ogni riga
    convertita a ogni aggiunta: su 70k righe ~200 ms come String, o come Array con un colore
    lasciato aperto, e 67 ms come Array con il 10% di righe colorate; senza colori ~29 ms
    (misura di ICH-355, 2026-12-05).
11. **BarChart grezzo** (low). Un `RatatuiRuby::Widgets::BarChart` grezzo disegnato da una view,
    con migliaia di barre, va ancora in panic: la protezione andrebbe in `ClippedFrame#safe`.
12. **Componente Ratacharm dentro un Block di RatatuiRuby** (low). Review di ICH-334: un
    componente Ratacharm (ha `#draw`, non è un widget di RatatuiRuby) messo nei `children` di un
    Block di RatatuiRuby viene saltato in silenzio da ratatui. C'era già prima della PR #18.
13. **`generators_spec` con `LANG=C`** (low). Con `LANG=C` e un `TMPDIR` non ASCII la prova
    end-to-end di `generators_spec` solleva `ArgumentError`, anche su `master` (visto con
    ICH-330).
14. **App generate con `--database`**. La suite controlla solo i file generati. Provata a mano
    il 2026-10-26 (gem in `vendor/bundle` dell'app): screen, modello, spec dell'app e avvio
    funzionano. Corretti gli assign con il nome di un metodo che una libreria aggiunge a
    `Object` (`presence`, vedi la voce 25 di
    [integrazione-charming.md](integrazione-charming.md)).
15. **Possibile flake di `spec/generators_spec.rb`** (nomi d'app rifiutati, «refuses an app name that is
    a gem of the app…», low). Il 2026-12-21, su `master` (`56df0a3`), è fallita 1 volta con `COVERAGE=1`: un nome non
    ha dato il rifiuto atteso. Poi 0 su 38 suite complete (36 con `COVERAGE=1`) e
    0 su 1 da sola. Seed e nome dell'app non registrati, causa ignota. Alla prossima
    occorrenza salva il log intero: la spec suppone che `Socket`, `Json` e `Yaml` non siano
    costanti già caricate.
16. **Flake di `spec/integration/hangup_spec.rb:218`** (stdin sul terminale dell'app, low). Il
    2026-12-22, nel worktree di ICH-375, è fallita 1 volta sulla suite completa con
    `COVERAGE=1` (seed 60441, `gone_within?(2)` è false), poi 0 con lo stesso seed e 0 su 60 da
    sola, anche con la `lib` di `master`. Stessa famiglia del punto 7.
17. **Tasto dopo SIGSTOP, resize andata e ritorno e SIGCONT** (low). Il 2026-12-22, in tmux, il
    primo tasto dopo questa sequenza non è stato letto subito, anche con la `lib` di prima della
    PR #56. Causa probabile: crossterm ha il SIGWINCH in coda e lo restituisce insieme al tasto,
    che resta non letto fino al byte seguente, come nel limite di ICH-589 del README. Non
    controllato con una spec; il README non nomina questo caso.
18. **`generate screen` interrotto a metà in un'app vera** (low). Dal piano di ICH-381, provato il
    2026-12-22: dopo `generate view home`, `generate screen home` esce con 1 («File already
    exists») e lascia stato e controller; con le route scritte tra graffe («Could not update
    config/routes.rb») lascia sei file. `Base#create_file` di Charming controlla un file per volta.
19. **Generatori in un percorso con parentesi quadre** (low). Verify della PR #62, anche con la
    `lib/` di prima: in `a dir [1]/app` i generatori rispondono «… app root», perché Charming
    cerca il gemspec con un glob che contiene il percorso.
20. **Eseguibile dell'app installata come gem** (low). Dal piano di ICH-380, come in Charming: fa
    `require "bundler/setup"`, quindi sotto il `Gemfile` di un altro progetto non trova l'app.
21. **Slot nascosto che riceve i tasti** (low). Da ICH-210: con un `focus_ring` esplicito e nessun
    pane a schermo i tasti arrivano allo slot corrente del ring, anche se è nascosto (voce 11 di
    [integrazione-charming.md](integrazione-charming.md)). Due esempi lo aggirano ognuno per conto
    suo. Una regola comune in `ControllerHelpers`, niente tasti a uno slot senza pane, cambierebbe
    il comportamento per tutte le app.
22. **`Charming::Audio::Player#stop` su un player già finito** (low). Dalla review della PR #63:
    `playing?` raccoglie il processo finito ma non azzera `@pid`, quindi uno `stop` successivo manda
    TERM (KILL su Windows) a un pid che può essere di un altro processo. Succede con il tasto `s` di
    `examples/audio` e `examples/gallery`; all'uscita gli esempi controllano prima `playing?`. Il
    punto della correzione è `lib/ratacharm/patches.rb`, o Charming.
23. **`Components::Paragraph` salta gli elementi di un Array** (low). Dalla review della PR #64:
    `text: [:a, "b"]` disegna solo «b», e una String in byte non ASCII dentro l'Array sparisce,
    senza errore. `Paragraph#ratatui_text` passa gli Array come sono (vedi
    [ratatui-ruby.md](ratatui-ruby.md)); le altre opzioni di testo usano `Ansi.paragraph_text`
    (decisione 27), ma Paragraph legge anche i colori ANSI, che quel metodo non legge.
24. **Spec di contratto sul testo** (sola spec). Una tabella in
    `spec/components/contract_spec.rb` che passa a ogni opzione di testo di ogni componente un
    Symbol, un numero e una String in byte, e controlla che il testo si veda. Fermerebbe la classe
    «Testo non UTF-8, o che non è una String» ([piano.md](piano.md)) anche per i componenti nuovi.
    Trappole: provare US-ASCII con byte alti oltre a BINARY, un Tree con un nodo che ha figli, e
    l'oggetto originale nei Result di Select, Sidebar, Palette e Autocomplete.
25. **Esempi non di slot nei commenti dei componenti** (documentazione). Esclusi da ICH-395:
    `Rect` in `autocomplete.rb` e `badge.rb`, `TextInput`, `TextArea` e `Form::Confirm` in
    `form.rb`, e gli esempi di `status_bar.rb`, `help_overlay.rb` e `empty_state.rb` usano nomi
    senza prefisso: copiati in un'app danno `NameError`.
