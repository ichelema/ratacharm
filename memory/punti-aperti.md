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
6. **Flake di `spec/integration/hangup_spec.rb:199`** (stdin non terminale, lettura da
   `/dev/tty`, low). Il 2026-11-20 è fallita 1 volta su 4 suite con `NO_COLOR=1` nella review
   della PR #10, poi 0 su 10 da sola. Il 2026-11-23, nel worktree di ICH-209, è fallita 1 volta
   (seed 40595, `JSON::ParserError` sul file di sessione vuoto), poi 0 con lo stesso seed e 0 su
   5 da sola. Stessa famiglia del punto 7.
7. **Flake di `spec/integration/hangup_spec.rb:209`** (stdin su un altro terminale, low). Il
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
14. **Click sulla sidebar del layout generato** (low). ICH-383 (PR #14): la spec controlla i
    pane del layout generato e non fa un click, perché le righe della sidebar cambiano con
    ICH-385. Dopo ICH-385 un click sulla sidebar chiude il caso.
15. **App generate con `--database`**. La suite controlla solo i file generati. Provata a mano
    il 2026-10-26 (gem in `vendor/bundle` dell'app): screen, modello, spec dell'app e avvio
    funzionano. Corretti gli assign con il nome di un metodo che una libreria aggiunge a
    `Object` (`presence`, vedi [bug.md](bug.md), GEN-10).
16. **SGR con i due punti** (low). Review della PR #29: `\e[58:5:31m`, `\e[58:2::r:g:bm` e
    `\e[4:3m` non passano dalla regex `SGR_SPLIT` di `ansi.rb` (`[0-9;]`). `OTHER_ESCAPES` li toglie
    interi: il testo resta pulito ma perde lo stile. È la forma più usata dalle app che
    scrivono il colore della sottolineatura. C'era già prima della PR #29; ICH-346 chiede solo
    la forma con `;`.
17. **ErrorScreen e SGR troncato** (low). Review della PR #29: l'esempio «shows an error whose
    message holds a truncated truecolor SGR» di `runtime_spec` controlla solo `boom`. Un
    `not_include("[38;2")` fisserebbe anche che l'SGR non arriva sullo schermo come testo.
18. **SGR dentro un payload DCS** (low). Seconda review della PR #30: `a\ePx\e[31mred\e\\b` dà
    `axredb` sia in `Ansi.strip` sia in `Ansi.text`, con `redb` in rosso. Il reviewer lo ha
    controllato con una prova diretta; nessun esempio di `ansi_spec` lo fissa.
19. **Spec Windows-1252 per Viewport e Markdown** (low). Review della PR #35: Viewport e
    Markdown disegnano testo ISO-8859-1, Windows-1252 e Shift_JIS (prova diretta), ma solo
    Markdown ha una spec, e solo Latin-1. Una spec con `"Caffè\n“q” –".encode("Windows-1252")`,
    come String e come Array, fermerebbe chi estende i controlli `ascii_compatible?` di
    `viewport.rb:232` e `:240`. Le spec di TextInput e TextArea scrivono «è» in un valore
    ISO-8859-1, non Windows-1252: stesso percorso.
20. **Due spec in più per il content Array del Viewport** (low). Ultima review della PR #37,
    senza finding. Nessuna spec fissa una riga solo ASCII letta come byte con un escape, come
    `["\e[31mred\e[0m".b, "\e[32mopen".b, "next".b]` (attesi «red» rosso, «open» e «next»
    verdi): `Viewport#ansi` non la passa da `Ansi.utf8` (`viewport.rb:263`), perché una riga
    ASCII si disegna uguale in ogni codifica. Nessuna spec mette uno Span senza stile sotto un
    colore aperto: per la decisione 20 di [decisioni.md](decisioni.md) resta senza colore. I
    due casi oggi passano, controllati con una prova diretta.
21. **Palette su una schermata disegnata solo da un timer** (low). Seconda review della
    PR #44, prova del reviewer non ripetuta dopo. Su una schermata i cui frame arrivano solo
    da un timer, o da un'azione diversa da quella di default, con la palette aperta o appena
    chiusa ogni tasto sostituisce il contenuto con il frame vuoto di `render("")` fino al tick
    successivo. Segue dalla decisione 23 di [decisioni.md](decisioni.md)
    (`Shell::DrawsPalette#render_default_action`).
22. **Bersagli dei pane di un `draw` sotto un `render` successivo** (low). Seconda review
    della PR #44. Dopo un `draw` con pane, un `render` di una stringa della stessa schermata
    non registra artifact: Charming conserva i bersagli dei pane (voce 12 di
    [integrazione-charming.md](integrazione-charming.md)) e un click arriva a un componente
    che non è più a schermo. Esisteva prima della PR #44, che toglie solo il bersaglio della
    palette.
