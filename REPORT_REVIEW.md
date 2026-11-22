# Revisione completa di ratacharm (2026-11-06)

`$R` = `/home/ichelema/.claude/tmp/claude-1001/-Dati-Sviluppo-Progetti-Personali-20260827-ratacharm/3d0dfa1f-f81b-4a37-8eaa-5bbb492fc981/scratchpad/review`. Ogni ID qui ha il prefisso RC- in memory/bug.md.

| Gravità | Finding |
|---|---|
| critical | 1 |
| high | 4 |
| medium | 38 |
| low | 61 |

Revisione: 93 finding, 3 smentiti, 2 duplicati uniti. Revisioni avversarie: 17 finding, 1 unito (HOS-2 in CORE-4).

## Perché 104 finding (analisi del 2026-11-07)

104 conta i sintomi, non i problemi gravi. Nell'uso normale di un'app solo 3 finding la fanno
uscire o la bloccano: ENV-1 (ICH-314, terminale chiuso), MVC-1 (ICH-315, uscita da Shell) e
CORE-2 (ICH-334, Gauge annidato). 31 finding non sono difetti visibili oggi.

```text
110 ████████████████████████████████████████████ finding grezzi
104 ██████████████████████████████████████████   aperti
 73 █████████████████████████████                visibili oggi
 42 █████████████████                            toccano chi usa l'app
 16 ██████                                       ...nell'uso normale
  3 █                                            escono o si bloccano
```

Ogni livello è contenuto nel precedente:

- 110: i finding grezzi, 93 della revisione e 17 delle revisioni avversarie.
- 104: i finding aperti, dopo 3 smentiti (NAV-6, OVL-3, OVL-6) e 3 uniti (INP-1 in CORE-1,
  NAV-3 in CORE-3, HOS-2 in CORE-4).
- 73: i difetti visibili oggi. Restano fuori 27 spec mancanti, 2 codici morti (CORE-13,
  INP-14) e 2 rischi legati a una versione futura di Charming (GEN-8, DEP-5).
- 42: i difetti che toccano chi usa un'app costruita con ratacharm. Gli altri 31 visibili
  toccano chi sviluppa con ratacharm: generatori, TestHelper, README.
- 16: i difetti che capitano nell'uso normale (probabilità comune o plausibile). Gli altri 26
  servono condizioni rare: locale C o Latin-1, migliaia di elementi, terminali minuscoli,
  valori oltre 1e306.
- 3: i difetti che fanno uscire o bloccare l'app nell'uso normale.

### Perché sono così tanti

1. **Ampiezza e strumenti nuovi.** 13 agenti hanno guardato tutto: codice, template, esempi,
   README e spec. Le tre revisioni avversarie hanno usato strumenti mai provati prima su
   questo progetto: PTY reali, la PR #26 di Charming, fuzz e testo Latin-1. Le revisioni
   precedenti avevano un ambito più stretto: 38 finding (solo componenti di input), 71
   (revisione finale), 5 (solo il patch dei fix).
2. **Conteggio per sintomo, non per causa.** Ogni area ha riportato i suoi casi, quindi 15
   gruppi sono quasi duplicati. Per esempio OVL-1, VIS-2 e VIS-6 sono lo stesso `Ansi.utf8`
   mancante in tre componenti. Unendo questi gruppi, i difetti distinti sono 84.
3. **Test forti sulle righe, deboli sui confini.** La suite esegue il 99,84% delle righe, ma
   27 mutazioni realistiche la passano lo stesso. Sono 27 finding low di sole spec, e nessuno
   è un bug oggi. La regola del progetto, «una spec che fallisce sul codice vecchio», fissa
   il caso del bug ma non il confine accanto.
4. **Lo stesso confine si ripete in 44 componenti.** ratacharm traduce a mano Charming
   (stringhe ANSI in qualsiasi codifica, TTY in Ruby) verso RatatuiRuby (UTF-8, span, limiti
   u16, crossterm), un componente alla volta. 14 classi di causa coprono 95 finding, e il
   solo testo (UTF-8, ANSI, larghezze) ne conta 18. Spesso la regola giusta esiste già in un
   altro componente: Chart scarta i limiti enormi e Canvas no (HOS-1), List riporta indietro
   l'offset e Select no (INP-3), Theme segue il livello di colore e Progressbar no (VIS-4).
5. **Le correzioni precedenti hanno chiuso casi, non classi.** Il testo non UTF-8 ha avuto
   tre ondate di correzione: ICH-199, intitolata «in the remaining components», poi ICH-212
   e ICH-228. Questa revisione ne trova altri 9 casi. Almeno 10 finding citano una
   correzione precedente rimasta incompleta o una regressione, e 35 estendono issue già
   aperte (ICH-200…211) ad altri componenti. Dove una spec prova tutti i componenti insieme,
   la classe si ferma: dopo `spec/components/contract_spec.rb` nessun componente solleva più
   su aree vuote o negative.

### Le classi di causa

Una correzione nel punto comune chiude più finding con una sola modifica. Dove il punto comune
manca, ogni finding chiede la sua correzione. Alcuni finding stanno in due classi.

| Classe di causa | Finding | ID | Correzione in un punto solo |
|---|---|---|---|
| Spec che passano con il codice mutato | 27 | MVC-13, GEN-11, GEN-15, CORE-10, OVL-7, NAV-7, NAV-11, CORE-11, MVC-15, MVC-14, INP-11, INP-12, CORE-12, GEN-9, GEN-12, NAV-15, NAV-12, NAV-8, VIS-12, VIS-10, NAV-9, NAV-14, NAV-13, INP-13, OVL-8, VIS-11, NAV-10 | no: ogni lacuna chiede la sua spec |
| Testo non UTF-8 o non String convertito campo per campo | 9 | VIS-3, VIS-2, VIS-6, OVL-1, HOS-5, HOS-3, INP-4, INP-6, OVL-9 | in parte: `Ansi.utf8` (`lib/ratacharm/ansi.rb:39`) |
| Generatori ereditati da Charming senza validazione comune | 9 | GEN-1, GEN-2, GEN-11, GEN-3, GEN-5, GEN-4, GEN-7, GEN-6, GEN-13 | sì: `ModuleNameCheck` (`lib/ratacharm/generators.rb:26`) per ogni comando e argomento |
| Modalità errore e interni di Charming dati per scontati | 8 | DEP-3, GEN-8, DEP-1, HOS-5, CORE-5, CORE-7, ENV-6, DEP-5 | in parte: il percorso d'errore di Charming in `lib/ratacharm/patches.rb` |
| Escape ANSI: parser parziale e conversione scelta dal componente | 7 | CORE-11, CORE-4, CORE-8, CORE-6, VIS-3, NAV-1, VIS-7 | in parte: parser SGR e altri escape in `lib/ratacharm/ansi.rb` |
| Harness di test diverso dal percorso reale | 7 | MVC-2, ENV-4, MVC-12, DEP-3, MVC-13, DEP-4, MVC-11 | sì: un Backend e un Runtime di test in `lib/ratacharm/test_helper.rb:86` |
| Area disegnata diversa dall'area usata per mouse e scroll | 6 | DEP-1, CORE-3, MVC-7, NAV-2, HOS-4, INP-2 | in parte: un helper unico per l'area visibile |
| Nomi dell'app che collidono con i metodi di Ruby e di ratacharm | 6 | MVC-3, MVC-10, MVC-14, MVC-5, MVC-8, MVC-9 | sì: `read_over_object` (`lib/ratacharm/view.rb:70`) |
| Documentazione ed esempi mai eseguiti | 6 | MVC-6, GEN-13, GEN-10, INP-8, INP-10, VIS-9 | no: ogni testo va corretto a mano |
| Numeri fuori dal dominio di ratatui | 5 | VIS-1, CORE-2, HOS-1, DEP-2, VIS-8 | in parte: `ClippedFrame#safe` (`lib/ratacharm/renderer.rb:70`) |
| Terminale reale: ciò che il TTY di Charming faceva e crossterm no | 5 | ENV-1, CORE-1, ENV-2, ENV-3, ENV-5 | no: quasi tutto in `lib/ratacharm/backend.rb`, una modifica per difetto |
| Focus, tema e palette copiati a mano sui componenti | 5 | MVC-1, MVC-6, MVC-4, OVL-2, OVL-5 | no: regole sparse tra `shell.rb`, `controller_helpers.rb` e `block.rb` |
| Stato di scroll ricopiato in ogni componente a lista | 5 | NAV-7, NAV-11, INP-3, NAV-12, NAV-4 | in parte: `List#rewind` (`lib/ratacharm/components/list.rb:145`) come helper unico |
| Larghezza del testo diversa tra misura e disegno | 3 | INP-5, HOS-6, OVL-4 | no: servirebbe un helper unico per il testo mostrato |

### Quanto pesano davvero

- 61 finding su 104 sono low, e 87 hanno effort XS o S.
- Le 31 voci non visibili oggi sono 27 spec mancanti, 2 codici morti e 2 rischi futuri.
- Dei 42 finding che toccano l'utente, 26 servono condizioni rare. 10 di questi 26 fanno
  uscire o bloccare l'app, ma solo con input estremi o insoliti: per esempio 16.390 barre
  (VIS-1), più di 65.535 righe (DEP-2), limiti oltre 1e306 (HOS-1).
- 6 finding hanno una prova più debole. CORE-1, GEN-8 e DEP-5 sono plausibili ma non
  riproducibili su questo host. ENV-4, ENV-5 ed ENV-6 hanno solo la prova dell'agente.

Ne segue un modo di lavorare: correggere ogni classe nel suo punto comune. L'ordine di
[memory/piano.md](memory/piano.md) segue già queste classi: F1 tocca `run_app`, F2 i generatori, F3
numeri e aree, F4 il testo.

### Metodo

- I conteggi vengono da uno script su `final.json`, `cards.json` e `why.json` (scratchpad
  della sessione `3d0dfa1f`).
- La classificazione dell'impatto e le classi di causa vengono dal workflow
  `ratacharm-findings-why` (2 agenti in sola lettura, 2026-11-07). L'impatto è un giudizio
  prudente dell'agente, non una misura.
- Due numeri degli agenti erano imprecisi, e qui compaiono quelli controllati con lo script:
  le issue già aperte estese sono 35 (non 31), e i finding che citano una correzione
  incompleta sono almeno 10 (non 16).

### Impatto di ogni finding

Chi lo subisce: utente = chi usa un'app; sviluppatore = chi scrive un'app con ratacharm;
manutentore = solo chi lavora su ratacharm. Probabilità: comune, plausibile, rara, artificiale.
Le righe seguono l'ordine di lavoro (numero ICH).

| ICH | ID | Gravità | Chi lo subisce | Probabilità | Conseguenza |
|---|---|---|---|---|---|
| ICH-314 | ENV-1 | critical | utente | comune | esce o si blocca |
| ICH-315 | MVC-1 | high | utente | plausibile | esce o si blocca |
| ICH-316 | VIS-1 | high | utente | rara | esce o si blocca |
| ICH-317 | MVC-2 | high | sviluppatore | plausibile | fastidio |
| ICH-318 | ENV-4 | medium | sviluppatore | rara | risultato sbagliato |
| ICH-319 | MVC-12 | low | sviluppatore | plausibile | fastidio |
| ICH-320 | DEP-3 | medium | sviluppatore | comune | risultato sbagliato |
| ICH-321 | MVC-13 | low | manutentore | rara | nessuna per l'utente |
| ICH-322 | DEP-4 | medium | sviluppatore | plausibile | risultato sbagliato |
| ICH-323 | MVC-11 | low | sviluppatore | plausibile | risultato sbagliato |
| ICH-324 | CORE-1 | high | utente | plausibile | risultato sbagliato |
| ICH-325 | GEN-8 | medium | sviluppatore | rara | esce o si blocca |
| ICH-326 | GEN-1 | medium | sviluppatore | artificiale | risultato sbagliato |
| ICH-327 | GEN-2 | medium | sviluppatore | plausibile | risultato sbagliato |
| ICH-328 | GEN-11 | low | manutentore | rara | nessuna per l'utente |
| ICH-329 | GEN-3 | medium | sviluppatore | plausibile | risultato sbagliato |
| ICH-330 | GEN-5 | medium | sviluppatore | rara | risultato sbagliato |
| ICH-331 | GEN-15 | low | manutentore | rara | nessuna per l'utente |
| ICH-332 | GEN-4 | medium | sviluppatore | plausibile | risultato sbagliato |
| ICH-333 | CORE-10 | low | manutentore | rara | nessuna per l'utente |
| ICH-334 | CORE-2 | medium | utente | plausibile | esce o si blocca |
| ICH-335 | HOS-1 | medium | utente | rara | esce o si blocca |
| ICH-336 | OVL-7 | low | manutentore | rara | nessuna per l'utente |
| ICH-337 | DEP-2 | medium | utente | rara | esce o si blocca |
| ICH-338 | DEP-1 | medium | utente | rara | risultato sbagliato |
| ICH-339 | NAV-7 | low | manutentore | rara | nessuna per l'utente |
| ICH-340 | NAV-11 | low | manutentore | rara | nessuna per l'utente |
| ICH-341 | CORE-3 | medium | utente | rara | risultato sbagliato |
| ICH-342 | MVC-7 | medium | utente | rara | risultato sbagliato |
| ICH-343 | NAV-2 | medium | utente | rara | risultato sbagliato |
| ICH-344 | CORE-11 | low | manutentore | rara | nessuna per l'utente |
| ICH-345 | CORE-4 | medium | utente | rara | esce o si blocca |
| ICH-346 | CORE-8 | low | utente | rara | fastidio |
| ICH-347 | CORE-6 | medium | utente | plausibile | fastidio |
| ICH-348 | VIS-3 | medium | utente | rara | esce o si blocca |
| ICH-349 | VIS-2 | medium | utente | rara | esce o si blocca |
| ICH-350 | VIS-6 | low | utente | rara | fastidio |
| ICH-351 | OVL-1 | medium | utente | rara | esce o si blocca |
| ICH-352 | HOS-5 | medium | utente | rara | esce o si blocca |
| ICH-353 | HOS-3 | medium | utente | rara | esce o si blocca |
| ICH-354 | INP-4 | medium | utente | rara | risultato sbagliato |
| ICH-355 | NAV-1 | medium | utente | plausibile | risultato sbagliato |
| ICH-356 | MVC-15 | low | manutentore | rara | nessuna per l'utente |
| ICH-357 | MVC-3 | medium | sviluppatore | plausibile | risultato sbagliato |
| ICH-358 | MVC-10 | low | sviluppatore | rara | risultato sbagliato |
| ICH-359 | MVC-14 | low | manutentore | rara | nessuna per l'utente |
| ICH-360 | MVC-5 | medium | sviluppatore | rara | risultato sbagliato |
| ICH-361 | MVC-8 | low | sviluppatore | rara | risultato sbagliato |
| ICH-362 | MVC-9 | low | sviluppatore | rara | risultato sbagliato |
| ICH-363 | MVC-6 | medium | sviluppatore | plausibile | fastidio |
| ICH-364 | INP-3 | medium | utente | plausibile | risultato sbagliato |
| ICH-365 | INP-5 | medium | utente | rara | risultato sbagliato |
| ICH-366 | MVC-4 | medium | utente | rara | risultato sbagliato |
| ICH-367 | INP-11 | low | manutentore | rara | nessuna per l'utente |
| ICH-368 | INP-12 | low | manutentore | rara | nessuna per l'utente |
| ICH-369 | HOS-4 | medium | utente | plausibile | risultato sbagliato |
| ICH-370 | INP-2 | medium | utente | plausibile | risultato sbagliato |
| ICH-371 | OVL-2 | medium | utente | plausibile | risultato sbagliato |
| ICH-372 | CORE-5 | medium | utente | rara | risultato sbagliato |
| ICH-373 | ENV-2 | medium | utente | rara | esce o si blocca |
| ICH-374 | CORE-12 | low | manutentore | rara | nessuna per l'utente |
| ICH-375 | ENV-3 | medium | utente | plausibile | fastidio |
| ICH-376 | ENV-5 | medium | utente | rara | fastidio |
| ICH-377 | CORE-7 | low | sviluppatore | plausibile | fastidio |
| ICH-378 | CORE-13 | low | manutentore | artificiale | nessuna per l'utente |
| ICH-379 | CORE-9 | low | utente | rara | fastidio |
| ICH-380 | GEN-7 | low | sviluppatore | rara | risultato sbagliato |
| ICH-381 | GEN-6 | low | sviluppatore | plausibile | risultato sbagliato |
| ICH-382 | GEN-13 | low | sviluppatore | plausibile | fastidio |
| ICH-383 | GEN-9 | low | manutentore | rara | nessuna per l'utente |
| ICH-384 | GEN-12 | low | manutentore | rara | nessuna per l'utente |
| ICH-385 | GEN-10 | low | sviluppatore | plausibile | fastidio |
| ICH-386 | GEN-14 | low | sviluppatore | rara | risultato sbagliato |
| ICH-387 | ENV-6 | low | sviluppatore | rara | fastidio |
| ICH-388 | INP-6 | low | sviluppatore | rara | risultato sbagliato |
| ICH-389 | OVL-9 | low | sviluppatore | rara | risultato sbagliato |
| ICH-390 | NAV-15 | low | manutentore | rara | nessuna per l'utente |
| ICH-391 | NAV-5 | low | sviluppatore | rara | risultato sbagliato |
| ICH-392 | INP-7 | low | utente | plausibile | risultato sbagliato |
| ICH-393 | INP-8 | low | sviluppatore | rara | fastidio |
| ICH-394 | INP-10 | low | sviluppatore | plausibile | fastidio |
| ICH-395 | VIS-9 | low | sviluppatore | plausibile | fastidio |
| ICH-396 | INP-9 | low | utente | rara | fastidio |
| ICH-397 | INP-14 | low | manutentore | artificiale | nessuna per l'utente |
| ICH-398 | NAV-12 | low | manutentore | rara | nessuna per l'utente |
| ICH-399 | NAV-4 | low | utente | plausibile | fastidio |
| ICH-400 | NAV-8 | low | manutentore | rara | nessuna per l'utente |
| ICH-401 | HOS-6 | low | utente | rara | fastidio |
| ICH-402 | VIS-12 | low | manutentore | rara | nessuna per l'utente |
| ICH-403 | VIS-4 | low | utente | plausibile | fastidio |
| ICH-404 | VIS-10 | low | manutentore | rara | nessuna per l'utente |
| ICH-405 | VIS-8 | low | utente | rara | fastidio |
| ICH-406 | VIS-5 | low | utente | plausibile | risultato sbagliato |
| ICH-407 | VIS-7 | low | sviluppatore | rara | fastidio |
| ICH-408 | OVL-5 | low | utente | plausibile | fastidio |
| ICH-409 | OVL-4 | low | utente | rara | fastidio |
| ICH-410 | NAV-9 | low | manutentore | rara | nessuna per l'utente |
| ICH-411 | NAV-14 | low | manutentore | rara | nessuna per l'utente |
| ICH-412 | NAV-13 | low | manutentore | rara | nessuna per l'utente |
| ICH-413 | INP-13 | low | manutentore | rara | nessuna per l'utente |
| ICH-414 | OVL-8 | low | manutentore | rara | nessuna per l'utente |
| ICH-415 | VIS-11 | low | manutentore | rara | nessuna per l'utente |
| ICH-416 | NAV-10 | low | manutentore | rara | nessuna per l'utente |
| ICH-417 | DEP-5 | low | sviluppatore | rara | risultato sbagliato |

## Cosa regge

### Domanda env: Perché ratacharm non dovrebbe funzionare su un terminale e su un sistema reali, fuori dal terminale di test di RatatuiRuby?

- L'uscita normale (q, ctrl+c) o un segnale esterno (TERM, HUP con il terminale ancora aperto, INT, QUIT, USR1) lascia il terminale sporco → Resiste. In tutti i casi echo e icanon tornano attivi, e il flusso finisce con ?1049l, ?25h e mouse, paste e focus spenti. Charming intercetta INT, TERM e HUP; per QUIT e USR1 la SignalException di Ruby passa dagli ensure.
- SIGTSTP seguito da SIGCONT, o TERM+CONT su un'app sospesa come fa kill %1, lascia la shell in raw mode o lo schermo vuoto → Resiste. suspend chiude il terminale prima dello STOP e tutte le modalità passano a l. resume lo ricrea e notify_resize ridisegna il frame intero. TERM+CONT esce pulito.
- Terminali minuscoli o enormi, o un resize durante il disegno, mandano ratatui in panic o fanno sollevare un'eccezione → Resiste. Provato sulle 6 pagine della gallery a 1x1, 2x2, 10x3, 3x1, 1x10, 5x5, 20x4 e 300x100, con PTY 0x0 all'avvio e a metà con la palette aperta, con 200 resize casuali e 120 resize grandi in raffica. Nessuna eccezione, e la CPU torna a 0 subito dopo.
- Il loop degli eventi o i timer girano a vuoto (busy loop) a riposo → Resiste. CPU tra 0 e 0,3% a riposo (hello, gallery, app generata), 2% con lo Spinner a 10 Hz: il poll usa un timeout fino a 50 ms e rilascia il GVL.
- Testo non fidato con escape (OSC 0/52, CSI 2J, DCS, C1 U+009B/U+009D, BEL) arriva al terminale attraverso i componenti → Resiste. Provato con Paragraph grezzo, Ansi.text, List, Viewport con Array e con String, Tabs, Table, StatusBar, Breadcrumbs e Badge: nel flusso di uscita non c'è nessun byte di controllo, perché ratatui li scarta dalle celle.
- Un panic di ratatui (CORE-2) su un TTY vero lascia il terminale in raw mode sull'alt screen → Resiste: il terminale viene ripristinato (?1049l, echo), quindi CORE-2 non è più grave di come è descritto. Il messaggio del panic di Rust però finisce sull'alt screen e si perde.
- stdin da /dev/null o stdout su file impediscono l'avvio o rompono il terminale → Resiste. crossterm legge input e dimensione da /dev/tty: l'app gira (invisibile se stdout va su file) ed esce pulita.
- Senza terminale di controllo (setsid, cron, ssh senza -t) l'app si blocca o tocca il tty → Resiste. Esce con RatatuiRuby::Error::Terminal «No such device or address (os error 6)» e exit 1, senza nulla da ripristinare.
- La digitazione reale di caratteri non ASCII, che la suite non può iniettare, rompe la TextArea, il cursore o la cancellazione → Resiste. In tmux ho digitato è € 😀 日本 é e 👍🏽: il testo è giusto, backspace cancella il grafema intero e il cursore hardware sta alla colonna giusta anche con i glifi larghi.
- I byte SGR reali del mouse, non iniettati, vengono tradotti male → Resiste. Con send-keys -H un click seleziona la riga, e press, drag e release su un'altra riga non contano come click.
- Un tty con O_NONBLOCK, lasciato da un altro programma, fa fallire con EAGAIN le scritture grandi di crossterm → Non riprodotto. La gallery a 300x100 con il lettore fermo per 2 s ha scritto 43 KB senza errori.
- Senza COLORTERM, o con un TERM a pochi colori, arrivano colori truecolor → Resiste. Con TERM xterm-256color, xterm, dumb e vuoto non compare nessun 38;2: il tema segue ColorSupport di Charming.
- Una raffica di tasti su uno schermo grande accumula ritardo → Resiste. 100 tasti in un'unica scrittura nella gallery, a 80x24 e a 300x100, vengono elaborati in meno di 0,25 s.

Copertura: Provato davvero. Ho usato PTY reali con due strumenti: harness python (ptyrun.py e hangup.py: openpty, setsid, TIOCSCTTY, termios letto dallo slave, modalità private del flusso, input residuo) e tmux sul socket separato adv-env (capture-pane, send-keys -H per i byte del mouse, resize-window). Gli script sono in $R/adversarial-env/.

Esempi avviati: hello, gallery (6 pagine via palette), list, textarea, animation, form, select, shell, sidebar_animation, tree, widgets, image. App generata con `ratacharm new envdemo`, poi `generate screen home` e `generate layout`, installata con bundle install --local e GEM_HOME dentro l'app (cartella gen2/). Per confronto ho scritto app Charming pure sul TTY di Charming.

Casi provati:
- uscite: q, ctrl+c, segnali TERM, HUP, INT, QUIT, USR1, TSTP+CONT, TERM+CONT, panic in una view, chiusura del master del PTY;
- dimensioni da 0x0 a 300x100 e raffiche di resize;
- TERM vari senza COLORTERM, e NO_COLOR (solo cattura);
- stdin /dev/null, stdout su file, su /dev/full, su pipe chiusa, nessun tty, O_NONBLOCK;
- CPU a riposo e con i timer, testo ostile, input non ASCII.

Solo letto: il codice Windows (Patches::WindowsAudioSystem, note Windows del Backend), senza difetti nuovi oltre CORE-1 e INP-1. Letti per intero ma provati solo attraverso gli esempi: shell.rb, controller_helpers.rb, view.rb, layout.rb, cli.rb, generators*.rb, viewport.rb, select.rb.

Non provato: l'audio (regola 5: non ho premuto p nella gallery e non ho avviato examples/audio); la resa reale delle immagini Kitty (tmux non la supporta); emulatori grafici che perdono celle al resize.

Incidenti:
- Ho trovato 7 processi orfani dei miei pane tmux, al 60-99% di CPU, e li ho uccisi con SIGKILL. Sono la prova di ENV-1.
- Un pgrep troppo largo mi ha fatto fermare per qualche secondo il server tmux adv-env con SIGSTOP; l'ho ripreso con SIGCONT.
- Il sistema ha messo in coda un mio comando con rm -rf; non l'ho ripetuto e ho usato gen2/.
- Nella cartella c'erano già file di un'esecuzione precedente (orari 17:57-18:16, per esempio hangup.strace e inject_app.rb); non li ho usati.

Nessun processo lasciato attivo, server tmux chiuso. git status del repo invariato.

### Domanda dep: Perché ratacharm non dovrebbe funzionare quando Charming o RatatuiRuby non si comportano come il codice presume?

- Con la PR #26 (3bd34ae) qualche esempio della suite fallisce perché una patch si applica due volte. → Ho eseguito la suite intera con BUNDLE_GEMFILE sul clone della PR #26 (bundle install --local): 1019 esempi, 0 fallimenti. La PR cambia 5 file (audio/system.rb, component_dispatch.rb, controller.rb, runtime.rb, tty_backend.rb) e ogni patch resta idempotente.
- LocalMouseEvent sopra la correzione della PR #26 altera motion o release. → La patch fa local&.with(motion: event.motion, release: event.release): su un evento che ha già quei campi è un'identità. patches_spec passa anche con la PR #26.
- WindowsAudioSystem sopra la PR #26 (che risolve già le estensioni) trova eseguibili sbagliati o termina male. → Script audio_double.rb con host_os mingw32 e un ffplay.exe finto, su main e sulla PR #26: which?, available? e terminate (KILL, poi nil su ESRCH) danno gli stessi risultati. Il doppio ciclo controlla solo nomi in più, come ffplay.exe.exe.
- Lo spostamento di detect_background dentro with_raw_input nella PR #26 rompe l'avvio o la sospensione. → Ratacharm::Backend non risponde né a query_background_color né a with_raw_input: entrambi i rami non fanno nulla. render e suspend, che SafeRender e DeferredSuspend avvolgono, sono identici nella PR.
- Le altre versioni ammesse dal gemspec (charming 0.4.0 da rubygems, ratatui_ruby 1.5.0 e 1.5.1) rompono gli interni usati. → Sono le sole versioni nei vincoli presenti su rubygems. La suite dà 1019 esempi e 0 fallimenti con ciascuna. charming 0.4.0 differisce dal checkout solo per un URL in welcome/show_view.rb.
- Testo con ESC o CSI C1 (U+009B) arriva alle celle di ratatui e inietta sequenze nel terminale. → esc_cells.rb: ratatui scarta i caratteri di controllo dalle celle. Restano solo i frammenti stampabili, già segnalati come CORE-6.
- Canvas passa a ratatui forme con coordinate estreme (1e308, NaN, Infinity, bounds degeneri) e va in panic o si blocca come Chart (CD-04). → canvas_hang.rb, ogni caso in un fork con timeout di 5 s: tutti ok, nessun panic e nessun blocco.
- Contenuti oltre u16 (riga di 70k colonne, Tabs da 100k colonne, List, Table, StatusBar, Breadcrumbs, titolo di Block, Sparkline da 70k punti) mandano ratatui in panic come VIS-1. → u16_probe.rb in un fork: tutti ok. ratatui taglia il contenuto all'area. Solo lo scroll esplicito di Modal cede (DEP-2).
- ClippedFrame#clip cede con rect oltre u16, negativi, enormi (2**40) o Float, perché Rect#intersection è nativo. → clip_rects.rb: tutti disegnano o saltano senza errori. Solo Rect.new(width: nil) solleva TypeError, che è un errore dell'app.
- ClippedFrame non ha qualche metodo di RatatuiRuby::Frame e una view solleva NoMethodError. → frame_api.rb: manca solo flush_a11y_capture, che RatatuiRuby.draw chiama sul frame nativo, non su quello passato alla view.
- Dopo un panic di ratatui (fatal) il terminale resta in raw mode perché gli ensure non girano. → panic_ensure.rb: gli ensure e at_exit girano anche con fatal e terminal_active? resta true. Runtime#run e Ratacharm.run ripristinano il terminale. L'app muore, ma il terminale torna normale.
- Theme.style intercetta l'errore sbagliato per un token mancante e un tema personalizzato incompleto fa sollevare il draw. → Charming UI::Theme#style solleva proprio ArgumentError 'unknown theme token', ed è l'errore che theme.rb intercetta.
- Con la palette di Shell aperta un binding :global su escape, invio o frecce ruba il tasto: parità rotta con Charming::Shell::Palette, che sta al livello 1 di KeyDispatch. → Riprodotto (palette_global.rb: down esegue next_page, escape esegue back, la palette resta aperta). Però il README, sezione Overlays, documenta che i binding globali su chord e tasti con nome passano prima. Non lo segnalo.
- Lo stato del focus salvato da persist_session torna con stringhe al posto dei simboli e lascia scope fantasma (palette invisibile che cattura i tasti). → Charming esclude :focus_state e :command_palette dal salvataggio (INTERNAL_SESSION_KEYS in application.rb:260). Inoltre Shell#screen_exited chiude la palette prima di save_session.
- L'ordine dei require di charming/test_helper e ratacharm/test_helper fa vincere il matcher render_text di Charming sui body ratacharm. → Spec in /home/ichelema/.claude/tmp/claude-1001/-Dati-Sviluppo-Progetti-Personali-20260827-ratacharm/3d0dfa1f-f81b-4a37-8eaa-5bbb492fc981/scratchpad/review/adversarial-dep/order: con tutti e due gli ordini passa. Fallisce solo senza ratacharm/test_helper, e lo spec_helper generato lo richiede sempre.
- db:install di Charming non trova i suoi punti d'aggancio nei file generati da ratacharm. → DatabaseInstaller cerca `require "zeitwerk"` e `spec.add_dependency "charming"`. Il root_file e il gemspec_dependencies di ratacharm li hanno tutti e due (letto, non eseguito).
- Un incolla con \r\n o \r da crossterm arriva come caratteri sbagliati in TextArea. → TextArea#sanitize trasforma \r\n? in \n, come il TextArea di Charming (letto).

Copertura: Eseguito davvero, ogni script da /Dati/Sviluppo/Progetti/Personali/20260827_ratacharm con timeout:
- Suite intera contro la PR #26 (clone in charming-pr26, Gemfile in adversarial-dep): 1019 esempi, 0 fallimenti.
- Suite intera contro charming 0.4.0 da rubygems e contro ratatui_ruby 1.5.0 e 1.5.1 (GEM_PATH sulla cartella gems): verde. La cartella aveva già clone, gem e alcuni script di un tentativo precedente con lo stesso label. Ho rieseguito tutto ciò che cito.
- Simulazione di on_change su una copia di charming (ch-onchange): 9 fallimenti.
- Script in adversarial-dep/scripts: error_resize_cases.rb, error_resize_shrink.rb, modal_u16.rb, modal_u16_e2e.rb, run_app_error_quit.rb, press_vs_backend.rb, press_space.rb, palette_global.rb, audio_double.rb, canvas_hang.rb, u16_probe.rb, panic_hunt.rb, clip_rects.rb, esc_cells.rb, frame_api.rb, panic_state.rb, panic_ensure.rb.
- Spec sull'ordine dei require in adversarial-dep/order.
- DEP-1 e DEP-4 rieseguiti anche sulla PR #26: stesso output.

Solo letto:
- I file critici della lista.
- Di Charming: runtime, controller, focus, dispatch, KeyDispatch, ComponentDispatch, rendering, class_methods, test_helper, Shell::Palette e Shell::Sidebar, Audio::System e Player, CLI, AppGenerator, ScreenGenerator, DatabaseInstaller, Theme, ANSICodes, Result, API_POLICY.
- Di RatatuiRuby: poll_event, events.rs (le release dei tasti sono filtrate in Rust), init.rs, resize_terminal, terminal_lifecycle, output_guard, Event::Key.
- Le patch confrontate una per una con upstream e con la PR #26: tutte innocue dove la correzione c'è già.

Osservazioni non segnalate:
- Modal usa RatatuiRuby._paragraph_line_count, un'API con underscore che `~> 1.5` non garantisce. C'è un commento ponytail e funziona da 1.5.0 a 1.5.2.
- Gli interni di Charming usati (layout_body, commit_render_artifacts, resolved_focus_ring, display_value, local_mouse_event) sparirebbero in silenzio se venissero rinominati. Ricade in GEN-8.
- Un mio comando con rm -rf è finito in coda per l'approvazione. Non l'ho ripetuto: ho usato una cartella nuova, ch-onchange.

Non provato: Windows reale (AltGr, Ctrl+Break, eventi di rilascio dei tasti), terminali reali con crossterm (solo il terminale di test), app --database.

### Domanda hos: Perché ratacharm non dovrebbe funzionare quando l'input è ostile o arriva in un ordine che nessuno ha previsto?

- Testo ostile mostrato a schermo (OSC 0, OSC 52, CSI 2J, ?1049l, CSI e OSC in forma C1, DCS, NUL, BS, CR) arriva al terminale reale come sequenza attiva. → ratatui toglie C0 e C1 dalle celle e Ansi rimuove gli OSC. Nel log PTY di .../pty/hostile_app.rb (Paragraph, List, Table, Tabs, Viewport String e Array, titolo di Block, StatusBar, Breadcrumbs, body String) ci sono solo le sequenze di crossterm. Resta solo U+202E (Cf, bidi), che passa dentro le celle di List, Table e StatusBar ma non in Paragraph: è un comportamento di ratatui, non un escape.
- Fuzz con seed fissi 1..5 (400-600 passi di tasti, mouse, paste, draw a 0x0 o con origine negativa, dati sostituiti) rompe TextInput, TextArea, Select, Viewport, Table, Tree o Form. → Con input che il runtime può davvero produrre non ci sono né eccezioni né invarianti violati (.../fuzz.rb con NONNEG=1). Fuori dal runtime ci sono due casi: una y locale negativa (Tree: RangeError, Select: sceglie options[-2]), che l'hit-testing di Charming non consegna mai; e un segno combinante isolato in testa al valore, che porta il cursore dentro un grafema e fa parte del normale editing. L'unico difetto reale è il Latin-1 (HOS-3).
- Una sequenza casuale di eventi sul runtime reale (palette, tema, modale, toast, help, paste, drag, resize a 0x0 e 1x1 a metà interazione) porta la galleria all'ErrorScreen o a un'eccezione. → .../fuzz_gallery.rb con i seed 1..8 e fino a 250 eventi (159-230 frame per run) non mostra mai l'ErrorScreen né eccezioni. Le coordinate negative non si possono iniettare (sono u16, come sul terminale).
- Nomi ostili alla CLI (../x, path assoluto, spazi, newline, unicode, -x, _x, vuoto, Demo) scrivono fuori dalla destinazione. → Name di Charming (VALID_NAME = /\A[a-z][a-z0-9_]*\z/) li rifiuta tutti con "Invalid name" e non viene scritto nulla. --style di generate layout è validato. Le ACTION sono già coperte da GEN-1 e GEN-2.
- Dimensioni estreme mandano in overflow i Rect u16 o bloccano l'app. → Un Select con 70.000 opzioni apre, va a End e sceglie correttamente al click (.../probe_select_huge.rb, 0,08 s). Ansi.text su 1 MB di escape patologici impiega al massimo 256 ms. Paste da 100k in Palette e Autocomplete: draw da 70 ms. Un paste da 1 MB in TextInput o TextArea funziona, ma ogni tasto costa circa 0,7 s: è più lento, non rotto.
- Un a capo nelle etichette (nome di file con \n) sposta le righe di List, Select o Tree e il click sceglie l'elemento sbagliato. → ratatui disegna ogni item su una sola riga e toglie il \n, quindi il click cade sull'elemento giusto (.../probe_newline_labels.rb).
- Chart con una sola etichetta y causa il panic di ratatui (divisione per zero). → Il panic esiste in ratatui (lo ho visto con il widget nudo in .../probe_cells.rb), ma Components::Chart aggiunge un'etichetta vuota (chart.rb:105).
- Un timeout negativo, NaN o enorme arriva a poll_event e causa un panic di Duration. → Charming limita read_timeout a 0..0.05, il Backend usa 0.05 di default e RatatuiRuby rifiuta i valori negativi.

Copertura: Eseguito davvero (script e output in $R/adversarial-hos/):
- larghezze e celle con caratteri di controllo (probe_width.rb, probe_cells.rb);
- un'app ostile in un PTY con script -qfec e l'analisi dei byte (pty/hostile_app.rb);
- il fuzzer di componente fuzz.rb su 7 componenti con i seed 1..5, in tre varianti;
- il fuzz del runtime della galleria (fuzz_gallery.rb, seed 1..8, con un Audio::Player finto);
- Latin-1, Windows-1252 e Shift_JIS a livello di componente ed end-to-end;
- i crash dell'ErrorScreen: JSON in PTY, headless, parità con il runtime di Charming, messaggi BINARY, locale C;
- il blocco di Canvas: soglia, PTY e segnali TERM, INT e KILL; l'ho fermato con SIGKILL e ho controllato che non restassero processi;
- tendina sopra un pane (select_over_list.rb, form_zorder.rb);
- misura dei caratteri di controllo nel Viewport;
- paste grandi, body String enormi, Ansi patologico, Select con 70k opzioni, etichette con \n;
- nomi ostili a `ratacharm new`, eseguiti in gen/cwd.

Il repo non è cambiato (git status pulito, a parte i file non tracciati che c'erano già).

Solo letto, senza esecuzione:
- DeferredSuspend/SIGTSTP e input_pending? con coalesce_input, a parte la lettura dell'EventLoop;
- il percorso Windows del Backend;
- i generatori screen, view, controller e layout con nomi ostili (ho verificato solo la validazione di Name e di --style);
- layout.rb e view.rb (assign con nomi di Kernel);
- Shell con scope annidati.

Note:
- Nella cartella c'erano file lasciati da un run precedente della stessa label (17:52-18:16). Ho rieseguito io quelli che cito (crash_json_app.rb, error_sgr.rb, c_locale_crash.rb, form_zorder.rb, errscreen_msgs.rb, paste_big.rb) e riporto solo i miei output.
- Un comando con `rm -f` è stato messo in coda dal sistema e non è stato eseguito. Ho usato un file di log nuovo.
- errno_sgr_crash.rb non va in crash, perché la Filepicker passa un path assoluto lungo e l'ErrorScreen taglia la riga prima dell'SGR. Il crash di HOS-2 richiede che l'SGR cada nella parte visibile del messaggio.

Rischi residui:
- La soglia di HOS-1 dipende dalla larghezza del pane: circa 2e306 diviso per i punti per riga.
- HOS-5 è codice di Charming. Va corretto con una patch di ratacharm, oppure upstream.

## Finding

### ENV-1 · critical · lib/ratacharm/backend.rb:35

**Quando il terminale si chiude (finestra, SSH, pane tmux) l'app resta viva al 100% di CPU, ignora SIGHUP e SIGTERM e non salva la sessione**

- Fonte: avversaria env (robustness). Verifica: CONFIRMED, prova rieseguita dall'orchestratore.
- Scenario: Vale per ogni app ratacharm (hello, gallery, app generata). L'utente chiude la finestra o la scheda, la connessione SSH cade, oppure il pane tmux viene chiuso. Il processo non esce. Resta orfano e occupa un core al 100% per sempre. Non reagisce a SIGHUP, SIGTERM e SIGINT: si ferma solo con SIGKILL. Con persist_session la sessione non viene mai salvata, quindi i dati vanno persi. Con il TTY di Charming la stessa app esce in 0,1 s e salva la sessione.
- Prova: Script: $R/adversarial-env/hangup.py. Avvia l'app in un PTY e ne chiude il master dopo il primo frame. Comando: cd /Dati/Sviluppo/Progetti/Personali/20260827_ratacharm && timeout 40 python3 <cartella>/hangup.py 4 -- bundle exec ruby examples/hello/app.rb. Output su hello: {"exited_after_hangup_s": null, "cpu_percent_while_orphaned": 99.8, "alive_after_SIGTERM": true, "killed_with": "SIGKILL"}. Gallery: 100.0. App generata (gen2/envdemo, bundle exec exe/envdemo): 100.0. Charming puro (pure_charming.rb): {"exited_after_hangup_s": 0.1}. persist_app.rb, con 3 spazi prima della chiusura: con charming sessions/charming.json contiene {"presses":3}; con ratacharm il file manca (MISSING). Durante la review ho trovato 7 processi orfani lasciati dai miei pane tmux chiusi (gallery, textarea, list, hello): stato R, CPU tra il 60 e il 99%, fd 0-2 su /dev/pts/N (deleted), ancora vivi dopo SIGTERM, SIGHUP e SIGINT. Li ho uccisi con SIGKILL. Causa: read_event (riga 111) e input_pending? (riga 119) chiamano RatatuiRuby.poll_event. poll_event entra in crossterm 0.29.0 (src/event/source/unix/mio.rs:95-118), dove il loop di read() non esce né con Ok(0) né con EIO. Lo fa dentro rb_thread_call_without_gvl senza funzione di sblocco (ratatui_ruby ext/ratatui_ruby/src/events.rs:391), quindi Ruby non riprende mai il controllo per eseguire i trap.
- Correzione proposta: Non bloccarsi dentro crossterm. Aspettare l'input dal lato Ruby con IO.select sul tty (stdin se è un tty, altrimenti /dev/tty): l'attesa si interrompe con i segnali e il trap HUP di Charming chiude il loop. Chiamare poll_event(timeout: 0.0) solo quando il tty ha dati (io/wait, nread > 0). Un tty leggibile con nread 0 è un hangup: sollevare EOFError, così l'ensure di Runtime#run salva la sessione e ripristina il terminale. Segnalare upstream il loop di crossterm e la funzione di sblocco mancante in RatatuiRuby.

### CORE-1 · high · lib/ratacharm/backend.rb:115

**AltGr su Windows: i caratteri arrivano come ctrl+alt senza char e non si possono digitare**

- Fonte: revisione (correctness). Verifica: PLAUSIBLE.
- Unito con INP-1 (lib/ratacharm/backend.rb:115): Su Windows i caratteri scritti con AltGr (@ # [ ] { } €) non arrivano a nessun campo di testo
- Scenario: Windows con tastiera italiana. In un TextInput l'utente digita «me», poi AltGr+ò («@»), poi «x.it» e invio. crossterm riporta AltGr come Char('@') con CONTROL|ALT. key_event toglie il char perché ctrl è vero (riga 115) e character_event? scarta il chord: il valore inviato è «mex.it». Lo stesso succede con # [ ] { } € e con ogni carattere AltGr dei layout europei. Il TTY di Charming su Windows legge il carattere già tradotto (tty-reader WinConsole, _getch) e digita «@».
- Prova: Script $R/review-core/altgr.rb. Inietta l'evento che crossterm 0.29 emette su Windows (code «@», modifiers [ctrl, alt]): KeyModifiers::from(ControlKeyState) trasforma LEFT_CTRL_PRESSED|RIGHT_ALT_PRESSED in CONTROL|ALT. Output: «log: submit=mex.it»; evento tradotto [:"@", nil, true, true, false]. In lib/ non c'è nessuna gestione di AltGr. handoff.md:95 elenca AltGr tra i controlli non fatti. Host Windows non disponibile: riprodotto per simulazione con inject_test_event.
- Verificatore: Succede solo su Windows. Su questo host Linux è il terminale a tradurre AltGr, e crossterm riceve già '@'. Il codice di crossterm 0.29 conferma che su Windows AltGr arriva come Char('@') con CONTROL|ALT. RatatuiRuby passa i modificatori senza toccarli, e backend.rb:115 toglie il char quando ctrl è vero. Il TTY di Charming legge con _getch il carattere già tradotto. Non è un limite accettato: handoff.md:95 cita AltGr solo tra i controlli non fatti. Per chi usa layout europei succede in un percorso comune (TextInput): resta high. Prova: Rieseguito $R/review-core/altgr.rb: «log: submit=mex.it» e [:"@", nil, true, true, false]. /run/media/ichelema/SPHYNX/msys64/home/Sphynx/.cargo/registry/src/index.crates.io-1949cf8c6b5b557f/crossterm-0.29.0/src/event/sys/windows/parse.rs:79-98 (LEFT/RIGHT_CTRL → CONTROL, LEFT/RIGHT_ALT → ALT), :205 e :279-291 (u_char stampabile → KeyCode::Char con quei modificatori). /home/ichelema/.local/share/mise/installs/ruby/4.0.7/lib/ruby/gems/4.0.0/gems/ratatui_ruby-1.5.2-x86_64-linux/ext/ratatui_ruby/src/events.rs:92-93 e :540-547. /home/ichelema/.local/share/mise/installs/ruby/4.0.7/lib/ruby/gems/4.0.0/gems/tty-reader-0.9.0/lib/tty/reader/win_api.rb:18-20 (_getch).
- Correzione proposta: In key_event, quando ctrl e alt sono veri e il code è un carattere stampabile che non è una lettera ASCII, trattarlo come testo: char = code, ctrl e alt falsi (è la regola di reedline per AltGr). Aggiungere la spec in backend_spec.

### MVC-1 · high · lib/ratacharm/shell.rb:118

**Shell#screen_exited costruisce il focus all'uscita: uno slot che solleva rompe quit e navigazione**

- Fonte: revisione (robustness). Verifica: CONFIRMED, prova rieseguita dall'orchestratore.
- Scenario: Un controller con Shell (ogni ApplicationController generato) ha uno slot la cui factory solleva, per esempio `slot(:items) { List.new(items: Item.all) }` in un'app --database prima di db:migrate. Il primo draw mostra l'ErrorScreen e l'utente preme q. Nell'ensure di Runtime#run parte exit_controller, poi Shell#screen_exited → close_palette_scope → palette_open? → focus. Il focus non esiste ancora, quindi resolved_focus_ring istanzia ogni slot e la factory solleva di nuovo dentro l'ensure. L'app esce con un backtrace. Restano da fare restore_signal_handlers, lo shutdown del task executor, save_session (la sessione persistita si perde) e restore_terminal del Runtime. Nei test run_app solleva e lascia attivo il trap INT del Runtime morto: ctrl+c non ferma più il processo. Anche una schermata che naviga prima di disegnare (redirect) costruisce tutti i suoi slot quando esce, e se uno solleva la navigazione fallisce.
- Prova: $R/review-mvc/probe_exit_slot_raises.rb → "shell=false: quit cleanly, frames=1, error screen=true / save_session called: true; INT handler restored: true" contro "shell=true: run_app raised RuntimeError: no such table: items / from: lib/ratacharm/shell.rb:91 palette_open? <- shell.rb:134 close_palette_scope <- shell.rb:119 screen_exited / save_session called: false; INT handler restored: false". probe_exit_slot_raises_int.rb (stessa cartella) → "SIGINT swallowed: the process is still running"; dopo un run_app normale lo stesso SIGINT chiude il processo con exit 130. probe_exit_redirect_noraise.rb → "shell=true: ... slot factories run on exit: [:report]" contro shell=false [].
- Verificatore: Riprodotto, anche in una variante più comune. Shell#screen_exited chiama close_palette_scope, poi palette_open? e focus. focus costruisce il ring alla prima lettura (focus_management.rb:11-16), e resolved_focus_ring costruisce ogni slot. La Shell di Charming non definisce screen_exited. Uno slot che non si può costruire rompe sia l'uscita con q sia la navigazione, anche nel caso comune di una guardia che manda al login prima del draw. Prova: Rieseguito $R/review-mvc/probe_exit_slot_raises.rb. shell=false: «quit cleanly, frames=1, error screen=true / save_session called: true; INT handler restored: true». shell=true: «run_app raised RuntimeError: no such table: items», backtrace shell.rb:91 ← :134 ← :119, «save_session called: false; INT handler restored: false». probe_exit_slot_raises_int.rb: «SIGINT swallowed: the process is still running». Script mio $R/verify-core/mvc1_guard.rb (guardia che manda a :login, slot che legge session[:user]): shell=false «["login screen", ""]»; shell=true frame 0 e 1 «NoMethodError» e poi «run_app raised NoMethodError: undefined method 'fetch' for nil».
- Correzione proposta: In screen_exited toccare il focus solo se è già stato costruito (`close_palette_scope if @focus`) oppure leggere lo stato degli scope in sessione senza costruire il ring: l'uscita non deve istanziare slot.

### MVC-2 · high · lib/ratacharm/test_helper.rb:86

**run_app scrive sul terminale reale le sequenze OSC dell'app (appunti, notifiche, titolo, immagini)**

- Fonte: revisione (security). Verifica: CONFIRMED, prova rieseguita dall'orchestratore.
- Scenario: Un'app usa gli helper documentati di Charming (copy, notify, set_title, bell) oppure Components::Image con register_transmit, e viene testata con run_app. run_app usa il Backend vero: Backend#write_escape scrive le sequenze su $stdout, cioè nel terminale di chi lancia rspec o nel log della CI. OSC 52 sovrascrive gli appunti di sistema con i dati del test, OSC 9 apre notifiche desktop, OSC 0 cambia il titolo, Kitty o Ghostty ricevono le trasmissioni delle immagini. Il modulo dichiara «headless — no TTY needed». Il MemoryBackend di Charming invece registra le sequenze in `escapes` senza scriverle, mentre run_app non permette di verificarle.
- Prova: $R/review-mvc/probe_escapes.rb, con $stdout sostituito da uno StringIO → "written to the real stdout during run_app: \e]52;c;aHR0cHM6Ly9leGFtcGxlLmNvbS90ZXN0LWZpeHR1cmU=\a\e]9;Copied!\a\e]0;links - test\a". spec/integration/examples_spec.rb aggira il problema solo per Image (plain_terminal). /Dati/Sviluppo/Vendor/charming/lib/charming/internal/terminal/memory_backend.rb:70 registra le sequenze in @escapes.
- Verificatore: Riprodotto. run_app usa il Backend vero (test_helper.rb:86), e write_escape (backend.rb:72-75) scrive su $stdout. Le sequenze di copy, notify, set_title e bell arrivano al terminale di chi lancia rspec: appunti sovrascritti, notifiche, titolo. Il MemoryBackend di Charming le registra senza scriverle (memory_backend.rb:70-73). Non è critical: le sequenze vengono dall'app sotto test e Charming le sanifica, quindi non è un'iniezione. Resta il comportamento sbagliato di una funzione documentata come headless (test_helper.rb:10, README:424). Prova: Rieseguito $R/review-mvc/probe_escapes.rb, con $stdout sostituito da uno StringIO: «frames: 2» e «written to the real stdout during run_app: "\e]52;c;aHR0cHM6Ly9leGFtcGxlLmNvbS90ZXN0LWZpeHR1cmU=\a\e]9;Copied!\a\e]0;links - test\a"». Nei documenti nessun limite accettato su stdout o escape.
- Correzione proposta: In run_app usare una sottoclasse di Backend in cui write_escape accumula le sequenze in un array invece di scriverle su $stdout, ed esporle (per esempio restituite insieme ai frame).

### VIS-1 · high · lib/ratacharm/components/bar_chart.rb:89

**BarChart passa a ratatui tutte le barre dopo l'offset: con migliaia di barre la larghezza u16 va in overflow e ratatui va in panic**

- Fonte: revisione (robustness). Verifica: CONFIRMED, prova rieseguita dall'orchestratore.
- Scenario: BarChart.new(data:) con 16_420 barre e i default (bar_width 3, bar_gap 1), pane di 80 colonne. Alla 35ª pressione di right l'offset arriva a 16 e restano 16_404 barre. ratatui calcola la larghezza del gruppo in u16: 16_404*3 + 16_403 = 65_615, che diventa 79 e sta negli 80 disponibili. Allora disegna tutte le barre fuori dal buffer e va in panic con 'index outside of buffer'. In Ruby arriva un fatal, che SafeRender (rescue StandardError) non intercetta: l'app termina con exit 1 e lo stato va perso. Con barre più larghe ne bastano meno: 1873 con bar_width 30/bar_gap 5, 2979 con 20/2, 5958 con 10/1. Lo scroll documentato attraversa sempre queste finestre quando i dati superano la soglia.
- Prova: $R/review-vis/e2e_bar_many.rb (run_app reale). Con PRESSES=34: 'frames: 35'. Con PRESSES=35: "panicked at .../ratatui-core-0.1.0/src/buffer/buffer.rs:250:13: index outside of buffer: the area is Rect { x: 0, y: 0, width: 80, height: 6 } but index is (80, 4)" e poi 'run_app -> fatal: index outside of buffer ...'. probe_bar_many.rb (stessa cartella): 16_384 barre OK, 16_385/16_390/16_404 RAISED fatal, 16_405 e 20_000 OK. probe_bar_wide.rb: fatal con 1873 (30/5), 5958 (10/1) e 2979 (20/2) barre. pty_bar_panic.rb dentro `script` (PTY reale): pty_after.txt contiene 'error=fatal: index outside of buffer ...'. Il processo esce con EXIT=1; il terminale viene ripristinato (1049h=1, 1049l=1, icanon ed echo attivi). La direzione orizzontale non va in panic nelle prove (probe_bar_h3.rb).
- Verificatore: Riprodotto con il runtime reale. Il panic di ratatui (overflow u16 della larghezza del gruppo) arriva come fatal, che SafeRender non intercetta: l'app muore. Lo scroll è una funzione documentata e attraversa sempre la finestra critica quando i dati superano la soglia (circa 16k barre con i default, meno con barre larghe). ClippedFrame e CD-03 non coprono questo caso. Prova: Rieseguito $R/review-vis/e2e_bar_many.rb. Con PRESSES=34: 'frames: 35'. Con PRESSES=35: "panicked at .../ratatui-core-0.1.0/src/buffer/buffer.rs:250:13: index outside of buffer: the area is Rect { x: 0, y: 0, width: 80, height: 6 } but index is (80, 4)" e poi 'run_app -> fatal: index outside of buffer ...'. Codice: bar_chart.rb:89 passa bars: all.drop(@offset), cioè tutte le barre dopo l'offset.
- Correzione proposta: Passare a ratatui solo le barre che entrano: bars: all.drop(@offset).first(fitting). Il max: resta calcolato su tutte, come oggi. Così la colonna delle etichette orizzontali smette di allargarsi per etichette di barre non visibili (probe_bar_h2.rb: 'b0     1' con 16_000 barre). Aggiungere una spec con 16_390 barre.

### CORE-2 · medium · lib/ratacharm/renderer.rb:71

**Gauge o LineGauge annidato in Block, Layout, Overlay o Center con ratio fuori da 0..1: panic di ratatui, l'app muore**

- Fonte: revisione (robustness). Verifica: CONFIRMED.
- Scenario: Una view disegna Block.new(title: "Upload", children: [Gauge.new(ratio: fatto.to_f / totale)]) e un task supera il totale (ratio 1.5). ClippedFrame#safe controlla solo il widget passato direttamente a render_widget. Il Gauge annidato arriva a ratatui, l'assert va in panic e Ruby riceve un `fatal`, che SafeRender (rescue => e) non intercetta. L'app esce con stato 1 e senza ErrorScreen; il terminale viene ripristinato.
- Prova: Script $R/review-core/nested_gauge.rb: con il Gauge diretto disegna; con block, layout, overlay e center stampa «rescued fatal: Ratio should be between 0 and 1 inclusively.» (panic in ratatui-widgets-0.3.0/src/gauge.rs:98). Anche il LineGauge annidato dà FATAL (panic_probe.rb line_gauge_in_layout). In PTY (pty_check.rb nested con pty_app.rb): «exit status: 1», testo del panic a schermo, terminale ripristinato. README.md:146-147 e memory/ratatui-ruby.md:13-14 promettono la protezione per tutto ciò che si disegna sul frame del Renderer.
- Verificatore: Riprodotto. ClippedFrame#safe controlla solo il widget passato direttamente a render_widget. Un Gauge o un LineGauge tra i figli di Block, Layout, Overlay o Center arriva a ratatui e va in panic: un fatal che SafeRender non intercetta. È una correzione incompleta di DRAW-4. Non è un limite accettato: memory/ratatui-ruby.md:13-14 e README:146 promettono la protezione. Prova: Rieseguito $R/review-core/nested_gauge.rb: con direct disegna «████████done ███████». Con block, layout, overlay e center stampa «rescued fatal: Ratio should be between 0 and 1 inclusively.». panic_probe.rb line_gauge_in_layout → «FATAL fatal: Ratio should be between 0 and 1 inclusively.». pty_check.rb nested → «exit status: 1», «panic text: "Ratio should be between 0 and 1 inclusively."», echo e icanon ripristinati. pty_check.rb ok → «exit status: 0».
- Correzione proposta: In ClippedFrame#safe sanificare anche i figli dei contenitori (Block#children, Layout#children, Overlay#layers, Center#child) con with(...). In alternativa documentare il limite nel README e in memory/ratatui-ruby.md.

### CORE-3 · medium · lib/ratacharm/component.rb:33

**Pane con origine negativa: il click colpisce la riga sbagliata**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Unito con NAV-3 (lib/ratacharm/controller_helpers.rb:183): Pane con origine negativa: il click seleziona la riga sbagliata (correzione DRAW-7 incompleta)
- Scenario: Terminale di 4 righe. Una view ancora una List in basso con y: area.height - 6, quindi y = -2. NonNegativeArea disegna la List dalla riga 0 (spostata, non tagliata), ma ControllerHelpers#mouse_target registra il rect non ritagliato. Charming calcola quindi y locale = riga + 2. Un click sulla riga che mostra «alpha», seguito da invio, manda «gamma» a on_select.
- Prova: Script $R/review-core/negative_pane_click.rb. Primo frame: «> alpha» in riga 0. Dopo click(1, 0), release e enter: «picked=gamma». component.rb:27-35 sposta l'area; controller_helpers.rb:183-188 converte il rect così com'è. README.md:162-164 chiede rect uguali per draw e controller; README.md:141-144 descrive lo spostamento.
- Verificatore: Riprodotto. NonNegativeArea (component.rb:27-35) disegna la List da y=0. mouse_target (controller_helpers.rb:183-188) registra invece il rect con y=-2, quindi Charming calcola y locale = riga + 2. Nessun limite accettato riguarda il mouse: è un effetto non coperto da DRAW-7. Caso limite (terminale di 4 righe). Prova: Rieseguito $R/review-core/negative_pane_click.rb (26x4). Primo frame: «> alpha» in riga 0. Dopo click(1,0), release e enter: «  alpha      picked=gamma».
- Correzione proposta: Registrare come mouse target la stessa area che NonNegativeArea passa al componente (x e y portati a 0, dimensioni ridotte). Basta un helper unico in Component, usato anche da ControllerHelpers#mouse_target.

### CORE-4 · medium · lib/ratacharm/ansi.rb:126

**SGR truecolor con componenti omessi: ArgumentError al disegno**

- Fonte: revisione (robustness). Verifica: CONFIRMED.
- Nota dell'orchestratore: con HOS-2: un messaggio d'errore con un SGR truecolor incompleto fa uscire l'app.
- Unito con HOS-2 (lib/ratacharm/ansi.rb:126): CORE-4 è più grave: un messaggio d'errore con un SGR truecolor incompleto fa uscire l'app
- Scenario: Un Viewport o un Paragraph mostra testo con «\e[38;2;255;;m» (per ECMA-48 i parametri vuoti valgono 0 e i terminali lo accettano) o un SGR troncato come «\e[38;2;255;0m». split(";") scarta i vuoti finali e format("#%02x%02x%02x", ...) riceve meno di tre valori: ArgumentError «too few arguments». Il draw fallisce, compare l'ErrorScreen e ogni tasto lo ridisegna con lo stesso errore, finché l'utente non esce con q.
- Prova: Script $R/review-core/ansi_probe.rb: tre casi «RAISES ArgumentError: too few arguments»; anche screen_text di un body String solleva. Script ansi_viewport.rb: «Paragraph draw RAISES ArgumentError» e «Viewport draw RAISES ArgumentError». Il commento ad ansi.rb:121-122 e la spec «ignores malformed extended colors instead of raising» promettono il contrario.
- Verificatore: Riprodotto. split(";") scarta i parametri vuoti finali, e codes[index + 2, 3] può avere meno di tre valori: format solleva ArgumentError dentro Ansi.text. La spec «ignores malformed extended colors instead of raising» (ansi_spec.rb:65-67) prova solo 38;9. Con contenuto non affidabile l'ErrorScreen ritorna a ogni ridisegno. Prova: Rieseguito $R/review-core/ansi_probe.rb: «truncated truecolor 38;2;R;G "RAISES ArgumentError: too few arguments"», uguale con 38;2 e 48;2;R, e «screen_text RAISES ArgumentError: too few arguments». ansi_viewport.rb: «Paragraph draw RAISES ArgumentError: too few arguments» con \e[38;2;255;;m e «Viewport draw RAISES ArgumentError: too few arguments» con \e[48;2;0;128m.
- Correzione proposta: Usare split(";", -1) per tenere i parametri vuoti. In extended_color completare i valori mancanti con 0, oppure ignorare il colore quando ne mancano. Aggiungere la spec.

### CORE-5 · medium · lib/ratacharm/renderer.rb:14

**Gli escape registrati durante il draw vanno persi: un Image di Charming dentro Embed non compare mai**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: Su Kitty un controller disegna Embed.new(Charming::Components::Image.new(source:, rows:, cols:)). Il render di Charming registra la trasmissione con Escape.register e marca la sorgente come trasmessa. Ratacharm però disegna in Runtime#render, fuori da Escape.collecting, e lì register non fa nulla. L'immagine non arriva al terminale, e non arriverà più: transmitted? è già vero. README.md:321-323 dice che Embed ospita qualsiasi componente Charming.
- Prova: Script $R/review-core/embed_escape.rb: «ratacharm: source transmitted?=true escapes written=[]»; con la stessa Image in una view a stringhe: «charming: source transmitted?=true escapes written=["\e_Ga=t,f=100"]». In Charming escape.rb:37-42 register è un no-op fuori da una raccolta; presentation/components/image.rb:31 registra la trasmissione nel render.
- Verificatore: Riprodotto. Charming raccoglie gli escape solo durante il dispatch (runtime.rb:78 e :95). Embed chiama component.render nel draw (embed.rb:53-55 e 67-74), dentro Runtime#render, dove Escape.register non fa nulla (escape.rb:37-42). L'Image di Charming marca comunque la sorgente come trasmessa (image.rb:30-33), quindi non riprova più. README:321-323 promette qualsiasi componente Charming in Embed. Solo l'Image di ratacharm documenta register_transmit. Prova: Rieseguito $R/review-core/embed_escape.rb: «ratacharm: source transmitted?=true escapes written=[]» contro «charming: source transmitted?=true escapes written=["\e_Ga=t,f=100"]».
- Correzione proposta: Una patch su Runtime#render, come SafeRender: raccogliere gli escape del draw con Charming::Escape.collecting e scriverli subito dopo con flush_escapes. In alternativa documentare il limite in README ed Embed.

### CORE-6 · medium · lib/ratacharm/ansi.rb:12

**Escape non CSI restano nel testo: «(B» di tput sgr0, «7» e «8» di ESC 7/ESC 8, payload DCS e APC**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: Un Viewport mostra un log catturato da uno script che usa tput (tput sgr0 emette «\e(B\e[m») o una barra di progresso con ESC 7/ESC 8. OTHER_ESCAPES copre solo OSC, CSI e gli escape di due byte con finale 0x40-0x5F. ESC ( B, ESC 7, ESC 8 ed ESC c restano nel testo; ratatui scarta solo il carattere ESC e mostra «error(B done» e «7progress 50%8». Anche il payload di DCS e APC (\eP…\e\\, \e_…\e\\) compare come testo. Ansi.strip ha lo stesso difetto.
- Prova: Script $R/review-core/ansi_viewport.rb, con l'output reale di `TERM=xterm-256color tput setaf 1` e `tput sgr0`: il Viewport mostra «error(B done» e «7progress 50%8». Script ansi_probe.rb: restano «\e7saved\e8 done», «\ecafter reset», «1$r0mvisible?» e «Ga=T;AAAAimg»; strip restituisce «bold\e(B plain».
- Verificatore: Riprodotto. OTHER_ESCAPES (ansi.rb:12) toglie OSC, CSI e gli escape di due byte con finale @-Z, \, ], ^ e _. ESC ( B, ESC 7, ESC 8 ed ESC c restano nel testo. Di DCS e APC sparisce solo l'introduttore, il payload resta. tput sgr0 emette proprio \e(B\e[m. Il commento ad ansi.rb:6-7 promette che ogni altro escape viene scartato. Prova: Rieseguito $R/review-core/ansi_viewport.rb sul log reale di tput "\e[31merror\e(B\e[m done\n\e7progress 50%\e8": il Viewport mostra «error(B done» e «7progress 50%8». ansi_probe.rb: «\e7saved\e8 done», «\ecafter reset», «1$r0mvisible?», «Ga=T;AAAAimg». Ansi.strip restituisce "bold\e(B plain".
- Correzione proposta: Estendere OTHER_ESCAPES con le sequenze nF (\e[ -\/]+[0-~]), Fp e Fs (\e[0-?`-~]) e con DCS, APC, PM e SOS terminate da ST (\e[P_^X].*?\e\\). Aggiungere le spec.

### DEP-1 · medium · lib/ratacharm/controller_helpers.rb:177

**In modalità errore Charming scarta i resize: dopo la chiusura dell'ErrorScreen i pane hanno la dimensione vecchia e il click va al componente sbagliato**

- Fonte: avversaria dep (correctness). Verifica: CONFIRMED, prova rieseguita dall'orchestratore.
- Scenario: Terminale a 40 colonne con due Button affiancati. Un'azione solleva e compare l'ErrorScreen. L'utente allarga il terminale a 80 colonne e preme un tasto per chiudere l'errore. ratatui disegna la view a 80 colonne ([LEFT] in 0..39, [RIGHT] in 40..79). Charming però tiene screen 40x6, perché Runtime#process passa a process_error_event, che scarta ogni evento che non sia un tasto. ControllerHelpers registra i pane con screen_area, cioè per 40 colonne. Un click su [RIGHT] (x=60) non arriva a nessun componente. Un click su [LEFT] (x=30) preme RIGHT. Se il terminale si restringe da 80 a 40, un click su [RIGHT] preme LEFT. L'errore dura fino al resize successivo. Con il TTY di Charming la view a stringhe viene disegnata alla stessa dimensione vecchia dei pane, quindi click e disegno restano coerenti.
- Prova: Script $R/adversarial-dep/scripts/error_resize_cases.rb. Output: 'control: resize, click(60,0): last=right charming screen=80x6' / 'error, resize, key, click(60,0) on [RIGHT]: last= charming screen=40x6' / 'error, resize, key, click(30,0) on [LEFT]: last=right charming screen=40x6'. Restringimento: $R/adversarial-dep/scripts/error_resize_shrink.rb → 'error, resize 40, key, click(30,0) on [RIGHT]: ... last=left charming screen=80x6'. Stesso output con la PR #26. Cause: /Dati/Sviluppo/Vendor/charming/lib/charming/runtime.rb:91 e :128 (il resize non aggiorna @screen in modalità errore). In ratacharm, controller_helpers.rb:127 e :177 registrano i pane da screen.width/height, mentre renderer.rb:200-202 disegna su frame.area.
- Correzione proposta: Patch su Runtime nello stile di SafeRender: in modalità errore un ResizeEvent aggiorna @screen e chiama @controller.update_screen, senza dispatch. In alternativa screen_area legge Backend#size quando RatatuiRuby.terminal_active?.

### DEP-2 · medium · lib/ratacharm/components/modal.rb:91

**Modal passa a ratatui uno scroll senza limite u16: con un messaggio oltre ~65535 righe RangeError a ogni draw e l'app resta nell'ErrorScreen**

- Fonte: avversaria dep (robustness). Verifica: CONFIRMED, prova rieseguita dall'orchestratore.
- Scenario: Un Modal mostra un messaggio lungo, per esempio un log di 70000 righe. L'utente preme end, oppure scorre oltre la riga 65535. Modal#draw passa scroll: [@scroll, 0] a Paragraph, ma per ratatui lo scroll è un u16: RangeError 'fixnum too big to convert into u16'. Compare l'ErrorScreen. Ogni tasto chiude l'errore e ridisegna. Il Modal è ancora aperto con lo stesso @scroll, quindi l'errore torna subito. Il mouse in modalità errore è ignorato. L'unica uscita è q, che chiude l'app.
- Prova: Script $R/adversarial-dep/scripts/modal_u16.rb. Output con 60000 righe: 'ok'. Output con 70000 righe: 'RangeError: fixnum too big to convert into `u16`'. End to end: $R/adversarial-dep/scripts/modal_u16_e2e.rb → frame 2 (dopo end), frame 3 e frame 4 (dopo due escape) sono tutti 'ERROR SCREEN (RangeError u16)'. modal.rb:86 calcola @max_scroll = lines - body.height senza un tetto. Viewport (NAV-01) e Markdown (markdown.rb:67) passano a ratatui solo la parte visibile; Modal no. Il commento di Scrollbar (scrollbar.rb:44-45) consiglia lo stesso schema, `Paragraph.new(text: log, scroll: [bar.position, 0])`, che solleva con un log oltre 65535 righe.
- Correzione proposta: Come in Viewport: passare a ratatui solo le righe visibili del testo già a capo, con scroll 0. In alternativa limitare @max_scroll a 65_535. Correggere anche l'esempio nel commento di Scrollbar.

### DEP-3 · medium · lib/ratacharm/test_helper.rb:82

**run_app esce con ctrl+c, ma nell'ErrorScreen di Charming ctrl+c chiude solo l'errore: il test resta appeso e solleva Timeout::Error al posto dell'errore dell'app**

- Fonte: avversaria dep (test-quality). Verifica: CONFIRMED, prova rieseguita dall'orchestratore.
- Scenario: In un test l'ultimo evento iniettato fa sollevare l'app, per esempio un tasto la cui azione solleva ArgumentError. run_app accoda ctrl+c per uscire. Runtime#process però chiama process_error_event prima di unbound_interrupt?. In modalità errore ctrl+c chiude l'errore e ridisegna la route. Poi il loop aspetta eventi che non arrivano: Ratacharm::Backend non ha exhausted?. Dopo 5 s run_app solleva Timeout::Error 'execution expired', con un backtrace dentro RatatuiRuby::Event. L'ArgumentError dell'app va solo al logger, che di default è File::NULL. I frame registrati vanno persi. Questo capita a ogni test end to end che finisce sull'ErrorScreen, quindi in TDD a ogni app ancora rotta. Il difetto è diverso da T-01 (run_app che continua dopo un errore a metà).
- Prova: Script $R/adversarial-dep/scripts/run_app_error_quit.rb. Output: 'run_app raised Timeout::Error: execution expired after 5.1 s (the app's ArgumentError is not reported)'. Charming: /Dati/Sviluppo/Vendor/charming/lib/charming/runtime.rb:91-92 e :127-134. ratacharm: test_helper.rb:82 (ctrl+c in coda) e :85 (Timeout). Lo stesso schema è apparso nella simulazione di DEP-5: canvas_spec è finita in Timeout::Error invece di mostrare UnhandledComponentEvent.
- Correzione proposta: Far uscire run_app anche quando il runtime è in modalità errore. Per esempio: un prepend usato solo dai test che tratta ctrl+c come quit anche con @error, oppure un 'q' iniettato dopo ctrl+c quando l'ultimo frame è l'ErrorScreen. Poi sollevare l'errore registrato dal runtime, con l'ultimo frame, invece di Timeout::Error.

### DEP-4 · medium · lib/ratacharm/test_helper.rb:53

**press e key_event di Charming::TestHelper non producono gli eventi del Backend: con press("space") un test unitario dice il contrario dell'app**

- Fonte: avversaria dep (test-quality). Verifica: CONFIRMED, prova rieseguita dall'orchestratore.
- Scenario: Un TextInput ha il focus. Il controller ha `key "space", :toggle_done`. Nel test unitario press_sequence(controller, %w[space m i l k]) produce value "buymilk" e toggle_done eseguito una volta. Nell'app reale, e con run_app, lo spazio entra nel campo ("buy milk") e toggle_done non scatta mai. Causa: key_event("space") di Charming crea key :space con char nil, mentre il Backend manda char " ". Così printable_text_event? è falso e vince il binding. Ci sono altre differenze: "enter" e "tab" sono senza char (il Backend manda "\n" e "\t"); "ctrl+a" e "ctrl++" tengono il char (il Backend lo toglie); " " diventa key :" " invece di :space. Un test che digita del testo con press perde gli spazi e fallisce anche se l'app funziona. Un test che controlla un binding passa anche se nell'app reale il binding non scatta.
- Prova: Script $R/adversarial-dep/scripts/press_vs_backend.rb. Output: 'unit test press_sequence(space m i l k): value="buymilk" toggled=1' / 'run_app keystroke(space) + type(milk): ["buy milk", "toggled=0"]'. Stesso output con la PR #26. Tabella eseguita con bundle exec ruby -e: key_event("space") -> char=nil e Backend " " -> key=:space char=" "; key_event("enter") char=nil e Backend char="\n"; key_event("ctrl+a") char="a" e Backend char=nil; key_event(" ") -> key=:" ". Codice: /Dati/Sviluppo/Vendor/charming/lib/charming/test_helper.rb:51 (char solo per i nomi di un carattere). L'override di ratacharm in test_helper.rb:53-58 corregge solo "+" (KEY-5). README.md:425 presenta press come parte di Ratacharm::TestHelper. README.md:462 dice che il Backend copia la normalizzazione del TTY.
- Correzione proposta: In Ratacharm::TestHelper#key_event normalizzare come Backend#key_event: char da Backend::KEY_CHARS per space, enter e tab; char nil con ctrl; " " letto come :space. Aggiungere una spec che confronta key_event con Backend#read_event sugli stessi tasti iniettati.

### ENV-2 · medium · lib/ratacharm.rb:71

**Se init_terminal fallisce a metà (stdout non scrivibile), Ratacharm.run lascia la shell in raw mode, senza eco**

- Fonte: avversaria env (robustness). Verifica: CONFIRMED, prova rieseguita dall'orchestratore.
- Nota dell'orchestratore: gravità da high a medium: servono uno stdout non scrivibile all'avvio o un lettore della pipe morto durante la sospensione: caso raro per un'app TUI.
- Scenario: L'app parte con stdout non scrivibile: `exe/app | true` (pipe chiusa), stdout su /dev/full, oppure stdout chiuso (`>&-`). RatatuiRuby attiva il raw mode, poi la scrittura di EnterAlternateScreen fallisce. L'app esce con RatatuiRuby::Error::Terminal e la shell resta senza eco, senza modalità canonica e senza ISIG: bisogna digitare `reset` alla cieca. Succede lo stesso a SIGCONT (Backend#resume → enter_alt_screen, backend.rb:139) se il lettore della pipe è morto mentre l'app era sospesa. Il commento di Ratacharm.run promette «The terminal is restored even on crash». Charming nelle stesse condizioni lascia il terminale normale.
- Prova: Script: $R/adversarial-env/ptyrun.py. Comando: ptyrun.py '[{"sleep":4}]' '{"stdout":"/dev/full"}' -- bundle exec ruby examples/hello/app.rb. Output: exit 1, echo_after False, icanon_after False, isig_after False, «No space left on device (os error 28) (RatatuiRuby::Error::Terminal)» da lib/ratacharm.rb:71. Con bash -c '... | true': «Broken pipe (os error 32)» e lo stesso termios rotto. pure_charming.rb con stdout su /dev/full: echo_after True, icanon_after True. Variante resume, in tmux con `ruby examples/hello/app.rb | cat`: dopo SIGTSTP stty -F mostra `icanon echo`; uccido cat e mando SIGCONT; l'app esce con il backtrace stampato a scalini e stty mostra `-icanon -echo`. Causa: TerminalLifecycle#init_terminal mette @tui_session_active = true, e _init_terminal (src/terminal/init.rs:57-68) abilita il raw mode prima delle scritture e non lo annulla se falliscono. restore_terminal non trova un terminale da ripristinare.
- Correzione proposta: Avvolgere le due chiamate a init_terminal (ratacharm.rb:71 e backend.rb:139) in un helper. L'helper salva IO.console&.console_mode prima della chiamata. Se init_terminal solleva, rimette quel modo, azzera lo stato con RatatuiRuby.restore_terminal e rilancia l'errore.

### ENV-3 · medium · lib/ratacharm/backend.rb:119

**crossterm accende sempre ?1003h (ogni movimento del mouse): coalesce_input smette di scartare le ripetizioni e all'uscita restano report del mouse nella shell (MOUSE-2 incompleto)**

- Fonte: avversaria env (correctness). Verifica: CONFIRMED, prova rieseguita dall'orchestratore.
- Scenario: Un'app ha coalesce_input true e un'azione lenta su j. L'utente tiene premuto j mentre il puntatore si muove sulla finestra. EnableMouseCapture accende ?1003h anche con mouse_motion :drag, quindi ogni movimento genera un report. input_pending? traduce il report in nil e risponde false. Il drenaggio delle ripetizioni si ferma al primo movimento, l'azione gira una volta per ogni ripetizione e la lista continua a scorrere dopo il rilascio. Inoltre chi esce con q muovendo il mouse trova `\e[<35;x;yM` nell'input della shell. Il TTY di Charming con :drag accende solo ?1000, ?1002 e ?1006 e non manda movimenti. MOUSE-2 ha nascosto i movimenti all'app, ma il terminale continua a mandarli.
- Prova: Cartella: $R/adversarial-env. coalesce_app.rb ha coalesce_input true e j che dorme 0,15 s. Con 10 j in un'unica scrittura e nessun movimento: FINAL steps=1. Con un report `\e[<35;10;5M` dopo ogni j: FINAL steps=10. Per l'uscita, ptyrun.py '[{"sleep":4},{"send":"q","then":0},{"hover_until_off":1.5}]' fa da terminale: manda un report ogni 4 ms finché l'app non scrive ?1003l. Su examples/hello il risultato è leftover_input '\x1b[<35;21;5M' in 3 run su 3. Su pure_charming.rb: 0 report mandati, leftover vuoto. Sequenze nel log: ratacharm 1000h 1002h 1003h 1015h 1006h; Charming 1000h 1002h 1006h.
- Correzione proposta: In enable_mouse_tracking, e dopo init_terminal in resume, scrivere "\e[?1003l\e[?1002h" su stdout quando motion != :all: click e drag restano. In input_pending?, continuare a leggere con poll_event(timeout: 0.0) finché un evento non si traduce in qualcosa o arriva Event::None.

### ENV-4 · medium · lib/ratacharm/test_helper.rb:86

**run_app con ctrl+z e poi fg in un terminale vero: l'app di test passa al terminale reale e run_app solleva RatatuiRuby::Error::Terminal**

- Fonte: avversaria env (robustness). Verifica: SOLO AGENTE.
- Scenario: Lo sviluppatore lancia bundle exec rspec in un terminale. Preme ctrl+z mentre gira una spec con run_app (per esempio quelle a timer con quit: false), poi fa fg. Il Runtime di run_app riceve un Backend con suspend e resume, quindi installa i trap TSTP e CONT. suspend chiude il terminale di test. resume chiama RatatuiRuby.init_terminal e apre il terminale vero dello sviluppatore: raw mode, schermo alternato, cattura del mouse. La spec disegna l'app su quello schermo. Poi RecordingRenderer#get_buffer_content solleva, compare l'ErrorScreen di Charming e run_app fallisce con «Terminal is not initialized as TestBackend».
- Prova: Script: $R/adversarial-env/tstp_run_app.rb, con un timer da 0,2 s che esce dopo 15 tick e run_app quit: false. Lanciato con ptyrun.py ... -- bundle exec ruby -Ilib tstp_run_app.rb. Senza segnali: «RESULT frames=15» e nessuna sequenza sul terminale (modes_last {}). Con SIGTSTP a 2 s e SIGCONT 0,8 s dopo: il log del PTY inizia con ?1049h ?1000h ?1002h ?1003h ... e contiene il frame «tick 9» e il riquadro dell'ErrorScreen. Lo script stampa «RESULT raised RatatuiRuby::Error::Terminal: Terminal is not initialized as TestBackend».
- Correzione proposta: In run_app usare un backend senza suspend e resume, per esempio una sottoclasse di Backend con undef_method :suspend, :resume. Runtime installa i trap TSTP e CONT solo se il backend risponde a suspend: così ctrl+z ferma rspec normalmente e il terminale di test resta intatto.

### ENV-5 · medium · lib/ratacharm/renderer.rb:23

**Renderer#invalidate e Backend#clear non fanno nulla: dopo un resize che torna alla stessa dimensione, o un SIGCONT, lo schermo non viene ridisegnato; Charming invece lo pulisce e lo ridipinge**

- Fonte: avversaria env (correctness). Verifica: SOLO AGENTE.
- Scenario: Lo schermo si sporca mentre l'app gira: un job in background o un altro processo scrive sul tty, una libreria stampa un warning su stderr, oppure un emulatore perde celle quando la finestra si stringe. Poi la finestra torna alla dimensione di prima mentre l'app è occupata, oppure il processo riceve SIGSTOP e SIGCONT. A ogni ResizeEvent Charming chiama @renderer.invalidate e @backend.clear e ridipinge tutto. In ratacharm sono no-op (anche backend.rb:159), e size_event riporta la dimensione attuale. ratatui vede la stessa area e riscrive solo le celle cambiate, quindi la sporcizia resta finché quelle celle non cambiano. Il commento a renderer.rb:22 («Repaints are unconditional in ratatui's buffers») è sbagliato: ratatui fa il diff con il buffer precedente.
- Prova: Script: $R/adversarial-env/busy_resize.sh. Il tasto s avvia un'azione che dorme 2 s. Durante l'azione lo script scrive `STRAY-OUTPUT-WHILE-BUSY` sul tty del pane e porta la finestra a 60x20 e poi di nuovo a 80x24. Con busy_ratacharm.rb la scritta resta alla riga 10 anche dopo che l'azione e i resize sono stati elaborati («runs: 1» si aggiorna). Con busy_charming.rb, sul TTY di Charming, lo schermo è pulito. Stesso esito su examples/hello con SIGSTOP, resize avanti e indietro e SIGCONT: STRAY-OUTPUT-3 resta anche dopo un tasto.
- Correzione proposta: Far sì che Backend#clear, che Runtime#dispatch_resize chiama, forzi un ridisegno completo. RatatuiRuby non espone Terminal::clear, quindi le strade sono due: restore_terminal più init_terminal, oppure un frame sentinella che cambia ogni cella prima del frame vero. Chiedere upstream un binding per Terminal::clear e correggere il commento di renderer.rb:22.

### GEN-1 · medium · lib/ratacharm/generators/view_generator.rb:7

**generate view: un'ACTION con ../ scrive fuori dall'app, e con --force sovrascrive file altrui**

- Fonte: revisione (security). Verifica: CONFIRMED.
- Scenario: Nell'app demo, `ratacharm generate view home ../../../../escaped` crea escaped_view.rb nella cartella che contiene l'app ed esce con 0. Con `../../../../notes --force` sovrascrive un notes_view.rb già presente fuori dall'app (perdita del contenuto). Il file scritto non è nemmeno Ruby valido: `class ..::..::..::..::EscapedView`. Serve un argomento con quattro o più `..`, scritto da chi lancia il comando o da uno script che gli passa input esterno.
- Prova: cd $R/review-gen/r-trav/demo && $R/review-gen/r-bin/rc generate view home ../../../../escaped → `create app/views/home/../../../../escaped_view.rb`, exit=0. Il file compare in $R/review-gen/r-trav/escaped_view.rb. Poi `echo precious > .../r-trav/notes_view.rb` e `rc generate view home ../../../../notes --force`: il file ora inizia con `# frozen_string_literal: true / module Demo`. I path assoluti invece restano nell'app (app/views/home/tmp/abs_view.rb). Causa: ModuleNameCheck valida solo NAME. L'ACTION arriva da /Dati/Sviluppo/Vendor/charming/lib/charming/generators/view_generator.rb:13 (`args.fetch(0, "show")`) ed entra nel path alla riga 18 senza controlli.
- Verificatore: Riprodotto: un'ACTION con '../' scrive fuori dall'app, il file contiene Ruby non valido e l'exit è 0. Con --force sovrascrive un file esterno. Ho abbassato da critical: non c'è un confine di fiducia, perché chi scrive l'argomento è l'utente che lancia la CLI e ha già quei permessi. Servono almeno quattro '..' digitati apposta, più --force per sovrascrivere. La CLI di Charming fa lo stesso. Resta un difetto di validazione con effetti reali. Prova: Nella mia app $R/verify-rest/gen/a/b/demo, con review-gen/r-bin/rc: 'generate view home ../../../../escaped' stampa 'create app/views/home/../../../../escaped_view.rb', exit=0. Il file compare in verify-rest/gen/a/b/escaped_view.rb con 'class ..::..::..::..::EscapedView'. Con notes_view.rb='precious': senza --force 'File already exists ...', exit=1; con --force 'create ...', exit=0, e il file ora inizia con 'module Demo'. Parità: /Dati/Sviluppo/Vendor/charming/exe/charming generate view home ../../../../charming_escaped crea anch'esso il file fuori dall'app.
- Correzione proposta: Validare ogni ACTION con Charming::Generators::Name::VALID_NAME nei generatori ratacharm di view e controller, con un modulo condiviso come ModuleNameCheck: `args.each { |a| raise Charming::Generators::Error, "Invalid action: #{a}" unless Charming::Generators::Name::VALID_NAME.match?(a) }`. Corregge anche GEN-2.

### GEN-2 · medium · lib/ratacharm/generators/controller_generator.rb:13

**generate controller/view: ACTION non valide (edit-item, 1st, --bogus) producono Ruby con errori di sintassi, ma l'exit è 0**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: `ratacharm generate controller settings edit-item` scrive `def edit-item` e `draw Settings::Edit-itemView.new`, poi esce con 0. Un'opzione sbagliata diventa un'azione: `generate controller prefs --bogus` scrive `def --bogus`, `generate view home --bogus` crea app/views/home/--bogus_view.rb. Il SyntaxError compare solo quando una route carica il controller o la view.
- Prova: cd $R/review-gen/r-trav/demo; `.../r-bin/rc generate controller settings edit-item` → exit=0; `ruby -c app/controllers/settings_controller.rb` → `syntax errors found (SyntaxError) > 5 | def edit-item`. Stesso esito con `generate controller prefs --bogus`, `generate view prefs 1st` (app/views/prefs/1st_view.rb) e `generate view home --bogus` (app/views/home/--bogus_view.rb). action_method (controller_generator.rb:13-17) interpola l'azione così com'è.
- Verificatore: Riprodotto. Causa e correzione sono le stesse di GEN-1 (ACTION non validata), ma il guasto è diverso: codice non parsabile dentro l'app con exit 0, anche nel generatore di controller, e un'opzione sconosciuta presa come azione. Lo tengo separato perché qui non si scrive fuori dall'app. Prova: In verify-rest/gen/a/b/demo: 'generate controller settings edit-item' dà exit=0, e 'ruby -c app/controllers/settings_controller.rb' dà 'syntax errors found (SyntaxError)' alla riga 5. 'generate view home --bogus' crea app/views/home/--bogus_view.rb, exit=0. 'generate view prefs 1st' crea un file con SyntaxError. 'generate controller prefs --bogus' dà SyntaxError. Codice: controller_generator.rb:13-17 interpola l'azione così com'è.
- Correzione proposta: Usare la stessa validazione di GEN-1 per tutte le ACTION di controller e view. VALID_NAME rifiuta già `-`, le cifre iniziali e `..`.

### GEN-3 · medium · lib/ratacharm/generators/screen_generator.rb:21

**App --database: uno screen con il nome di un modello (task) dichiara `module Task` sopra la classe del modello: TypeError**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: `ratacharm new shop --database sqlite3`, poi `generate model task title:string` e `generate screen task`: tutti escono con 0. Il draw dello screen e il caricamento delle sue spec sollevano `TypeError: Task is not a module`: app/views/task/show_view.rb apre Shop::Task come modulo, ma app/models/task.rb lo definisce come classe. Le spec dell'app si fermano con 0 esempi.
- Prova: App $R/review-gen/r-db2/shop. Activerecord letto da .../review-gen/db/dbapp/.gems via GEM_PATH, helper .../review-gen/r-bin/indb. Lo script .../r-db2/shop/probe_task.rb dà `TypeError: Task is not a module` e `app/models/task.rb:4: previous definition of Task was here`. `bundle exec rspec spec/views spec/controllers` dà `Failure/Error: module Task / TypeError` e `0 examples, 0 failures, 1 error occurred outside of examples`. ModuleNameCheck (lib/ratacharm/generators.rb:26-37) controlla solo costanti di Ruby e delle gem, non le classi dell'app.
- Verificatore: Riprodotto: lo screen 'task' apre Shop::Task come modulo, ma il modello lo definisce come classe. Il draw solleva TypeError e le spec dell'app non caricano. Il template di Charming fa lo stesso (parità). ModuleNameCheck di ratacharm però è proprio il controllo pensato per questi nomi, e non guarda le classi dell'app. Prova: App del revisore review-gen/r-db2/shop, eseguita con r-bin/indb. probe_task.rb dà 'TypeError: Task is not a module' e '.../app/models/task.rb:4: previous definition of Task was here'. 'bundle exec rspec spec/views spec/controllers' dà 'An error occurred while loading ./spec/views/task/show_view_spec.rb. TypeError:' e '0 examples, 0 failures, 1 error occurred outside of examples'. Codice: lib/ratacharm/generators.rb:58-68 e templates/screen/view.rb.template ('module __RESOURCE_MODULE__').
- Correzione proposta: In ModuleNameCheck rifiutare NAME se l'app ha già una classe con quel nome: `Dir[File.join(destination, "app", "*", "#{name.snake_name}.rb")].any?` (models, state, components). Il caso inverso, modello creato dopo lo screen, si chiude con il generatore di modelli di GEN-5.

### GEN-4 · medium · lib/ratacharm/generators/app_generator.rb:45

**ratacharm new accetta nomi d'app che non si installano o non partono (monitor, time, logger, json, file, timeout, ratacharm, charming)**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: `ratacharm new monitor` esce con 0, e così logger, json o time, nomi plausibili per una TUI, ma il `bundle install` dell'app fallisce. `ratacharm new timeout` si installa, ma il lib/timeout.rb dell'app nasconde la stdlib: run_app e le spec falliscono. `new ratacharm` e `new charming` falliscono per le righe `path:` che aggiunge local_gems.
- Prova: Lo script $R/review-gen/r-bin/names.rb esegue la CLI del repo, `bundle install --local` e un avvio headless. ratacharm/charming: `You cannot specify the same gem twice coming from different sources` (gemspec dell'app più `gem "ratacharm", path:` di local_gems, app_generator.rb:45-51). file/monitor/time: `There was an error while loading \`monitor.gemspec\`: Monitor is not a module`. logger/json: `Your bundle requires gems that depend on each other, creating an infinite loop` (activesupport dipende da logger e json). timeout: `test_helper.rb:85 ... undefined method 'timeout' for module Timeout (NoMethodError)`. csv, yaml e demo partono. La CLI esce con 0 in tutti i casi.
- Verificatore: Riprodotto per monitor, ratacharm e timeout: new esce con 0, ma l'app non si installa o non parte. monitor è un nome plausibile per una TUI. I casi ratacharm e charming dipendono da local_gems, che è di ratacharm; gli altri sono ereditati da Charming. Prova: Cartella $R/verify-rest/names, con rc new NAME e inapp bundle install --local. monitor: "There was an error while loading `monitor.gemspec`: Monitor is not a module". ratacharm: 'You cannot specify the same gem twice coming from different sources'. timeout: 'Bundle complete!', poi run_app solleva "undefined method 'timeout' for module Timeout (NoMethodError)" (test_helper.rb:85). Codice: app_generator.rb:45-51.
- Correzione proposta: In AppGenerator#initialize sollevare Charming::Generators::Error per i nomi che sono già costanti top-level (`Object.const_defined?(name.class_name)`), gem caricate (`Gem.loaded_specs.key?(name.snake_name)`) o file risolvibili dal load path (`$LOAD_PATH.resolve_feature_path(name.snake_name)`).

### GEN-5 · medium · lib/ratacharm/cli.rb:15

**generate model file|version passa dalla CLI di ratacharm senza ModuleNameCheck: l'app non parte o la spec del modello non carica**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: In un'app --database, `ratacharm generate model file name:string` esce con 0, ma l'app non parte più: Shop::File nasconde ::File in application.rb. `generate model version` esce con 0, ma la spec generata del modello non carica, perché il file radice inflette `version` in `VERSION`. La stessa CLI rifiuta questi nomi per screen, view e controller (estensione di GE-02).
- Prova: App $R/review-gen/r-db3/shop e .../r-db3/shop2, helper .../r-bin/indb. L'avvio headless di shop dà `dynamic_matchers.rb:24:in 'method_missing': undefined method 'expand_path' for class Shop::File (NoMethodError) from .../r-db3/shop/lib/shop/application.rb:5`. In shop2, `bundle exec rspec spec/models` dà `An error occurred while loading ./spec/models/version_spec.rb ... RSpec.describe Shop::Version do / NameError`. CLI::GENERATORS (cli.rb:15-21) non sovrascrive model, che resta Charming::Generators::ModelGenerator. L'inflessione è in lib/ratacharm/generators/templates/app/root_file.template:12.
- Verificatore: Riprodotto: generate model file rompe l'avvio dell'app, generate model version rompe la spec generata del modello. Il generatore è di Charming (decisione 7) e il README limita il controllo dei nomi a screen, view e controller. Però la stessa CLI produce con exit 0 un'app che non parte, ed è la stessa causa di GE-02. Prova: App review-gen/r-db3/shop, con r-bin/indb: 'require "shop"; Zeitwerk::Loader.eager_load_all' dà "undefined method 'expand_path' for class Shop::File (NoMethodError)". In r-db3/shop2 'bundle exec rspec spec/models' dà 'An error occurred while loading ./spec/models/version_spec.rb. NameError:' e '0 examples, 0 failures, 1 error occurred outside of examples'. Codice: cli.rb:15-21, dove manca 'model'.
- Correzione proposta: Aggiungere a GENERATORS una sottoclasse `ModelGenerator < Charming::Generators::ModelGenerator` con `include ModuleNameCheck`: `generate model` rifiuta allora file, version, ratacharm, charming e ratatui_ruby come gli altri generatori.

### GEN-8 · medium · ratacharm.gemspec:23

**Il gemspec accetta charming fino a 0.99 (`~> 0.4`), ma ratacharm aggancia interni privati che cambiano tra le minor**

- Fonte: revisione (robustness). Verifica: PLAUSIBLE.
- Scenario: Quando esce charming 0.5, `gem install ratacharm` o `bundle update` in un'app generata la installano, perché il gemspec dell'app non fissa versioni. Se la 0.5 rinomina uno degli interni usati da ControllerHelpers e Patches (assign_response, dispatch_render_artifacts, commit_render_artifacts, layout_body, local_mouse_event), ogni app va in errore al primo draw. Il README promette "charming 0.4".
- Prova: `Gem::Requirement.new("~> 0.4")` accetta 0.5.0 e 0.9.0 e rifiuta solo 1.0.0. `git grep` sul checkout di Charming (solo lettura): assign_response, commit_render_artifacts, dispatch_render_artifacts e RenderArtifacts hanno 0 occorrenze nel tag v0.3.0 e 6, 2, 6 e 8 in v0.4.0. La minor precedente ha quindi introdotto proprio gli interni che lib/ratacharm/controller_helpers.rb chiama alle righe 23, 96-97 e 135. Non riprodotto: una charming 0.5 non esiste ancora.
- Verificatore: Il vincolo ~> 0.4 accetta charming da 0.5 a 0.99, ma ratacharm sovrascrive e chiama metodi privati di Charming che sono cambiati già tra 0.3 e 0.4. La politica di Charming garantisce semver solo dalla 1.0. Il guasto è probabile per chi prende charming da rubygems senza lockfile, ma non si può riprodurre: una 0.5 non esiste ancora. Prova: ratacharm.gemspec:23 'spec.add_dependency "charming", "~> 0.4"'; il README chiede 'charming 0.4'. Hook privati: controller_helpers.rb:23 (assign_response), :69 (layout_body), :96 (commit_render_artifacts), :135 (dispatch_render_artifacts), patches.rb:14 (local_mouse_event). 'git grep "def assign_response"' sul checkout di Charming: 0 occorrenze in v0.3.0, 1 in v0.4.0. /Dati/Sviluppo/Vendor/charming/API_POLICY.md: 'follows semantic versioning from 1.0'.
- Correzione proposta: `spec.add_dependency "charming", "~> 0.4.0"` e README "charming 0.4.x". Alzare il vincolo dopo aver fatto girare la suite sulla nuova minor.

### HOS-1 · medium · lib/ratacharm/components/canvas.rb:56

**Canvas con limiti enormi: il draw non torna mai, l'app ignora TERM e INT e il terminale resta rotto**

- Fonte: avversaria hos (robustness). Verifica: CONFIRMED, prova rieseguita dall'orchestratore.
- Nota dell'orchestratore: gravità da high a medium: servono limiti oltre ~1e306: solo con dati corrotti o anomali.
- Scenario: Un'app disegna un grafico a dispersione su Canvas e calcola x_bounds dal minimo e dal massimo dei dati, come fa Chart di default. Un campione esterno vale 5e306. Il Painter di ratatui va in overflow a Infinity e il ciclo di disegno della Line non finisce più. Il processo resta al 100% di CPU. ctrl+c non arriva perché il draw non torna. SIGTERM e SIGINT vengono ignorati. Serve SIGKILL, e il terminale resta sullo schermo alternativo con il raw mode e il mouse tracking attivi. Chart scarta i campioni con abs >= 1e300 (CD-04). Canvas passa a ratatui limiti e forme senza alcun controllo.
- Prova: Script: $R/adversarial-hos/probe_canvas_huge2.rb. Con `timeout -s KILL 8` e gli argomenti "0,5e306,0,5e306" esce con exit=137 e non stampa "drawn". Lo stesso con "-1e307,1e307,-1e307,1e307". Con "0,1e306,0,1e306" stampa "drawn in 0.0s". App reale in un PTY: .../adversarial-hos/pty/canvas_hang_app.rb lanciata con script -qfec. Dopo 28 s il processo ruby è in stato RNl al 99.8% di CPU. È ancora vivo dopo kill -TERM e dopo kill -INT, e sparisce solo con kill -KILL. Il log .../pty/canvas_hang.log contiene \e[?1049h e \e[?1000h ma non \e[?1049l né \e[?1000l (output del controllo: "enter alt=true leave alt=false mouse on=true mouse off=false"). Codice: canvas.rb:55-60 passa @x_bounds, @y_bounds e shapes così come sono. La protezione esiste solo in chart.rb:69-70.
- Correzione proposta: Usare la stessa guardia di Chart. In Canvas#draw non disegnare, o restringere i limiti, quando (right - left) o (top - bottom) moltiplicati per le celle del pane per i punti del marker non sono finiti, o quando un limite ha abs >= 1e300. Documentarlo nel commento della classe e in memory/ratatui-ruby.md accanto al blocco di Chart.

### HOS-3 · medium · lib/ratacharm/ansi.rb:43

**Ansi.utf8 non converte ISO-8859-1, Windows-1252 né Shift_JIS: Select, Sidebar, Tree e StatusBar sollevano, TextInput e TextArea perdono caratteri**

- Fonte: avversaria hos (correctness). Verifica: CONFIRMED, prova rieseguita dall'orchestratore.
- Scenario: Ansi.utf8 reinterpreta solo BINARY e US-ASCII e transcodifica solo le codifiche non ASCII-compatibili. Il testo marcato come ISO-8859-1, Windows-1252 o Shift_JIS esce invariato. È il caso di File.read(path, encoding: "ISO-8859-1"), di un CSV con encoding: e di un locale Latin-1. Conseguenze: (1) Select interpola "#{label} ▾" e solleva Encoding::CompatibilityError a ogni draw, quindi l'app resta sull'ErrorScreen. Lo stesso succede con Sidebar ("● "), Tree ("▸ ") e StatusBar (regexp UTF-8). (2) TextInput e TextArea che contengono quel valore sollevano quando l'utente digita o incolla "è", e il paste si perde. (3) In Windows-1252, value= cancella “ ” – senza avvisi, perché [[:cntrl:]] e [:print:] leggono i byte 0x93, 0x94 e 0x96 come C1: si perdono dati. Il README (righe 149-158) dice che questi componenti disegnano testo non UTF-8.
- Prova: .../adversarial-hos/probe_latin1_all.rb: "Select RAISED Encoding::CompatibilityError", "Sidebar RAISED", "Tree RAISED", "StatusBar RAISED ... (UTF-8 regexp with ISO-8859-1 string)"; gli altri 19 componenti vanno bene. .../probe_latin1.rb: Select solleva con ISO-8859-1, Windows-1252 e Shift_JIS. Digitare è: "TextInput typing è RAISED Encoding::CompatibilityError", e lo stesso per TextArea. End-to-end: .../latin1_e2e.rb con .../latin1_menu.txt in run_app. Con WHICH=select si ha "run_app: Timeout::Error" e il log "Encoding::CompatibilityError: incompatible character encodings: ISO-8859-1 and UTF-8". Con WHICH=input il frame 2 è l'ErrorScreen dopo paste("è"). Perdita di dati: .../w1252_dataloss.rb, dove "“Caffè” – menù € 5" diventa "Caffè  menù € 5" sia in TextInput sia in TextArea.
- Correzione proposta: Dopo la riga 42, transcodificare ogni String che non è UTF-8: string = string.encode(Encoding::UTF_8, invalid: :replace, undef: :replace) unless string.encoding == Encoding::UTF_8. Le spec per Select, Tree, Sidebar, StatusBar e TextInput vanno ripetute anche con ISO-8859-1 e Windows-1252.

### HOS-4 · medium · lib/ratacharm/controller_helpers.rb:128

**Tendina aperta sopra un altro pane: il click su un'opzione visibile va al componente nascosto sotto**

- Fonte: avversaria hos (correctness). Verifica: CONFIRMED, prova rieseguita dall'orchestratore.
- Scenario: La view elenca i pane dall'alto in basso, che è anche l'ordine di Tab: un Select dimensionato con select.height, come chiede il README, e sotto una List. Disegna il Select per ultimo, così la tendina aperta copre la List. I bersagli del mouse vengono registrati nell'ordine dei pane, e Charming sceglie l'ultimo che contiene il punto (rfind). L'utente clicca "blue" nella tendina e il click arriva alla List: viene selezionato notes.txt e il focus passa alla List. Il colore resta red e la tendina resta aperta. L'invio successivo lancia on_select della List su un elemento che l'utente non vedeva. Succede lo stesso con un Form che ha un Select aperto sopra una Table.
- Prova: .../adversarial-hos/select_over_list.rb (run_app 60x10): dopo click(2,1) la tendina si vede sopra la List, con "blue" alla riga y=4. Dopo click(2,4) e invio l'ultimo frame mostra "log: opened notes.txt" e il campo è ancora "red ▴". .../form_zorder.rb (Form con Select sopra una Table): dopo il click sull'opzione visibile "docs" e invio compare "log: opened=row 1". Il README e select.rb:21 dicono solo "Size the pane with `height`". L'unico accenno al vincolo è un commento in examples/gallery/app.rb:121 ("the dropdown opens into free rows"). Il punto della scelta: /Dati/Sviluppo/Vendor/charming/lib/charming/controller/component_dispatch.rb:132 (rfind).
- Correzione proposta: In register_view_artifacts mettere in fondo ai targets i pane dei componenti con una tendina aperta (respond_to?(:open?) && open?, Form compreso), senza cambiare l'ordine dei focus_slots. In alternativa documentare nel README che il pane di una tendina deve venire per ultimo, e spiegare cosa costa all'ordine di Tab.

### HOS-5 · medium · /Dati/Sviluppo/Vendor/charming/lib/charming/presentation/ui/width.rb:33

**Un errore con un messaggio non UTF-8 fa uscire l'app: l'ErrorScreen di Charming solleva e nessuna patch lo copre**

- Fonte: avversaria hos (robustness). Verifica: CONFIRMED, prova rieseguita dall'orchestratore.
- Scenario: Un'azione rifiuta un file e cita i suoi primi byte, presi con File.binread (BINARY). Oppure, in locale C, la Filepicker del README apre un file non leggibile con un nome non ASCII: il messaggio Errno arriva in US-ASCII con byte alti. Runtime#process chiama error_response, e ErrorScreen#render solleva Encoding::CompatibilityError (width.rb:33) o ArgumentError (width.rb:45) dentro il rescue. L'app termina invece di mostrare l'errore. Charming si comporta allo stesso modo, quindi la parità c'è. Ma ratacharm dichiara di supportare la locale C e il testo BINARY, e la decisione 3 prevede di correggere in ratacharm i bug di Charming. SafeRender non copre questo percorso.
- Prova: .../adversarial-hos/binary_message_crash.rb (locale UTF-8) con .../bad_header.bin stampa "APP CRASHED Encoding::CompatibilityError: incompatible encoding regexp match (UTF-8 regexp with BINARY (ASCII-8BIT) string)" in charming/presentation/ui/width.rb:33. .../c_locale_crash.rb su .../files2 (café.txt con permessi 000) con LANG=C LC_ALL=C stampa "US-ASCII: APP CRASHED ArgumentError: invalid byte sequence in US-ASCII" in width.rb:45. Senza LANG=C stampa "UTF-8: survived, error screen shown=true". .../charming_parity_binary.rb: anche il runtime di Charming va in crash con lo stesso errore.
- Correzione proposta: Aggiungere una patch in Ratacharm::Patches (prepend su Charming::Runtime#error_response): passare all'ErrorScreen un errore con il messaggio convertito da Ansi.utf8, per esempio e.exception(Ansi.utf8(e.message)) quando il messaggio non è UTF-8 valido. Il log va lasciato com'è. Aggiungere una spec con un messaggio BINARY e una in locale C.

### INP-2 · medium · lib/ratacharm/components/autocomplete.rb:111

**Autocomplete e Select sull'ultima riga: la lista non si vede, e invio sceglie un suggerimento mai mostrato**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: Un prompt Autocomplete in fondo allo schermo, con il pane alto lang.height come chiede il commento. L'utente digita «ru» e lo schermo mostra solo «ru». Invio restituisce submitted("ruby"), un valore che l'utente non ha mai visto. Un Select sull'ultima riga si apre (▴) senza nessuna opzione visibile, e giù più invio sceglie «green» alla cieca. Il commento di Select promette invece che la lista «scrolls to keep the highlight visible».
- Prova: Script $R/review-input/ac_bottom.rb (terminale 30x4, pane a y = area.height - 1). Prima di invio l'ultima riga è `ru`, dopo invio il log è `log: "ruby"`. Script .../select_bottom.rb (30x6): da aperto l'ultima riga è `red ▴` e nessuna opzione è visibile; dopo down+enter `picked: green`. autocomplete.rb:111 e select.rb:97 mettono la lista solo sotto il campo, e ClippedFrame la riduce a zero righe.
- Verificatore: Riprodotto. La lista si apre solo sotto il campo (select.rb:96-98, autocomplete.rb:111). Sull'ultima riga ClippedFrame le lascia 0 righe. Il commento di Select (select.rb:21-24) promette che una lista più alta dello schermo scorre per tenere visibile l'evidenziazione, e qui non succede. È lo scenario di INP-01 (tendina fuori dal buffer): la correzione ha tolto il panic ma non ha reso visibile la lista. Anche in Charming l'Autocomplete mette la lista sotto il campo, quindi la parità non è rotta. Resta un caso limite in cui l'utente sceglie alla cieca. Prova: Rieseguito $R/review-input/ac_bottom.rb (30x4): prima di invio l'ultima riga è `ru`, dopo invio `log: "ruby"`. Rieseguito $R/review-input/select_bottom.rb (30x6): a tendina aperta l'ultima riga è `red ▴` e nessuna opzione è visibile; dopo down+enter `picked: green`. Charming: /Dati/Sviluppo/Vendor/charming/lib/charming/presentation/components/autocomplete.rb, render = input_line più suggestion_lines sotto.
- Correzione proposta: In draw, quando sotto il campo non restano righe visibili (frame.area.bottom), aprire la lista sopra il campo. Salvare la posizione scelta, così handle_mouse fa lo stesso calcolo. In alternativa, documentare che la view deve lasciare libere le righe sotto il campo.

### INP-3 · medium · lib/ratacharm/components/select.rb:100

**Select e Form::Multiselect tengono un offset di scroll vecchio: le opzioni restano nascoste sopra righe vuote**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: Un Select con 20 opzioni in un pane basso: l'utente sceglie l'ultima, e l'offset va a 15. L'app aggiorna i dati con options= e restano 10 opzioni. Alla riapertura la tendina mostra solo «new10» e 4 righe vuote; new1..new9 restano nascoste sopra. Succede lo stesso quando un resize allarga il pane, e in Form::Multiselect quando il Form, prima tagliato, torna alto. List e Autocomplete hanno già questa correzione (NAV-07: rewind e select(nil)).
- Prova: Script $R/review-input/select_offset_c.rb: output `new10 ▴` / `> new10` più 4 righe vuote. Script .../select_offset.rb: un pane di 21 righe, dopo uno di 6, mostra solo opt16..opt20 (`[:visible_option_rows, 5]`); options= con 8 voci a tendina aperta mostra solo `> new8`. Script .../multiselect_offset.rb: a 6 righe si vedono solo `[ ] e` e `> [ ] f`. select.rb:100 e form.rb:369 disegnano con lo stato senza il rewind di list.rb:145 né il select(nil) di autocomplete.rb:115.
- Verificatore: Riprodotto in tutti e tre i casi: options= più corto, pane che cresce, Form::Multiselect che torna alto. Select#draw (select.rb:96-106) e Form::Multiselect#draw (form.rb:365-373) passano a ratatui il ListState con l'offset vecchio. List (list.rb:142-149), Autocomplete (autocomplete.rb:115), Table e Tree invece lo azzerano. Non è un limite accettato. NAV-07 copriva solo List e Sidebar. Prova: Rieseguiti tre script in $R/review-input/. select_offset_c.rb: `new10 ▴` e `> new10`, poi 4 righe vuote. select_offset.rb: un pane di 21 righe mostra solo opt16..opt20 (`[:visible_option_rows, 5]`); options= con 8 voci a tendina aperta mostra solo `> new8` (`[:highlight, 7, :offset, 7]`). multiselect_offset.rb: a 6 righe si vedono solo `[ ] e` e `> [ ] f`.
- Correzione proposta: Prima di render_stateful_widget fare come List#rewind: se state.offset > [opzioni - righe visibili, 0].max, chiamare select(nil) e poi di nuovo select(indice). Aggiungere spec per options= più corto e per un pane che cresce, come quelle di MultiSelectList e Autocomplete.

### INP-4 · medium · lib/ratacharm/components/autocomplete.rb:38

**Autocomplete invia una copia convertita del suggerimento: i byte non UTF-8 diventano U+FFFD**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: I suggerimenti vengono da Dir.children e uno è un nome Latin-1, «caf\xE9.txt». L'utente lo sceglie e on_submit riceve «caf�.txt»: aprirlo dà Errno::ENOENT. Dentro un Form il campo prende lo stesso valore cambiato. Charming restituisce l'originale. In ratacharm, Select e MultiSelectList convertono solo il testo che mostrano.
- Prova: Script $R/review-input/ac_bytes.rb. Output: `suggestion "caf\xE9.txt" (ASCII-8BIT) -> submitted "caf�.txt" (UTF-8); same bytes? false`, e lo stesso con il tag UTF-8. Poi `Select keeps the option: true` e `charming submitted: "caf\xE9.txt"`. autocomplete.rb:38 e :47 convertono i suggerimenti quando li ricevono; :82 e :103 inviano la copia convertita.
- Verificatore: Riprodotto. autocomplete.rb:38 e :47 tengono solo la copia passata da Ansi.utf8, dove i byte non validi diventano U+FFFD. :82 e :103 inviano quella copia, e il Form la salva come valore (Form#take). Il README (righe 150-158) promette solo che il testo si disegna. Select e MultiSelectList invece restituiscono l'originale. Una precisazione sul confronto con Charming: restituisce l'originale solo con query vuota. Con una query il suo filtro solleva ArgumentError. La conversione serve quindi al filtro e al disegno, non al valore inviato. Prova: Rieseguito $R/review-input/ac_bytes.rb. Output: `suggestion "caf\xE9.txt" (ASCII-8BIT) -> submitted "caf�.txt" (UTF-8); same bytes? false` e `Select keeps the option: true`. Mio script $R/verify-components/inp4_ac_bytes.rb. Output: `alone: "caf�.txt" same bytes? false`, `form values: {file: "caf�.txt"}`, `charming query c: ArgumentError: input string invalid`.
- Correzione proposta: Tenere i suggerimenti originali (to_s). Usare Ansi.utf8 solo per il confronto del filtro e per il disegno, come fa Select#option_text. filtered_suggestions restituisce gli originali.

### INP-5 · medium · lib/ratacharm/components/text_input.rb:124

**TextInput con masked: un click porta il cursore dentro un grafema e la password cambia senza che si veda**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: La password è «née» con l'accento combinante (NFD, tipico di macOS o di un incolla), oppure contiene un'emoji di più code point. Il campo mostra un * per code point: 4 asterischi per 3 grafemi. Un click sul terzo * mette il cursore a 2, tra «e» e l'accento. Digitando «x» si ottiene «nex́e»; con backspace si ottiene «ńe». Le frecce invece saltano grafemi interi, quindi click e tasti non vanno d'accordo.
- Prova: Script $R/review-input/masked_click.rb. Output: `[:shown_cells, "****", :graphemes, ["n", "é", "e"]]`, `[:cursor_after_click, 2, :inside_grapheme, true]`, `[:after_typing_x, "nex́e", ...]`, `[:after_backspace, "ńe", ...]`. Senza masked lo stesso click dà cursore 3. text_input.rb:124 mappa il click su `shown`, che a text_input.rb:155 ha un * per code point.
- Verificatore: Riprodotto. In modalità masked shown ha un * per code point (text_input.rb:155), e il click converte la colonna in offset su shown (text_input.rb:124). L'offset può quindi cadere dentro un grafema di @value. Frecce e cancellazioni invece saltano grafemi interi, come promette il commento (righe 15-17). È una correzione incompleta di INP-07/08 (click misurato in larghezza) per il caso masked. La password cambia senza che l'utente lo veda. Caso limite. Prova: Rieseguito $R/review-input/masked_click.rb. Output: `[:shown_cells, "****", :graphemes, ["n", "é", "e"]]`, `[:cursor_after_click, 2, :inside_grapheme, true]`, `[:after_typing_x, "nex́e", ...]`, `[:after_backspace, "ńe", ...]`. Senza masked lo stesso click dà `[:unmasked_click_cursor, 3]`.
- Correzione proposta: Mostrare un * per grafema ("*" * @value.grapheme_clusters.length) e convertire colonna → offset sui grafemi di @value. In alternativa, in modalità masked portare l'offset di boundary_at al confine di grafema di @value.

### MVC-3 · medium · lib/ratacharm/controller_helpers.rb:32

**Uno slot chiamato compose rompe ogni draw**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: Un client mail o chat dichiara `slot(:compose) { TextArea.new }`. Lo `slot` di Charming definisce nella classe del controller un reader privato `compose` senza argomenti, che ha la precedenza su ControllerHelpers#compose incluso. draw chiama compose(view), quindi ogni draw solleva ArgumentError e la schermata mostra solo l'ErrorScreen. Con Shell, DrawsPalette#compose chiama super sullo stesso reader. Corrono lo stesso rischio gli altri helper privati con nomi generici (sync_view, screen_area, mouse_target, overlay_slot).
- Prova: $R/review-mvc/probe_slot_compose.rb → "ArgumentError: wrong number of arguments (given 1, expected 0) / charming/controller/class_methods.rb:101:in 'block in slot' / lib/ratacharm/controller_helpers.rb:20:in 'Ratacharm::ControllerHelpers#draw'". run_app mostra l'ErrorScreen, il ctrl+c finale lo chiude soltanto e dopo 5 s arriva Timeout::Error.
- Verificatore: Riprodotto. slot di Charming (controller/class_methods.rb:98-102) definisce nella classe un reader privato senza argomenti. Il reader ha la precedenza su ControllerHelpers#compose, e ogni draw solleva ArgumentError. Charming non definisce compose sui controller, quindi lo stesso slot funziona in Charming. Nessun documento vieta il nome. Prova: Rieseguito $R/review-mvc/probe_slot_compose.rb: «ArgumentError: wrong number of arguments (given 1, expected 0)» da «charming/controller/class_methods.rb:101:in 'block in slot'» via «lib/ratacharm/controller_helpers.rb:20:in 'Ratacharm::ControllerHelpers#draw'». run_app finisce con Timeout::Error, perché ctrl+c chiude soltanto l'ErrorScreen.
- Correzione proposta: Dare un prefisso ai metodi privati del mixin (ratacharm_compose, ratacharm_sync_view, ...), come già ratacharm_layout e ratacharm_theme.

### MVC-4 · medium · lib/ratacharm/shell.rb:42

**La palette di Shell non si vede sulle schermate che usano render, ma cattura i tasti**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: Un ApplicationController con Shell (come quello generato) ha una schermata che risponde con render("..."), render_view o un template Charming: sono body String, che il Renderer supporta. ctrl+p apre lo scope :palette, ma solo draw passa da DrawsPalette#compose, quindi il frame resta quello della schermata, senza palette. I tasti stampabili vanno alla palette invisibile: q (il quit globale dell'app generata) non esce e il testo digitato filtra una lista che non si vede. In Charming il layout disegna la palette anche sopra i body di render.
- Prova: $R/review-mvc/probe_shell_render.rb → 3 frame, tutti "plain string screen", dopo ctrl+p e q; l'app esce solo con ctrl+c. README.md:299 lega la palette a draw. Charming: /Dati/Sviluppo/Vendor/charming/lib/charming/generators/templates/layout/sidebar/application_layout.rb.template disegna `overlay command_palette_modal` attorno a render.
- Verificatore: Riprodotto. DrawsPalette avvolge solo compose, cioè draw. Una schermata con render apre lo scope :palette senza disegnarlo, e la palette invisibile cattura i tasti stampabili prima dei binding :global. La correzione CORE-02 della review finale in memory/bug.md copre solo String e oggetti passati a draw: è incompleta. L'ApplicationController generato include Shell con q e ctrl+p globali. Prova: Rieseguito $R/review-mvc/probe_shell_render.rb: dopo ctrl+p e q i tre frame mostrano tutti «plain string screen». q non esce, l'app si chiude solo con il ctrl+c finale. shell.rb:42-49. spec/shell_spec.rb:132-145 prova solo draw(String) e draw(oggetto). lib/ratacharm/generators/templates/app/application_controller.template:6-9.
- Correzione proposta: Disegnare la palette anche sopra i body String quando palette_open? (per esempio in layout_body o con un wrapper di render). In alternativa, non spingere lo scope se la schermata non risponde con draw.

### MVC-5 · medium · lib/ratacharm/view.rb:71

**Un def al top level nasconde l'assign omonimo della View (GEN-10 e VIEW-1 incompleti)**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: Ruby rende ogni def al top level un metodo privato di Object. read_over_object definisce il lettore solo per i privati di Kernel e per i pubblici di Object. Con un `def title` al top level (un'app in un solo file, o un helper al top level in un file di spec), l'assign `title:` legge il metodo e non il valore passato. In una suite basta un file di spec con quell'helper per rompere le spec di View in tutti gli altri file.
- Prova: $R/review-mvc/probe_toplevel.rb → assign "Inbox", respond_to? true, drawn "title=top-level helper", Object.private_method_defined?(:title) = true. Cartella toplevel_specs/ (stessa base): b_view_spec.rb da solo passa; insieme ad a_helpers_spec.rb (def title al top level) → "expected \"fixture title       \\n\" to start with \"Inbox\"", 2 examples, 1 failure.
- Verificatore: Riprodotto. Un def al top level diventa un metodo privato di Object. read_over_object (view.rb:71-72) considera solo i privati di Kernel e i pubblici di Object, quindi l'assign omonimo legge il metodo. Correzione incompleta di VIEW-1 e GEN-10. Charming fa lo stesso, ma README:127 promette che gli assign diventano reader. Caso limite. Prova: Rieseguito $R/review-mvc/probe_toplevel.rb: «assign: "Inbox"», «respond_to?(:title): true», «drawn: "title=top-level helper        \n"», «Object.private_method_defined?(:title) = true». Cartella toplevel_specs: b_view_spec.rb da solo dà «1 example, 0 failures»; insieme ad a_helpers_spec.rb dà «expected "fixture title       \n" to start with "Inbox"» e «2 examples, 1 failure».
- Correzione proposta: Controllare Object.private_method_defined?(name), che copre sia Kernel sia i def al top level. L'esclusione di initialize* va tenuta, e la stessa regola va applicata in layout_slots.

### MVC-6 · medium · README.md:247

**Gli slot che il layout legge con controller.component_for, come consiglia il README, restano senza tema né focus**

- Fonte: revisione (docs). Verifica: CONFIRMED.
- Scenario: In un'app con un tema registrato, il layout disegna una barra di stato presa da uno slot senza pane con `controller.component_for(:status).draw(...)`, come indica il README. sync_view dà app_theme e focused solo ai Component presenti tra gli assign, quindi questo componente non ha tema e disegna con i colori di fallback. README.md:313 promette invece che viste e componenti usano i token del tema attivo. Lo stesso vale per gli slot con un pane dal nome riservato (display, hash), che layout_slots esclude dagli assign.
- Prova: $R/review-mvc/probe_layout_nonpane_theme.rb → "content 'body' fg: #616e88 (theme :muted fg #616e88) / status '3 jobs' fg: :dark_gray / status component theme: nil".
- Verificatore: Riprodotto. sync_view (controller_helpers.rb:79-92) dà tema e focus solo ai Component che stanno tra gli assign. Uno slot letto con controller.component_for, come indica README:247-248, resta senza tema. README:198-200 lega il tema agli assign senza avvertire, e README:313 promette i token del tema ai componenti. L'effetto è solo visivo, ma è il documento a portare all'errore. Prova: Rieseguito $R/review-mvc/probe_layout_nonpane_theme.rb (tema nord): «content 'body' fg: "#616e88" (theme :muted fg "#616e88")», «status '3 jobs' fg: :dark_gray», «status component theme: nil».
- Correzione proposta: Dare il tema dell'app (e il flag di focus) a tutti i componenti degli slot già costruiti, non solo agli assign. In alternativa, documentare nel README che va impostato `component.app_theme = theme`.

### MVC-7 · medium · lib/ratacharm/layout.rb:30

**Un content_area negativo arriva alla view del contenuto e Layout.split solleva RangeError**

- Fonte: revisione (robustness). Verifica: CONFIRMED.
- Scenario: Il layout dimensiona content_area da uno slot, con lo schema PickerLayout di layout_spec (CORE-04), e lo slot è un Select con 6 opzioni. La view del contenuto calcola le aree con Layout.split, come consiglia README.md:163. Su un terminale alto 6 righe, aprire la tendina porta select.height a 7 e l'altezza di content_area a -1. Layout#panes e Layout#draw passano il rettangolo così com'è, Layout.split solleva RangeError e compare l'ErrorScreen. Componenti e ClippedFrame tagliano le aree negative (DRAW-6, DRAW-7), le view no.
- Prova: $R/review-mvc/probe_content_area_negative.rb → "30x24: 3 frames; error screen: none / 30x6: 3 frames; error screen: RangeError". Layout.split su Rect(height: -3) → "RangeError: can't convert negative integer to unsigned".
- Verificatore: Riprodotto. Layout#draw e Layout#panes (layout.rb:30 e :37) passano content_area(area) alla view così com'è, anche negativo, e Layout.split solleva RangeError. Lo schema è il PickerLayout di layout_spec (CORE-04). DRAW-6 e DRAW-7 tollerano questi calcoli solo per componenti e ClippedFrame. Caso limite (6 righe), con ErrorScreen e senza crash: medium. Prova: Rieseguito $R/review-mvc/probe_content_area_negative.rb: «30x24: 3 frames; error screen: none» e «30x6: 3 frames; error screen: RangeError».
- Correzione proposta: In Layout#draw e Layout#panes passare alla view solo la parte non negativa di content_area(area), con la stessa regola di Component::NonNegativeArea.

### NAV-1 · medium · lib/ratacharm/components/viewport.rb:224

**Viewport: con content Array le stringhe ANSI mostrano i codici di escape come testo**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: Un log colorato tenuto come Array di righe, cioè la forma che FR-05 ottimizza per i log che crescono: Viewport.new(content: ["\e[31mred\e[0m line", "plain"]). Sullo schermo compare "[31mred[0m line", perché ratatui scarta solo il carattere ESC. La stessa riga in un content String esce colorata. Il README promette "ANSI colors" per il Viewport e il commento della classe dice "ANSI colors in a String show as colors".
- Prova: $R/review-nav/vp_probe1.rb. Output: con un Array ["[31mred[0m line", "plain"]; con una String ["red line", "plain"]; con un Array il cui elemento contiene \n: ["[32mok[0m", "[33mwarn[0m"]. Nel ramo Array di lines (viewport.rb:222-231) gli elementi si dividono solo a "\n", senza passare da ansi().
- Verificatore: Riprodotto. Il ramo Array di Viewport#lines (viewport.rb:222-231) non passa da ansi(). ratatui scarta solo il carattere ESC e mostra «[31m». Il README (riga 357) promette «ANSI colors» per il Viewport senza restrizioni, e FR-05 ottimizza proprio i log tenuti come Array. Una precisazione: non è un problema di parità. Il Viewport di Charming legge il contenuto con to_s, quindi un Array mostra il suo inspect. Il contenuto Array è un'estensione di ratacharm. Il documento porta a un errore, quindi medium. Prova: Rieseguito $R/review-nav/vp_probe1.rb. Output: Array `["[31mred[0m line", "plain"]`, String `["red line", "plain"]`, elemento con \n `["[32mok[0m", "[33mwarn[0m"]`. Mio script $R/verify-components/nav1_charming_array.rb: il render di Charming è `"[\"\\e[31mred..."`, cioè content.to_s (/Dati/Sviluppo/Vendor/charming/lib/charming/presentation/components/viewport/content_lines.rb:46).
- Correzione proposta: Nel ramo Array, convertire con Ansi.line gli elementi String che contengono "\e", portando lo stato SGR da una riga all'altra come fa ansi(). In alternativa, scrivere nel commento e nel README che i colori valgono solo per un content String.

### NAV-2 · medium · lib/ratacharm/components/viewport.rb:90

**Pane che esce dallo schermo: Viewport, List, Table e Tree misurano l'area intera, non quella disegnata**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: Pane di 10 righe su un terminale di 6, per esempio un pane ad altezza fissa dopo un resize. ClippedFrame disegna solo le 6 righe visibili, ma i componenti ricordano 10 righe (Viewport @height, List e Tree @height, Table @area). Viewport con 20 righe: End si ferma a "line 16" e at_bottom? è true, ma le righe 17-20 non si vedono mai. Con follow: true le righe più nuove restano sotto lo schermo e il thumb sembra già in fondo. In List e Table, page_down da item 1 salta a item 10: le righe 7-9 non sono mai comparse sullo schermo.
- Prova: $R/review-nav/offscreen_probe.rb. Output: Viewport dopo End ["line 11 ▲" … "line 16 ▼"], offset 10, at_bottom? true; con follow: true "log 11"…"log 16"; List dopo page_down [9, … "> item 10"]; Table dopo page_down [9, … "> row 10"]. La Scrollbar evita il problema con @area = area.intersection(frame.area) (scrollbar.rb:103).
- Verificatore: Riprodotto per Viewport, List e Table, e anche per Tree. I componenti misurano l'area che ricevono (viewport.rb:90, list.rb:97, tree.rb:119, table.rb:98), mentre ClippedFrame ne disegna solo la parte visibile. Nel Viewport End e follow non mostrano mai le ultime righe, che restano irraggiungibili. In List, Table e Tree page_down salta righe mai comparse sullo schermo. La Scrollbar evita già il problema (scrollbar.rb:103). È un caso limite (pane più alto dello schermo), quindi medium. Prova: Rieseguito $R/review-nav/offscreen_probe.rb (pane di 10 righe su uno schermo di 6). Viewport dopo End: `["line 11 ▲" … "line 16 ▼"]`, offset 10, at_bottom? true. Con follow: true si vedono `log 11`…`log 16`. List dopo page_down: `[9, … "> item 10"]`. Table: `[9, … "> row 10"]`. Mio script $R/verify-components/nav2_tree_offscreen.rb: Tree dopo page_down `[9, [... ">   n10    ▼"]]`.
- Correzione proposta: All'inizio del draw di Viewport, List, Table e Tree usare area = area.intersection(frame.area), come fa già la Scrollbar. In alternativa, farlo una volta sola in Component::NonNegativeArea.

### OVL-1 · medium · lib/ratacharm/components/palette.rb:148

**Palette: con una label letta in locale C o come byte il draw e il filtro sollevano; con Shell l'app resta bloccata nella schermata d'errore**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: Un'app con Ratacharm::Shell registra un comando la cui label viene da File.read o Dir.children in locale C (US-ASCII con byte UTF-8) o da File.binread (BINARY), per esempio un elenco di file recenti con nomi non ASCII. Alla pressione di ctrl+p il draw della Palette solleva TypeError e SafeRender mostra l'ErrorScreen. Lo scope della palette resta aperto. Escape, o qualsiasi altro tasto, chiude l'errore, il ridisegno solleva di nuovo e l'errore torna. Si esce solo con q, che chiude l'app. Con una query non ASCII incollata (é) anche il filtro solleva Encoding::CompatibilityError.
- Prova: $R/review-overlay/p01_palette_locale.rb: 'us_ascii draw: TypeError: expected String, Text::Span, Text::Line, or ListItem, got "caf\xC3\xA9"', stesso errore per BINARY; la List di ratacharm con le stesse label disegna 'café' e 'été'. $R/review-overlay/p02_palette_filter.rb: 'us_ascii: Encoding::CompatibilityError: incompatible character encodings: US-ASCII and UTF-8' (stesso errore con BINARY). $R/review-overlay/p17b_palette_e2e_loop.rb (ctrl+p, escape, escape, q): i frame 1, 2 e 3 sono tutti l'ErrorScreen con lo stesso TypeError. Con il ctrl+c finale di run_app ($R/review-overlay/p17_palette_e2e.rb) il runtime non esce più e scatta Timeout::Error dopo 5 s. palette.rb:56 e palette.rb:148 usano command[:label].to_s senza Ansi.utf8. Correzione incompleta di ICH-199 e ICH-212: hanno sistemato tutti gli altri componenti ma non la Palette.
- Verificatore: Riprodotto. Il draw della Palette solleva con label US-ASCII o BINARY. Il filtro solleva con una query non ASCII. Con Shell l'ErrorScreen si ripresenta a ogni tasto, finché q non chiude l'app. È una correzione incompleta: il commit 3dca888 dice «remaining components» ma salta la Palette, e il README (righe 151-158) non la elenca. Ho abbassato la severità a medium: serve una label letta come byte, che è un caso limite. I comandi di Shell sono quasi sempre letterali nel sorgente. Non c'è crash né terminale rotto. Prova: Rieseguito $R/review-overlay/p01_palette_locale.rb: 'us_ascii draw: TypeError: expected String, Text::Span, Text::Line, or ListItem, got "caf\xC3\xA9"' (lo stesso per binary); la List con le stesse label mostra '> café' e '  été'. p02_palette_filter.rb: 'us_ascii: Encoding::CompatibilityError: incompatible character encodings: US-ASCII and UTF-8' (lo stesso per BINARY). p17b_palette_e2e_loop.rb: i frame 1, 2 e 3 (ctrl+p, escape, escape) sono tutti l'ErrorScreen 'TypeError ... got "Open caf\xC3\xA9.txt"'. Codice: palette.rb:56 e palette.rb:148 usano command[:label].to_s senza Ansi.utf8.
- Correzione proposta: Leggere la label con Ansi.utf8(command[:label].to_s) sia nel blocco di FuzzyMatcher.filter (riga 56) sia negli items del draw (riga 148), come fa List#refresh, e passare anche la query per Ansi.utf8. Aggiungere una spec per label lette in locale C o come byte, come per gli altri componenti, e la Palette all'elenco del README.

### OVL-2 · medium · lib/ratacharm/components/toast.rb:18

**Toast chiuso con un click: il focus salta al primo pane e i tasti successivi agiscono sul componente sbagliato**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: La vista ha una List e un TextInput, e il Toast è registrato come ultimo pane, come dice la sua doc. L'utente scrive 'ab' nel TextInput, ctrl+s mostra il Toast e un click lo chiude. Il click sposta il focus sul pane :toast, perché Charming mette il focus sul pane cliccato. Il pane poi sparisce e define_layout ripiega sul primo pane (:list), non sul TextInput. Così 'j' muove la lista invece di scrivere, e invio emette on_select sulla lista. Succede lo stesso con escape sul Toast a fuoco e quando un timer lo fa scadere mentre ha il focus.
- Prova: $R/review-overlay/p12_toast_focus.rb, frame osservati: 3 'ab' nel TextInput con focus=name; 5 dopo il click 'focus=toast'; 6 '> beta' (la j è andata alla List); 7 'log: picked beta' dopo invio. Il TextInput resta 'ab'. Toast eredita focusable? true dalla base, e toast.rb:18-20 chiede di registrare rect(area) come pane che 'joins the focus ring'.
- Verificatore: Riprodotto. Il click sul Toast gli dà il focus, come per ogni pane. Quando il pane sparisce, Charming fa ripiegare il focus sul primo pane (Focus#current_layout_slot), non sullo slot che lo aveva prima del click. I tasti successivi vanno alla List e invio lancia on_select. Il Toast cliccabile e a fuoco è un disegno di ratacharm: il Toast di Charming non ha né pane né mouse. Nessun documento dice che il focus torni allo slot di prima, ma l'effetto collaterale (on_select non voluto) è reale. Prova: Rieseguito $R/review-overlay/p12_toast_focus.rb. Frame osservati: '3: focus=name ... ab'; '5: log:  focus=toast'; '6: log:  focus=list', '> beta' (la j è andata alla List); '7: log: picked beta'. Il TextInput resta 'ab'. Fallback in /Dati/Sviluppo/Vendor/charming/lib/charming/controller/focus.rb:116-118 (slots.include?(current_slot) ? current_slot : slots.first).
- Correzione proposta: Quando sparisce il pane a fuoco, rimettere il focus sullo slot che lo aveva prima del click: per esempio ControllerHelpers ricorda il focus precedente e lo ripristina se il pane del Toast non c'è più. In alternativa, il click sul Toast non sposta il focus. Aggiungere un e2e: TextInput a fuoco, click sul Toast, il testo successivo va ancora nel TextInput.

### VIS-2 · medium · lib/ratacharm/components/audio.rb:45

**Audio: un'etichetta letta come byte o in locale C solleva Encoding::CompatibilityError al draw**

- Fonte: revisione (robustness). Verifica: CONFIRMED.
- Scenario: label: è il nome di un file con caratteri non ASCII, per esempio 'canción.wav'. Il nome arriva da Dir.children o ARGV in locale C (BINARY) oppure da File.read (US-ASCII). "#{glyph} #{label}" unisce il glifo UTF-8 '▶' ai byte e solleva. Nel runtime compare l'ErrorScreen, e ogni ridisegno lo ripropone: si esce solo con q. Charming solleva sullo stesso testo, ma la decisione 3 e la serie ICH-199/ICH-212 correggono questi casi anche lì. Audio non è stato toccato (bug.md, 'Testo letto in locale C ... nei 16 componenti rimasti').
- Prova: $R/review-vis/e2e_audio_image_bytes.rb, eseguito con run_app reale e uscita con q. Primo frame: ErrorScreen con 'Encoding::CompatibilityError / incompatible character encodings: UTF-8 and BINARY (ASCII-8BIT) / lib/ratacharm/components/audio.rb:45'. Con AUDIO_LABEL=utf8 il frame mostra '▶ canción.wav'. probe_bytes.rb (stessa cartella): con l'etichetta US-ASCII viene 'RAISED Encoding::CompatibilityError: incompatible character encodings: UTF-8 and US-ASCII'.
- Verificatore: Riprodotto. Il glifo UTF-8 unito a un'etichetta letta come byte solleva, e l'ErrorScreen torna a ogni frame. Audio non è nel README (righe 151-158) né nei fix ICH-199 e ICH-212, benché il commit 3dca888 dica «remaining components». Anche Charming solleva, ma la decisione 3 corregge proprio questi casi. Prova: Rieseguito $R/review-vis/probe_bytes.rb: 'audio label US-ASCII: RAISED Encoding::CompatibilityError: incompatible character encodings: UTF-8 and US-ASCII', BINARY lo stesso, 'audio label UTF-8 ok: ▶ canción.wav'. e2e_audio_image_bytes.rb (run_app): primo frame ErrorScreen 'Encoding::CompatibilityError / incompatible character encodings: UTF-8 and BINARY (ASCII-8BIT) / lib/ratacharm/components/audio.rb:45'.
- Correzione proposta: text: label ? "#{glyph} #{Ansi.utf8(label.to_s)}" : glyph, con una spec in locale C come quelle di Spinner e Timer. Aggiungere Audio all'elenco del README (righe 151-158).

### VIS-3 · medium · lib/ratacharm/components/image.rb:54

**Image: il fallback arriva a ratatui senza conversione: con i byte solleva TypeError, con l'ANSI mostra frammenti di escape**

- Fonte: revisione (robustness). Verifica: CONFIRMED.
- Scenario: Il terminale non ha la grafica Kitty, oppure NO_COLOR è impostato, quindi si disegna il fallback. Con fallback: "[#{nome}]" e un nome BINARY (Dir.children in locale C) o US-ASCII (File.read), RatatuiRuby solleva TypeError 'expected String, Text::Span, ...'. Nel runtime compare l'ErrorScreen a ogni frame. Un fallback con lo stile di Charming ('\e[31mno image\e[0m') mostra '[31mno image[0m'. Charming invece stampa il fallback com'è, colorato.
- Prova: $R/review-vis/e2e_audio_image_bytes.rb con IMAGE_ONLY=1: ErrorScreen 'TypeError / expected String, Text::Span, Text::Line, or Array of Text::Lines/Spans, got "[canci\xC3\xB3n.wav]"'. Con AUDIO_LABEL=utf8 si vede '[canción.wav]'. probe_bytes.rb (stessa cartella): 'image fallback US-ASCII' dà TypeError; 'image fallback ANSI' dà "[31mno image[0m     \n".
- Verificatore: Riprodotto. Il fallback va a ratatui senza conversione: con un testo BINARY o US-ASCII TypeError a ogni frame, cioè un'app inutilizzabile sui terminali senza Kitty. Con un fallback ANSI si vedono gli escape come testo. Image non è nella lista del README e non è un limite accettato. La parte ANSI da sola sarebbe low. Prova: Rieseguito $R/review-vis/probe_bytes.rb: 'image fallback BINARY: RAISED TypeError: expected String, Text::Span, Text::Line, or Array of Text::Lines/Spans, got "[canci\xC3\xB3n.wav]"', lo stesso per US-ASCII, 'image fallback ANSI: "[31mno image[0m     \n..."'. Con IMAGE_ONLY=1 e2e_audio_image_bytes.rb mostra l'ErrorScreen 'TypeError ... got "[canci\xC3\xB3n.wav]"'. Codice: image.rb:54 text: @fallback.to_s.
- Correzione proposta: Paragraph.new(text: Ansi.text(@fallback.to_s), wrap: true): converte i byte, gli SGR e i tab come fa Paragraph. Aggiungere una spec con un fallback BINARY.

### CORE-7 · low · lib/ratacharm/patches.rb:77

**Una view senza draw fa uscire l'app invece di mostrare l'ErrorScreen**

- Fonte: revisione (robustness). Verifica: CONFIRMED.
- Scenario: Una view definisce per errore `drow` invece di draw, oppure un Component non definisce draw. View#draw (view.rb:45) solleva NotImplementedError, che è uno ScriptError e non uno StandardError. SafeRender (rescue => e) e i rescue di Charming non lo prendono: l'app termina al primo frame. Un RuntimeError nello stesso punto mostra invece l'ErrorScreen.
- Prova: Script $R/review-core/not_implemented.rb: «raising: 1 frame(s), error screen shown: true» e «typo: run_app RAISED NotImplementedError: TypoView#draw(frame, area) not implemented».
- Verificatore: Riprodotto. View#draw (view.rb:45) solleva NotImplementedError, che è uno ScriptError. SafeRender (patches.rb:77, rescue => e) non lo prende e l'app termina. Il README (sezione Patches) promette l'ErrorScreen per gli errori di disegno. In Charming, View#render di default restituisce "" (presentation/view.rb:21-23): lo stesso refuso non fa crashare. È un errore di programmazione con messaggio chiaro, e il terminale viene ripristinato: low. Prova: Rieseguito $R/review-core/not_implemented.rb: «raising: 1 frame(s), error screen shown: true» e «typo: run_app RAISED NotImplementedError: TypoView#draw(frame, area) not implemented».
- Correzione proposta: In View#draw sollevare uno StandardError (per esempio NoMethodError o una Ratacharm::Error), oppure far intercettare a SafeRender anche NotImplementedError.

### CORE-8 · low · lib/ratacharm/ansi.rb:113

**SGR 58/59 (colore della sottolineatura) non riconosciuto: i parametri diventano blink, dim, reset o colori**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: Il testo con «\e[58;5;31m» (sottolineatura rossa) diventa lampeggiante (il 5) e rosso (il 31). «\e[1;58;2;0;0;0m» perde il grassetto, perché i due 0 azzerano lo stato. Un terminale applica solo il colore della sottolineatura.
- Prova: Script $R/review-core/ansi_probe.rb: «underline color 58;5;31 → [["underlined", [:red, nil, [:slow_blink]]]]» e «58;2;0;0;0 → [["bold?", nil]]».
- Verificatore: Riprodotto. apply_code (ansi.rb:101-119) non conosce 58 e 59: il 58 consuma un solo parametro e quelli successivi diventano blink, colori o reset. Charming non emette mai SGR 58 (in lib/ nessuna occorrenza): il difetto richiede contenuto esterno, quindi low. Prova: Rieseguito $R/review-core/ansi_probe.rb: «underline color 58;5;31 [[["underlined", [:red, nil, [:slow_blink]]]]]» e «underline color 58;2;0;0;0 [[["bold?", nil]]]»: il grassetto si perde.
- Correzione proposta: Trattare 58 come 38 e 48, consumando i parametri con extended_color (RatatuiRuby accetta underline_color), e 59 come reset. Aggiungere la spec.

### CORE-9 · low · lib/ratacharm/theme.rb:15

**La cache di Theme cresce senza limiti e non si invalida mai**

- Fonte: revisione (performance). Verifica: CONFIRMED.
- Scenario: (1) Una view creata a ogni repaint con theme: Charming::UI::Theme.load_builtin("nord") (o con theme.merge(...)) aggiunge voci a ogni frame e tiene vivi tutti i Theme: la memoria cresce per tutta la sessione. (2) Con un token AdaptiveColor, cambiare Charming::UI::Background.assume (il rimedio del README) dopo il primo draw non cambia i colori di ratacharm, mentre Charming dipinge già il colore nuovo.
- Prova: Script $R/review-core/theme_cache.rb: «cache entries after 200 repaints: 400»; «AdaptiveColor text fg: dark=#ffffff after assume=:light ratacharm=#ffffff charming paints=#000000». Il commento a theme.rb:6-7 assume temi registrati una sola volta.
- Verificatore: Riprodotto. La chiave della cache è [theme, token], e Charming::UI::Theme non ridefinisce hash né eql?. load_builtin e merge creano oggetti nuovi: ogni repaint aggiunge voci e tiene vivi i Theme. La cache ignora anche Background.assume. Con i temi registrati sull'app l'oggetto è sempre lo stesso: il difetto richiede un uso poco comune, quindi low. Prova: Rieseguito $R/review-core/theme_cache.rb: «cache entries after 200 repaints: 400» e «AdaptiveColor text fg: dark=#ffffff after assume=:light ratacharm=#ffffff charming paints=#000000». Charming presentation/ui/theme.rb:20-30: default è memoizzato, load_builtin legge il file a ogni chiamata.
- Correzione proposta: Usare ObjectSpace::WeakKeyMap per theme oppure una cache limitata, e mettere nella chiave UI::Background.assume e ColorSupport.level.

### CORE-10 · low · spec/renderer_spec.rb:12

**renderer_spec non verifica che i body con solo draw e i componenti annidati ricevano il ClippedFrame**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: Tre mutazioni realistiche passano sia la suite dell'area sia la suite intera: (a) il Renderer passa il frame grezzo ai body che hanno solo draw (renderer.rb:16); (b) ClippedFrame#render_widget passa @frame ai componenti (renderer.rb:46); (c) clip non scarta le altezze negative (renderer.rb:67). Con (a) o (b) un Clear fuori dal buffer torna a mandare ratatui in panic. Con (c) un rect con y: 2 e height: -1 solleva RangeError.
- Prova: Script $R/review-core/mutate.rb, sulle copie in .../review-core/mut/. rawframe_draw, nested_rawframe e clip_height danno «125 examples, 0 failures» sulla suite dell'area e «1019 examples, 1 failure [spec/generators_spec.rb:147]» sulla suite intera. Quell'unico fallimento compare anche con una copia non mutata (identity): dipende da -I.
- Verificatore: Riprodotto con mutanti miei sulla suite intera. Tutti e tre sopravvivono, e ognuno riporta un bug già corretto: panic di DRAW-3 e DRAW-5, RangeError di DRAW-6. Prova: $R/verify-core/mutate.rb (copia di lib/ in verify-core/mut/<nome>, rspec -I). identity: «1019 examples, 1 failure ["spec/generators_spec.rb:147"]» (artefatto del path). sanity (Renderer callable → nil): «542 failures», quindi viene caricata la copia. rawframe_draw, nested_rawframe e clip_height: «1019 examples, 1 failure ["spec/generators_spec.rb:147"]». Effetti con $R/verify-core/core10_effects.rb: «[rawframe_draw] draw_only: FATAL fatal: index outside of buffer», «[nested_rawframe] nested: FATAL fatal: index outside of buffer», «[clip_height] neg_height: RAISE RangeError: can't convert negative integer to unsigned». Con identity tutti «OK».
- Correzione proposta: Aggiungere tre esempi: un body con solo draw e un componente passato a render_widget che controllano frame.is_a?(ClippedFrame) o disegnano un Clear oltre il buffer; un rect con y > 0 e altezza negativa.

### CORE-11 · low · spec/ansi_spec.rb:21

**ansi_spec non fissa né il colore 37 né il reset con SGR vuoto**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: Due mutazioni passano la suite dell'area e la suite intera. (1) BASIC[7] da :gray a :white: nella spec «\e[37;90mx» il 90 sovrascrive il 37, che quindi non viene mai verificato. (2) Rimozione di `codes = [0] if codes.empty?`: \e[m, che tput sgr0 emette, smette di resettare e i colori passano al testo seguente.
- Prova: Script $R/review-core/mutate.rb: gray_white ed empty_sgr danno «125 examples, 0 failures» e «1019 examples, 1 failure [spec/generators_spec.rb:147]» (artefatto di -I, presente anche con identity).
- Verificatore: Riprodotto: i due mutanti passano la suite intera. In ansi_spec.rb:21 il 90 sovrascrive il 37, e nessun esempio usa \e[m. Prova: $R/verify-core/mutate.rb, mutanti gray_white ed empty_sgr: «1019 examples, 1 failure ["spec/generators_spec.rb:147"]», lo stesso artefatto di identity. Effetti con $R/verify-core/core11_effects.rb. empty_sgr: [["r", [:red, []]], ["p", [:red, []]]], e sull'output reale di tput « ok» resta [:red] dopo il reset. gray_white: \e[37mx dà [:white] invece di [:gray].
- Correzione proposta: Aggiungere spans("\e[37mx") → fg :gray e spans("\e[31mr\e[mp") → «p» senza stile.

### CORE-12 · low · spec/backend_spec.rb:104

**backend_spec accetta un hover tradotto come drag del tasto sinistro**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: La mutazione `when "moved" then {button: button_code(event), motion: true}` (refactor plausibile: moved e drag nello stesso ramo) passa la suite dell'area e la suite intera. Con mouse_motion :all ogni movimento senza tasti arriva allora come drag? true con button_name :left, e Scrollbar o Canvas trascinano al semplice passaggio del mouse.
- Prova: Script $R/review-core/mutate.rb hover_as_drag: «1019 examples, 1 failure [spec/generators_spec.rb:147]» (artefatto di -I). Con la copia mutata l'evento moved diventa [:left, true, true] (button_name, drag?, motion?). La spec controlla solo motion?, click? e release?.
- Verificatore: Riprodotto. Il mutante passa la suite intera e trasforma un hover in un drag del tasto sinistro. La spec (backend_spec.rb:103-109) controlla solo motion?, click? e release?. Prova: $R/verify-core/mutate.rb hover_as_drag: «1019 examples, 1 failure ["spec/generators_spec.rb:147"]». $R/verify-core/core12_effects.rb (mouse_motion :all, evento moved), campi button_name, drag?, motion?, click?, release?: identity [:release, false, true, false, false], mutante [:left, true, true, false, false].
- Correzione proposta: Nell'esempio del moved controllare anche drag?: false e button_name: :release.

### CORE-13 · low · lib/ratacharm/backend.rb:180

**Backend::Size: i rami Hash e passthrough sono codice morto**

- Fonte: revisione (simplification). Verifica: CONFIRMED.
- Scenario: RatatuiRuby 1.5.2 restituisce sempre un Layout::Rect da get_terminal_size, quindi le righe 180 e 182 non vengono mai eseguite. Il modulo aggiunge un'astrazione che non serve a nulla.
- Prova: backend.rb:180 «return [value[:width], value[:height]] if value.is_a?(Hash)» e backend.rb:182 «value». /home/ichelema/.local/share/mise/installs/ruby/4.0.7/lib/ruby/gems/4.0.0/gems/ratatui_ruby-1.5.2-x86_64-linux/lib/ratatui_ruby.rb:496-503 costruisce sempre «Layout::Rect.new(x: raw["x"], ...)». Il task elenca queste righe tra quelle mai eseguite dalla suite.
- Verificatore: Difetto statico confermato. RatatuiRuby 1.5.2 restituisce sempre un Layout::Rect, e la suite intera non esegue mai le righe 180 e 182. Prova: /home/ichelema/.local/share/mise/installs/ruby/4.0.7/lib/ruby/gems/4.0.0/gems/ratatui_ruby-1.5.2-x86_64-linux/lib/ratatui_ruby.rb:496-503 «Layout::Rect.new(x: raw["x"], ...)». backend.rb:180 e :182. COVERAGE=1 sulla suite intera ($R/verify-core/coverage.out): «97.59% ratacharm/backend.rb missed: 180,182», «1019 examples, 0 failures».
- Correzione proposta: In Backend#size: `rect = RatatuiRuby.get_terminal_size; [rect.width, rect.height]`, ed eliminare il modulo Size.

### DEP-5 · low · README.md:189

**"Result.changed non serve handler" regge solo finché Charming non usa il tipo riservato: con on_change, come Charming annuncia, sei componenti sollevano a ogni tasto**

- Fonte: avversaria dep (robustness). Verifica: PLAUSIBLE.
- Nota dell'orchestratore: gravità da medium a low: rischio futuro: dipende da una versione di Charming che non esiste ancora.
- Scenario: Il gemspec accetta charming fino a 0.99 (~> 0.4). Charming dichiara Result.changed "reserved for a future on_change DSL" (result.rb:7, CHANGELOG.md:15, UPGRADING.md:53). Se una 0.x lo instrada come submit e select, cioè con component_action, un changed senza handler solleva UnhandledComponentEvent in development e in test. Il README promette "need no handler". Quindi le frecce su Calendar, Scrollbar, Paginator, BarChart e Chart, e il drag su Canvas, mostrano l'ErrorScreen in ogni app che ha seguito il README. Questo non è GEN-8 (interni privati): qui ratacharm dipende da un'API pubblica che resta inerte solo per ora.
- Prova: Simulazione. Copia di charming in $R/adversarial-dep/ch-onchange, con component_dispatch.rb modificato: `when :submitted, :selected, :changed` e changed: "on_change". Gemfile $R/adversarial-dep/onchange/Gemfile. Esito della suite: '1019 examples, 9 failures' (calendar_spec:296, paginator_spec:161, bar_chart_spec:317, chart_spec:354, canvas_spec:157, scrollbar_spec:288, gallery_spec:166/192/200). Messaggio in $R/adversarial-dep/rspec-onchange.txt: 'Charming::UnhandledComponentEvent: ... has no handler for :calendar :changed. Declare one: `on_change :calendar, :your_action`'. Componenti che restituiscono changed: calendar.rb:114, scrollbar.rb:124, paginator.rb:103, bar_chart.rb:118, chart.rb:131, canvas.rb:50.
- Correzione proposta: Non dipendere dal tipo riservato. Una strada: ControllerHelpers converte Result.changed in Result.handled prima di dispatch_component_result, così il comportamento di oggi resta identico. Un'altra: registrare un on_change di default quando Charming lo definisce (respond_to?(:on_change)). Aggiungere una spec che fissa il contratto.

### ENV-6 · low · examples/animation/app.rb:19

**examples/animation: se il terminale ha 0 colonne all'avvio, la view solleva ArgumentError e lo schermo resta vuoto anche dopo il resize, finché non si preme un tasto**

- Fonte: avversaria env (robustness). Verifica: SOLO AGENTE.
- Scenario: Il PTY parte a 0x0 e riceve la dimensione vera poco dopo, come succede con docker exec -t, con script senza dimensione o con alcuni terminali integrati negli IDE. Con width 0, `x.round.clamp(0, area.width - 1)` solleva ArgumentError. A 0x0 l'ErrorScreen non mostra nulla, e la modalità errore di Charming ignora il ResizeEvent. A 40x10 lo schermo resta vuoto finché non si preme un tasto. EX-x ha corretto il rimbalzo sotto le 15 colonne, non la larghezza 0.
- Prova: Script: $R/adversarial-env/ptyrun.py con size [0,0], resize a 40x10, attesa di 2 s, poi il tasto x. Tra il resize e il tasto l'app scrive 0 byte; il testo «bounce» compare solo dopo x. `ruby -e '2.0.round.clamp(0, 0 - 1)'` dà ArgumentError: min argument must be less than or equal to max argument. Nella stessa prova hello e gallery si ridisegnano dopo il resize.
- Correzione proposta: Uscire subito da draw quando l'area è vuota (`return if area.width.zero? || area.height.zero?`), oppure usare `clamp(0, [area.width - 1, 0].max)`.

### GEN-6 · low · lib/ratacharm/generators/screen_generator.rb:11

**I generatori scrivono in qualsiasi cartella con un *.gemspec: nel checkout di ratacharm, generate screen lascia 6 file e rompe la suite**

- Fonte: revisione (robustness). Verifica: CONFIRMED.
- Scenario: Il Quick start parte dal checkout di ratacharm. Se lì si lancia `bundle exec ruby exe/ratacharm generate screen home` dimenticando `cd myapp`, il comando scrive app/state, app/controllers, app/views e tre spec con `module Ratacharm`, poi fallisce con `Missing file: config/routes.rb` e i file restano. `generate component|view|controller` escono con 0. Le spec finite in spec/ fanno fallire il caricamento della suite di ratacharm.
- Prova: Copia pulita del repo (git ls-files) in $R/review-gen/r-outside/ratacharm. `.../r-bin/rc generate screen home` stampa sei `create ...` e `Missing file: config/routes.rb`, exit=1; app/controllers/home_controller.rb resta e inizia con `module Ratacharm`. `rc generate component counter`, `rc generate controller settings` e `rc generate view home edit` danno exit=0. `bundle exec rspec spec/controllers spec/views spec/state` nella copia dà `An error occurred while loading ./spec/controllers/home_controller_spec.rb ... NameError`. L'unico controllo è sul gemspec: /Dati/Sviluppo/Vendor/charming/lib/charming/generators/app_file_generator.rb:33-38.
- Verificatore: Riprodotto. Ho abbassato da medium: serve lanciare il generatore nella cartella sbagliata, mentre il Quick start dice 'cd myapp'. Senza --force non sovrascrive nulla, git status mostra subito i file e la pulizia è banale. Il controllo sul gemspec è lo stesso di Charming. Prova: Copia dei file tracciati in $R/verify-rest/outside/ratacharm. 'rc generate screen home' stampa sei 'create ...' e 'Missing file: config/routes.rb', exit=1; app/controllers/home_controller.rb resta e contiene 'module Ratacharm'. 'rc generate component counter' dà exit=0. rspec nella copia: 'An error occurred while loading ./spec/controllers/home_controller_spec.rb. NameError:' e lo stesso per le altre due spec. Controllo: /Dati/Sviluppo/Vendor/charming/lib/charming/generators/app_file_generator.rb:33-38.
- Correzione proposta: Aggiungere ai generatori ratacharm un controllo comune che giri prima di scrivere qualsiasi file: se mancano config/routes.rb o app/controllers/application_controller.rb, sollevare `Charming::Generators::Error, "Run this generator from a Ratacharm app root"`.

### GEN-7 · low · lib/ratacharm/generators/templates/app/root_file.template:15

**L'app generata, impacchettata come gem, va in crash all'avvio: il gemspec esclude i .keep e Zeitwerk rifiuta app/components (fix di GEN-01 incompleto)**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: Un'app con screen ma senza componenti, il caso comune, passa `gem build` e `gem install`. Poi l'eseguibile `myapp`, o `require "myapp"`, solleva Zeitwerk::Error: `the root directory .../gems/myapp-0.1.0/app/components does not exist`. Vale lo stesso per app/views in un'app senza view: il .keep della correzione GEN-01 di bug.md non entra nel pacchetto.
- Prova: Copia dell'app in $R/review-gen/r-apppkg/myapp, con gli autori compilati al posto dei TODO. `gem build myapp.gemspec` riesce, ma l'elenco di data.tar.gz non contiene app/components/.keep. Installata in .../r-apppkg/gh: sia `ruby -e 'gem "myapp"; require "myapp"'` sia il binstub .../r-apppkg/gh/bin/myapp danno `zeitwerk-2.8.3/lib/zeitwerk/loader/config.rb:143:in 'push_dir': the root directory .../myapp-0.1.0/app/components does not exist (Zeitwerk::Error) from .../lib/myapp.rb:15`. Il gemspec generato usa `Dir.glob("{app,config,exe,lib}/**/*")`, che salta i dotfile.
- Verificatore: Riprodotto: il glob del gemspec salta .keep, il pacchetto non ha app/components e Zeitwerk rifiuta la cartella mancante. Ho abbassato da medium. Impacchettare l'app non è un flusso documentato: il README usa bundle exec, e ratacharm non è su rubygems, quindi un'app installata come gem non trova la dipendenza altrove. Lo scheletro di Charming ha lo stesso problema con app/components/.keep. Prova: App $R/verify-rest/pkg/pkgapp (new, poi generate screen home, autori compilati). 'gem build' stampa 'Successfully built RubyGem', ma data.tar.gz non contiene app/components né i .keep. Estratta in verify-rest/pkg/extract, 'ruby -I extract/lib -e require "pkgapp"' dà "Zeitwerk::Loader::Config#push_dir: the root directory .../extract/app/components does not exist (Zeitwerk::Error)". Glob: Dir.glob("{app,config,exe,lib}/**/*") nel pkgapp.gemspec generato.
- Correzione proposta: Nel root_file.template di ratacharm registrare solo le cartelle che esistono: `%w[state components views controllers].each { |d| dir = File.expand_path("../app/#{d}", __dir__); loader.push_dir(dir, namespace: __APP_CLASS__) if Dir.exist?(dir) }`. In alternativa, aggiungere File::FNM_DOTMATCH al glob in `gemspec_attributes`.

### GEN-9 · low · lib/ratacharm/generators/templates/layout/sidebar/application_layout.rb.template:10

**Test: togliere `**super` dai pane del layout generato passa la suite dell'area, ma i componenti degli screen non ricevono più i click**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: Con la mutazione `def panes(area) = {sidebar: split(area).first}` sul template la suite resta a 66 esempi e 0 fallimenti. Con quel layout, nello screen del README (due Button) i click sul contatore non arrivano più e restano registrati solo i pane della sidebar. La prova end-to-end di generators_spec usa solo screen senza pane.
- Prova: $R/review-gen/r-mut/run.sh m1-layout-super (sostituisce `{sidebar: split(area).first, **super}`) → `66 examples, 0 failures`. Per l'effetto, l'app .../r-readme/demo (codice "A screen" del README più `generate layout`) e lo script .../r-readme/demo/probe_click.rb. Con il layout originale: `panes: [:sidebar, :hello, :counter]` e `after two clicks on the counter: [ Count: 2 ]`. Con LAYOUT_FILE=.../r-mut/mutated_layout.rb: `panes: [:sidebar]` e `[ Count: 0 ]`.
- Verificatore: Riprodotto: la mutazione sopravvive alla suite completa, compreso l'e2e dei generatori, perché la copia include il gemspec, e l'effetto si vede. Ho abbassato da medium: è una lacuna dei test, come le altre di questo gruppo, non un difetto del codice. Prova: bundle exec rspec -I review-gen/r-mut/m1-layout-super/lib (template senza **super): '1019 examples, 0 failures'. review-gen/r-readme/demo/probe_click.rb: con il layout originale 'panes: [:sidebar, :hello, :counter]' e 'after two clicks on the counter: [ Count: 2 ]'; con LAYOUT_FILE=r-mut/mutated_layout.rb 'panes: [:sidebar]' e '[ Count: 0 ]'.
- Correzione proposta: Nella prova end-to-end di spec/generators_spec.rb aggiungere uno screen con un Button in un pane e cliccarlo attraverso il layout, oppure verificare che `Layouts::ApplicationLayout#panes` contenga i pane della view.

### GEN-10 · low · README.md:54

**Seguendo il Quick start (root "home#show") e poi generate layout, la sidebar mostra "Home" due volte**

- Fonte: revisione (docs). Verifica: CONFIRMED.
- Scenario: Il README chiede di aggiungere `root "home#show"` accanto alla riga `screen :home` generata. Con il layout generato la sidebar elenca sia la route root sia la route :home, entrambe come "Home". Un click sulla seconda sposta l'evidenziazione su un'altra voce per la stessa schermata.
- Prova: App $R/review-gen/r-qs/myapp (Quick start, poi generate screen about e generate layout). Lo script .../r-qs/myapp/probe_sidebar.rb mostra le righe `> ● Home`, `    Home`, `    About`; dopo click(4, 3) diventano `    Home` e `> ● Home`.
- Verificatore: Riprodotto. Seguendo il Quick start (root "home#show" accanto a screen :home) e poi generate layout, la sidebar elenca Home due volte. Un click sulla seconda voce sposta il marker sulla stessa schermata. È un difetto estetico e di documentazione. Prova: App review-gen/r-qs/myapp: config/routes.rb ha 'root "home#show"' e 'screen :home, "home#show", title: "Home"'. probe_sidebar.rb dà '> ● Home', '    Home', '    About'; dopo click(4, 3) '    Home' e '> ● Home'. La guida è in README.md:54 e nel commento di templates/app/routes.template.
- Correzione proposta: Far saltare alla Sidebar le route con lo stesso controller#action, oppure scrivere nel README e nel commento di routes.template che la riga generata va sostituita con `root "home#show", title: "Home"` e il comando della palette con `navigate :root`.

### GEN-11 · low · spec/generators_spec.rb:79

**Test: togliere `Ratacharm::View::RESERVED` dal controllo di generate screen passa la suite; `generate screen panes` torna accettato e lo screen solleva ArgumentError**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: Con la mutazione `view_methods = Ratacharm::View.instance_methods(false) + Ratacharm::View.private_instance_methods(false)` la suite resta verde. `panes` è l'unico nome di RESERVED che non è anche un metodo di View, e la spec prova solo draw, theme, theme_style e paint_background.
- Prova: $R/review-gen/r-mut/run.sh m4-reserved lib/ratacharm/generators/screen_generator.rb → `66 examples, 0 failures`. Lo script .../r-mut/m4_probe.rb dà, sul repo, `Invalid screen name: panes is a Ratacharm::View method`. Sulla copia mutata dà `generate screen panes: accepted` e poi `ArgumentError: Demo::Panes::ShowView: View methods cannot be assign names (panes)`.
- Verificatore: Riprodotto: senza RESERVED la suite resta verde e generate screen panes torna accettato, poi il draw solleva. panes è l'unico nome di RESERVED che non è anche un metodo di View, e la spec non lo prova. Prova: bundle exec rspec -I review-gen/r-mut/m4-reserved/lib: '1019 examples, 0 failures'. review-gen/r-mut/m4_probe.rb, eseguito con le cartelle verify-rest/m4o e m4m: l'originale dà 'Invalid screen name: panes is a Ratacharm::View method'; il mutante 'generate screen panes: accepted' e poi 'ArgumentError: Demo::Panes::ShowView: View methods cannot be assign names (panes)'. View::RESERVED meno i metodi di View dà [:panes]. spec/generators_spec.rb:79 prova solo draw, theme, theme_style e paint_background.
- Correzione proposta: Aggiungere `panes` ai nomi della spec "refuses screen names the generated view cannot read".

### GEN-12 · low · spec/cli_spec.rb:82

**Test: togliere il binding ctrl+t dal chrome di generate layout passa la suite dell'area**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: Con la mutazione che rimuove `key "ctrl+t", :open_theme_palette, scope: :global` da LayoutGenerator#controller_chrome la suite resta a 66 esempi e 0 fallimenti. Il selettore di temi su ctrl+t, promesso dal README e dal README generato, sparirebbe senza che nessun test fallisca.
- Prova: $R/review-gen/r-mut/run.sh m2-ctrlt lib/ratacharm/generators/layout_generator.rb → `66 examples, 0 failures`. cli_spec.rb:82 controlla solo `layout Layouts::ApplicationLayout` e `on_select :sidebar, :go_to`, e la boot spec di generators_spec non preme ctrl+t. La promessa è in README.md:408-411.
- Verificatore: Riprodotto: togliere il binding ctrl+t dal chrome generato non fa fallire nessun test, mentre il README promette il selettore di temi su ctrl+t. Prova: bundle exec rspec -I review-gen/r-mut/m2-ctrlt/lib (layout_generator.rb senza 'key "ctrl+t", :open_theme_palette'): '1019 examples, 0 failures'. spec/cli_spec.rb:73-77 controlla solo 'layout Layouts::ApplicationLayout' e 'on_select :sidebar, :go_to'. gallery_spec usa un controller suo.
- Correzione proposta: Aggiungere `key "ctrl+t", :open_theme_palette` agli include attesi in cli_spec.rb:82, oppure premere ctrl+t nella boot spec dell'app generata.

### GEN-13 · low · lib/ratacharm/cli.rb:26

**Gli errori della CLI indicano ancora comandi `charming` ("Run `charming db:install sqlite3` first"): correzione di CLI-1 parziale**

- Fonte: revisione (docs). Verifica: CONFIRMED.
- Scenario: In un'app senza database, `ratacharm generate migration add_done_to_tasks` stampa "Run `charming db:install sqlite3` first.". `ratacharm db:schema:load` senza schema stampa "Run `charming db:schema:dump` first.". OwnName riscrive solo le righe che iniziano con `Usage: charming `. Il comando suggerito funziona tramite la gem charming, ma il nome non è coerente.
- Prova: cd $R/review-gen/r-time/demo; `.../r-bin/rc generate migration add_done_to_tasks` → "Database support is not configured. Run `charming db:install sqlite3` first.", exit=1. Il messaggio di db:schema:load è in /Dati/Sviluppo/Vendor/charming/lib/charming/database/commands.rb:146; quella parte è citata dal codice, non eseguita.
- Verificatore: Riprodotto: il messaggio suggerisce un comando charming, perché OwnName riscrive solo le righe 'Usage: charming '. La correzione di CLI-1 è parziale. Il comando suggerito funziona comunque, quindi è un difetto minore. Prova: In $R/verify-rest/gen/a/b/demo: 'rc generate migration add_done_to_tasks' stampa 'Database support is not configured. Run `charming db:install sqlite3` first.', exit=1. Codice: cli.rb:26 (sub(/\AUsage: charming /, ...)). Il messaggio di db:schema:load l'ho solo letto nel codice, senza eseguirlo.
- Correzione proposta: In OwnName#puts riscrivere anche i nomi tra backtick: `line.to_s.sub(/\AUsage: charming /, "Usage: ratacharm ").gsub("`charming ", "`ratacharm ")`.

### GEN-14 · low · examples/audio/app.rb:19

**examples/audio scrive /tmp/ratacharm-chime.wav con un nome fisso al caricamento: un secondo utente riceve Errno::EACCES**

- Fonte: revisione (robustness). Verifica: CONFIRMED.
- Scenario: Su una macchina con più utenti, il primo che avvia l'esempio o la suite crea /tmp/ratacharm-chime.wav con modo 0644. Per gli altri `File.binwrite` fallisce, perché fs.protected_regular=1 e il file non è loro. L'esempio muore al caricamento, prima della UI, e examples_spec, che lo carica, fallisce. La galleria fa lo stesso al primo `p` con ratacharm-gallery-chime.wav (examples/gallery/app.rb:35-40).
- Prova: `ls -la /tmp/ratacharm-chime.wav` → `-rw-r--r-- 1 ichelema ichelema 13274`; `sysctl fs.protected_regular` → 1. Simulazione con un file non scrivibile: TMPDIR=$R/review-gen/r-ex/tmpro (ratacharm-chime.wav con modo 0444) e lo script .../r-ex/audio_tmp.rb danno `examples/audio/app.rb:19:in 'IO.binwrite': Permission denied @ rb_sysopen ... (Errno::EACCES)`. Non provato con un secondo utente reale.
- Verificatore: Riprodotto con un file non scrivibile. L'esempio scrive un WAV dal nome fisso nella /tmp condivisa già al caricamento, e il file del primo utente ha modo 0644. Un secondo utente riceve EACCES, anche senza protected_regular, quindi l'esempio e examples_spec falliscono per lui. Su macOS TMPDIR è per utente e il problema non c'è. Prova: examples/audio/app.rb:19 CHIME = File.join(Dir.tmpdir, "ratacharm-chime.wav").tap { File.binwrite }; examples/gallery/app.rb:35-40 fa lo stesso al primo play. 'ls -la /tmp/ratacharm-chime.wav' dà '-rw-r--r-- 1 ichelema ichelema 13274'; 'sysctl fs.protected_regular' dà 1. Con TMPDIR=review-gen/r-ex/tmpro (file con modo 0444), r-ex/audio_tmp.rb dà "examples/audio/app.rb:19:in 'IO.binwrite': Permission denied ... (Errno::EACCES)". Non provato con un secondo utente reale.
- Correzione proposta: Scrivere il WAV in una cartella propria, per esempio `File.join(Dir.mktmpdir("ratacharm-audio"), "chime.wav")`, o con l'uid nel nome (`ratacharm-#{Process.uid}-chime.wav`). Stessa modifica in GalleryDemo.chime.

### GEN-15 · low · spec/cli_spec.rb:22

**Test: `ratacharm new NAME --force` non ha test; se Ratacharm::CLI#new_app ignora --force, la suite passa**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: Con la mutazione `args.delete("--force"); force = false` in new_app la suite resta a 66 esempi e 0 fallimenti. In quel caso `ratacharm new demo --force` su un'app esistente fallirebbe con "File already exists". Ratacharm::CLI#new_app reimplementa il metodo di Charming, quindi i test di Charming non lo coprono.
- Prova: $R/review-gen/r-mut/run.sh m5-newforce lib/ratacharm/cli.rb → `66 examples, 0 failures`. Il codice è in lib/ratacharm/cli.rb:33-41; l'opzione è documentata in README.md:396 e in NEW_USAGE.
- Verificatore: Riprodotto: se new_app ignora --force la suite resta verde, e new su un'app esistente fallisce. Ratacharm::CLI#new_app reimplementa il metodo di Charming, quindi i test di Charming non lo coprono. Prova: bundle exec rspec -I review-gen/r-mut/m5-newforce/lib: '1019 examples, 0 failures'. $R/verify-rest/v_gen15.rb: l'originale dà '{force: [0, nil]}', il mutante '{force: [1, "File already exists: Gemfile"]}'. Codice: cli.rb:33-41; spec/cli_spec.rb:48 prova --force solo su generate component.
- Correzione proposta: In cli_spec: `cli("new", "demo"); expect(cli("new", "demo", "--force")).to eq(0)`.

### HOS-6 · low · lib/ratacharm/components/viewport.rb:185

**Viewport conta i caratteri di controllo come colonne: righe vuote fantasma con wrap e scroll orizzontale oltre il testo**

- Fonte: avversaria hos (correctness). Verifica: CONFIRMED, prova rieseguita dall'orchestratore.
- Scenario: RatatuiRuby::Text.width conta 1 colonna per ogni carattere di controllo (NUL, CR, BS, ESC isolato, C1), ma ratatui non li disegna. Il Viewport usa quella misura in wrap_starts (riga 185) e in columns/max_column (righe 280 e 152). Con contenuto che porta byte di controllo (un log con \r di progresso, byte NUL di un file binario, overstrike BS di man) wrap: crea righe vuote. Così End mostra un pane vuoto, e lo scroll orizzontale va oltre la fine del testo.
- Prova: .../adversarial-hos/probe_width.rb: Text.width("\e") = 1, e anche BEL, BS, NUL, CR e C1. Paragraph però disegna "a\eb|" come "ab|". .../probe_viewport_ctrl.rb: "abc\0\0\0def\0\0\0ghi" con wrap in un pane 3x3 dà "rows=8 max_offset=5", e dopo End il pane mostra solo la scrollbar, senza testo. "0123456789" seguito da 30 "\x01" in un pane largo 5 dà "max_column=35 column=30", e il pane è vuoto. Progressbar toglie già [[:cntrl:]] prima di misurare (progressbar.rb:95).
- Correzione proposta: In plain (o in shown) togliere i caratteri di controllo con gsub(/[[:cntrl:]]/, ""), come fa Progressbar#width. Così misura e disegno coincidono in wrap_starts, cut e columns.

### INP-6 · low · lib/ratacharm/components/form.rb:260

**Form: un help: che non è una String fa sollevare TypeError al draw**

- Fonte: revisione (robustness). Verifica: CONFIRMED.
- Scenario: Un campo `{name: :a, input: TextInput.new, help: :hint}`, oppure un numero, oppure un oggetto i18n con to_s. Al primo draw ratatui solleva TypeError, e l'app mostra l'ErrorScreen (SafeRender) al posto del form. Charming disegna «hint». Label e note del Form passano già da to_s.
- Prova: Script $R/review-input/form_help.rb. Output: `help :hint: TypeError: expected String, Text::Span, Text::Line, or Array of Text::Lines/Spans, got :hint`, e lo stesso per 42. Charming dà `Charming Form::Input: "  A: |\n  hint"`. form.rb:260 passa `Ansi.utf8(field[:help])` senza to_s; per le note form.rb:251 usa `.to_s`.
- Verificatore: Riprodotto. form.rb:260 passa field[:help] ad Ansi.utf8, che restituisce invariato ciò che non è una String (ansi.rb:40), e al draw ratatui solleva TypeError. Le note passano invece da to_s (form.rb:251), le label dall'interpolazione. Charming disegna «hint». Un help che non è una String non è documentato: l'esempio a form.rb:7 usa una String. SafeRender mostra l'ErrorScreen e l'app non muore, quindi low. Prova: Rieseguito $R/review-input/form_help.rb. Output: `help :hint: TypeError: expected String, Text::Span, Text::Line, or Array of Text::Lines/Spans, got :hint`, lo stesso con 42, mentre `help "ok": ["A", "", "  ok", ""]` funziona. Charming: `"  A: |\n  hint"`.
- Correzione proposta: Usare `Ansi.utf8(field[:help].to_s)` a form.rb:260.

### INP-7 · low · lib/ratacharm/components/select.rb:133

**Form: con un Select senza opzioni, invio non avanza né invia**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: Il form ha come ultimo campo un Select ancora vuoto, perché le opzioni arrivano più tardi. Invio restituisce sempre handled: il form non parte con invio, ma solo con ctrl+s. Un Select vuoto in mezzo al form blocca anche l'avanzamento con invio. Con gli stessi campi, Charming invia al secondo invio {name: "Ada", tag: nil}.
- Prova: Script $R/review-input/form_empty_select.rb. Output: `{ratacharm: [:handled, :handled, :handled]}` e `{charming: [[:handled, nil], [:submitted, {name: "Ada", tag: nil}]]}`. select.rb:133 (`return Result.handled if options.empty?`) consuma invio anche se non apre niente.
- Verificatore: Riprodotto. select.rb:133 restituisce handled su invio anche senza opzioni. Il Form avanza solo se il campo risponde submitted o selected, oppure ignora invio (form.rb:27-29). Charming invia al secondo invio. Per il Select da solo il comportamento è voluto (spec/components/select_spec.rb:193-200), ma dentro il Form rompe la parità. Tab e ctrl+s funzionano ancora, quindi low. Prova: Rieseguito $R/review-input/form_empty_select.rb. Output: `{ratacharm: [:handled, :handled, :handled]}` e `{charming: [[:handled, nil], [:submitted, {name: "Ada", tag: nil}]]}`.
- Correzione proposta: Da tastiera, open_dropdown deve restituire nil quando non ci sono opzioni, così il tasto torna al Form e ai binding. Il click può restare handled. Va aggiornata la spec «stays closed and selects nothing without options».

### INP-8 · low · lib/ratacharm/components/select.rb:156

**Select chiuso perde lo stile di un'etichetta ListItem, contro il commento della classe**

- Fonte: revisione (docs). Verifica: CONFIRMED.
- Scenario: Con `label: ->(o) { ListItem.new(content: o, style: {fg: :red}) }` le opzioni della tendina aperta sono rosse, ma il campo chiuso no (fg nil). Il commento della classe (select.rb:7-8) dice che Line, Span e ListItem tengono lo stile «open or closed».
- Prova: Script $R/review-input/select_listitem_style.rb. Output: `ListItem style:  closed field fg=nil    open option fg=:red`. Per Span e Line l'output è fg=:red in tutti e due i casi. select.rb:156 prende `label.content` e scarta lo style del ListItem.
- Verificatore: Riprodotto. Il commento della classe (select.rb:7-8) promette che un ListItem tiene il suo stile anche a campo chiuso. select.rb:156 però usa solo label.content e perde lo style del ListItem. Il commento del metodo (select.rb:151-152) dice già «a ListItem shows its content»: i due commenti si contraddicono. Prova: Rieseguito $R/review-input/select_listitem_style.rb. Output: `ListItem style:  closed field fg=nil    open option fg=:red`. Con Span e Line l'output è fg=:red in tutti e due i casi.
- Correzione proposta: Per un ListItem, disegnare il campo con il suo stile (una Line con style: item.style intorno al contenuto). Oppure correggere il commento a select.rb:7-8.

### INP-9 · low · lib/ratacharm/components/text_input.rb:138

**TextInput senza focus: un valore largo quanto il pane si vede senza il primo carattere**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: Un TextInput di 10 colonne con il valore «abcdefghij», largo anche lui 10 colonne, senza focus, mostra «bcdefghij ». follow riserva la cella del cursore anche quando il cursore non viene disegnato. In un Form, un campo inattivo di 8 colonne con «ABCDEFGH» mostra «BCDEFGH».
- Prova: Script $R/review-input/ti_exact_fit.rb. Output: `"bcdefghij \n"` e `["Code", "  BCDEFGH", ""]`. text_input.rb:138 conta sempre `columns(text) + 1`.
- Verificatore: Riprodotto. text_input.rb:138 conta sempre la cella del cursore (columns(text) + 1), ma il cursore si disegna solo con il focus (:140). Senza focus, un valore largo quanto il pane scorre di una colonna e perde il primo carattere. È un residuo dello scroll orizzontale di INP-09. Il difetto è solo visivo e il valore resta intatto, quindi low. Prova: Rieseguito $R/review-input/ti_exact_fit.rb. Output: `"bcdefghij \n"` e `["Code", "  BCDEFGH", ""]`. Conto: follow(0, 10, 10, 11) fa @left = 1.
- Correzione proposta: Contare la cella del cursore solo con il focus: `columns(text) + (focused ? 1 : 0)`.

### INP-10 · low · lib/ratacharm/components/select.rb:26

**Nell'esempio del commento di Select il pane si chiama color ma il componente è color_select**

- Fonte: revisione (docs). Verifica: CONFIRMED.
- Scenario: Chi copia `{color: Rect.new(..., height: color_select.height)}` ha due esiti. Con lo slot :color, la view solleva NoMethodError su color_select. Con lo slot :color_select, il pane :color non corrisponde a nessuno slot: viene saltato e i click non arrivano alla tendina. Il nome del pane deve essere quello dello slot (memory/integrazione-charming.md, insidia 4).
- Prova: select.rb:26: `#   {color: Rect.new(x: 2, y: 2, width: 24, height: color_select.height)}`. examples/select/app.rb usa invece `{color_select: ...}`.
- Verificatore: Difetto statico. L'esempio chiama il pane :color ma legge color_select.height. Il nome del pane deve essere quello dello slot (memory/integrazione-charming.md, insidia 4), e i pane che non sono slot vengono scartati. Chi copia l'esempio ottiene un NoMethodError, oppure un pane che non riceve il mouse. Prova: select.rb:26: `#   {color: Rect.new(x: 2, y: 2, width: 24, height: color_select.height)}`. examples/select/app.rb:16 usa `{color_select: ...}`, e lo slot è :color_select (riga 36). controller_helpers.rb:127 tiene solo i pane con app_slot?(name).
- Correzione proposta: Scrivere `{color_select: Rect.new(x: 2, y: 2, width: 24, height: color_select.height)}`.

### INP-11 · low · lib/ratacharm/components/select.rb:80

**Spec di Select: nessun test per il click oltre l'ultima opzione e per il Clear sotto la tendina**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: Due mutazioni passano la suite dell'area. Prima: select.rb:80 senza `|| index >= options.length`. Un click sotto le opzioni, in un pane più alto della lista, dà Result.selected(nil) e selected_option nil. Seconda: togliere il Clear di select.rb:99. Il testo sotto la tendina traspare nelle righe delle opzioni.
- Prova: Script $R/review-input/test_gaps.sh, output in test_gaps.log: `sel_past_end ... 230 examples, 0 failures` e `sel_clear ... 230 examples, 0 failures`. Gli effetti sono in mutant_effects.log (`sel_past_end mutant: [Result kind=:selected value=nil, nil, false]`) e in sel_clear_effect.rb (mutante: `> aXXXXXXX`, originale: `> a`).
- Verificatore: Confermato su tutta la suite, non solo sulle spec dell'area. Le due mutazioni passano, e i loro effetti sono reali. Un click oltre le opzioni dà selected(nil) e selected_option nil. Senza il Clear il testo sotto la tendina traspare. Prova: Mio harness $R/verify-components/mutate_full.rb: copia di lib/ con la mutazione, tutta la suite tranne generators_spec. generators_spec.rb:147 fallisce con qualsiasi copia, l'ho provato con la mutazione NOOP. Log $R/verify-components/mutations_full.log: `sel_past_end: 1009 examples, 0 failures` e `sel_clear: 1009 examples, 0 failures`. Effetti con le mie copie, via review-input/mutant_effects.rb e review-input/sel_clear_effect.rb: `[Result kind=:selected value=nil, nil, false]` invece di `[Result kind=:handled, "red", false]`, e `> aXXXXXXX` invece di `> a`.
- Correzione proposta: Due esempi. Un click su una riga oltre le opzioni restituisce handled e chiude la tendina. Una tendina disegnata sopra del testo mostra righe pulite.

### INP-12 · low · lib/ratacharm/components/form.rb:56

**Spec del Form: nessun test per il primo campo dopo una nota, per il paste su un campo senza testo e per il click oltre le opzioni di Form::Multiselect**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: Tre mutazioni passano la suite dell'area. (1) form.rb:56 diventa `@active = 0`: con una nota in testa il testo digitato si perde (values {a: ""}). (2) form.rb:99 diventa `input&.handle_paste(event)`: un incolla con un Select attivo solleva NoMethodError. (3) Si toglie la guardia di form.rb:359: un click sotto le opzioni aggiunge nil al valore ([nil]).
- Prova: In $R/review-input/test_gaps.log, `form_first_focus`, `form_paste_respond` e `ms_click_past` danno tutte `230 examples, 0 failures`. mutant_effects.log mostra gli effetti: `{a: "x"}` diventa `{a: ""}`, `Result handled` diventa `NoMethodError`, `[]` diventa `[nil]`.
- Verificatore: Confermato su tutta la suite. Le tre mutazioni passano e cambiano il comportamento: con una nota in testa il testo digitato si perde, un paste con un Select attivo solleva NoMethodError, e nil finisce nel valore del Multiselect. Prova: $R/verify-components/mutations_full.log: form_first_focus, form_paste_respond e ms_click_past danno tutte `1009 examples, 0 failures`. Effetti con le mie copie mutate (review-input/mutant_effects.rb): `{a: "x"}` diventa `{a: ""}`, `Result handled` diventa `NoMethodError`, `[]` diventa `[nil]`.
- Correzione proposta: Tre esempi. Un form con una nota iniziale riceve il testo digitato. Un paste con un Select attivo restituisce handled. Un Multiselect con rows: maggiore delle opzioni ignora il click sulla riga vuota.

### INP-13 · low · lib/ratacharm/components/multi_select_list.rb:63

**Spec di MultiSelectList: le etichette ListItem (riga 63) non vengono mai eseguite**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: La mutazione fa restituire a multi_select_list.rb:63 la ListItem senza checkbox. Le righe perdono «[x]» e «[ ]» (`> ruby`, `  rust`), e la suite dell'area passa lo stesso.
- Prova: In $R/review-input/test_gaps.log: `msl63 ... 230 examples, 0 failures`. In mutant_effects.log l'originale è `["> [ ] ruby", "  [x] rust"]` e il mutante `["> ruby", "  rust"]`. Il codice attuale funziona: msl_listitem.rb disegna i box per ListItem con contenuto String, Line e Span.
- Verificatore: Confermato su tutta la suite. La mutazione passa e toglie le checkbox alle righe ListItem. Nessuna spec di MultiSelectList usa etichette ListItem. Prova: $R/verify-components/mutations_full.log: `msl63: 1009 examples, 0 failures`. Effetto con review-input/mutant_effects.rb msl63: `["> [ ] ruby", "  [x] rust"]` diventa `["> ruby", "  rust"]`. grep ListItem in spec/components/multi_select_list_spec.rb: nessun risultato.
- Correzione proposta: Aggiungere una ListItem all'esempio «draws List's rows: tabs expanded, styled labels behind the checkbox» (spec/components/multi_select_list_spec.rb:188).

### INP-14 · low · lib/ratacharm/components/text_input.rb:70

**Codice morto in Editing#follow: la guardia su size non scatta mai**

- Fonte: revisione (simplification). Verifica: CONFIRMED.
- Scenario: follow viene chiamato solo da TextInput#draw e TextArea#draw. Tutti e due escono prima se area.width <= 0 o area.height <= 0 (text_input.rb:134, text_area.rb:102). Quindi `size = [size, 1].max` non cambia mai il valore, e il commento descrive un caso che non può succedere.
- Prova: Togliendo la riga, la suite resta verde: $R/review-input/test_gaps.log dà `follow_dead ... 230 examples, 0 failures`. grep in lib/ trova follow solo a text_input.rb:138 e text_area.rb:106-107, sempre dopo le guardie.
- Verificatore: Confermato. follow ha solo tre chiamate e tutte vengono dopo le guardie area.width <= 0 / area.height <= 0. Quindi size è sempre >= 1 e la riga non cambia mai il valore: è codice morto. Prova: grep in lib/: follow( compare solo a text_input.rb:138 e text_area.rb:106-107, dopo text_input.rb:134 e text_area.rb:102. Editing è incluso solo in TextInput e TextArea. $R/verify-components/mutations_full.log: `follow_dead: 1009 examples, 0 failures`.
- Correzione proposta: Togliere la riga e il suo commento. Oppure tenere la guardia in follow e togliere quelle dei due draw.

### MVC-8 · low · lib/ratacharm/controller_helpers.rb:54

**Il layout di prova salta gli slot che hanno il nome di un metodo aggiunto a Object da una libreria (GEN-10)**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: In un'app --database, panes o content_area del layout leggono uno slot chiamato come un metodo che ActiveSupport aggiunge a Object (presence, try, to_param). In layout_slots `own` è vero perché Object#presence esiste, e il salto vale per tutto ciò che non è un metodo privato di Kernel. Il layout di prova quindi non riceve il componente: panes chiama Object#presence, che restituisce il layout stesso, e .height solleva NoMethodError. Il layout finale invece legge l'assign tramite read_over_object.
- Prova: $R/review-mvc/probe_layout_probe_gen10.rb → "slot :select: online / body" contro "slot :presence: NoMethodError: undefined method 'height' for an instance of #<Class:...>".
- Verificatore: Riprodotto. In layout_slots (controller_helpers.rb:53-54) own è vero anche per i metodi pubblici che una libreria aggiunge a Object. Per tutto ciò che non è un privato di Kernel lo slot viene saltato, e il layout di prova chiama Object#presence invece dello slot. Correzione incompleta di GEN-10, che copre solo il layout finale. Servono ActiveSupport, quel nome di slot e un layout che lo legge: low. Prova: Rieseguito $R/review-mvc/probe_layout_probe_gen10.rb: «slot :select: "online    \nbody      \n"» contro «slot :presence: NoMethodError: undefined method 'height' for an instance of #<Class:...>».
- Correzione proposta: Considerare propri del layout solo i metodi definiti in Ratacharm::View e nelle sue sottoclassi (owner sotto Ratacharm::View), non quelli di Object o Kernel.

### MVC-9 · low · lib/ratacharm/view.rb:74

**Il lettore degli assign passa le keyword al metodo nascosto come Hash posizionale**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: README.md:133 promette che i metodi nascosti da un assign, chiamati con argomenti, continuano a funzionare. Il lettore però è `|*args, &block| ... super(*args, &block)` e le keyword diventano un Hash posizionale. In una view con un assign `warn`, la chiamata `warn("low disk", category: :deprecated)` stampa anche "{category: :deprecated}". Un metodo di libreria con sole keyword (Object#with di ActiveSupport 7.1) solleva ArgumentError.
- Prova: $R/review-mvc/probe_reader_kwargs.rb → "stderr: low disk\n{category: :deprecated}\n" contro "" per la stessa chiamata fuori dalla view; "view.with(name: 'x'): ArgumentError: wrong number of arguments (given 1, expected 0)" contro Object.new.with(name: 'x') → {name: "x"}.
- Verificatore: Riprodotto. Il reader (view.rb:74, |*args, &block| e super(*args, &block)) passa le keyword al metodo nascosto come Hash posizionale. README:133 promette che con argomenti i metodi nascosti continuano a funzionare. Servono un assign con il nome di un metodo con keyword e una chiamata con keyword dentro la view: low. Prova: Rieseguito $R/review-mvc/probe_reader_kwargs.rb: nella view «stderr: "low disk\n{category: :deprecated}\n"», fuori dalla view «""». «view.with(name: 'x'): ArgumentError: wrong number of arguments (given 1, expected 0)» contro {name: "x"} fuori dalla view.
- Correzione proposta: Usare `|*args, **kwargs, &block|` e `super(*args, **kwargs, &block)`, oppure ruby2_keywords.

### MVC-10 · low · lib/ratacharm/shell.rb:32

**Uno slot :palette dell'app sostituisce quello di Shell e ctrl+p solleva NoMethodError**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: Ogni ApplicationController generato include Shell, quindi ogni schermata eredita lo slot :palette. Una schermata di un'app di disegno dichiara `slot(:palette) { List.new(items: colori) }` e lo ridefinisce. ctrl+p chiama open_palette_with, che chiama palette.reset sul List: NoMethodError e ErrorScreen. Charming usa il nome command_palette e tiene lo stato in sessione, senza slot.
- Prova: $R/review-mvc/probe_slot_palette.rb → "ctrl+p: NoMethodError: undefined method 'reset' for an instance of Ratacharm::Components::List".
- Verificatore: Riprodotto. Uno slot :palette della schermata sostituisce quello di Shell (shell.rb:32), e open_palette_with chiama reset su un List. Il README nomina lo slot :palette di Shell, il che attenua il problema. Non vieta però il nome, e l'errore è opaco: low. Prova: Rieseguito $R/review-mvc/probe_slot_palette.rb: «ctrl+p: NoMethodError: undefined method 'reset' for an instance of Ratacharm::Components::List» e «enter on the color list: picked "red"».
- Correzione proposta: Dare allo slot un nome meno generico (:command_palette o :ratacharm_palette), oppure sollevare un errore chiaro quando lo slot non è un Components::Palette.

### MVC-11 · low · lib/ratacharm/test_helper.rb:104

**type con "\n" inietta il carattere invece di Invio e l'a capo si perde**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: Il test chiama `run_app(app, *type("one\ntwo"))` su una TextArea. Un terminale reale manda Enter (KeyCode::Enter), mentre type inietta il carattere "\n", che il Backend traduce in key :"\n", un carattere di controllo. La TextArea non va a capo e il test vede "onetwo". Con "\t" succede lo stesso al posto di Tab.
- Prova: $R/review-mvc/probe_type_newline.rb → type("a\nb\tc") produce {code: "\n"} e {code: "\t"}; type("one\ntwo") disegna "onetwo"; type("one"), keystroke("enter"), type("two") disegna "one" e "two" su due righe.
- Verificatore: Riprodotto. type (test_helper.rb:103-105) inietta \n e \t come caratteri. crossterm non produce mai Char('\n') o Char('\t'): il byte 0x09 diventa Tab e il tasto Invio diventa Enter. Il test esercita quindi un evento che in produzione non arriva. Nessun documento promette la mappatura, ma il risultato sorprende: low. Prova: Rieseguito $R/review-mvc/probe_type_newline.rb: type("a\nb\tc") produce {code: "\n"} e {code: "\t"}. type("one\ntwo") disegna «onetwo»; type("one"), keystroke("enter"), type("two") disegna «one» e «two» su due righe.
- Correzione proposta: In type mappare "\n" e "\r" su keystroke("enter") e "\t" su keystroke("tab"), oppure documentare il limite accanto a quello sull'ASCII.

### MVC-12 · low · lib/ratacharm/test_helper.rb:86

**Ogni run_app resta in memoria fino alla fine del processo**

- Fonte: revisione (performance). Verifica: CONFIRMED.
- Scenario: Runtime#install_exit_hook di Charming registra `at_exit { restore_terminal }` per ogni Runtime, e run_app ne crea uno nuovo a ogni chiamata. Ogni Runtime, con l'applicazione, la sessione e il RecordingRenderer con tutti i frame, resta raggiungibile fino all'uscita del processo: una suite con molti run_app accumula memoria.
- Prova: $R/review-mvc/probe_runtime_leak.rb → dopo 200 run_app e GC.start: "live Charming::Runtime: 200 / live RecordingRenderer: 200 / frames retained: 968000 bytes".
- Verificatore: Riprodotto. Runtime#install_exit_hook di Charming (runtime.rb:201-206) registra at_exit { restore_terminal } per ogni Runtime, e la closure lo tiene vivo insieme ad app e RecordingRenderer. run_app crea un Runtime a ogni chiamata. Il costo è solo nelle suite di test: low. Prova: Rieseguito $R/review-mvc/probe_runtime_leak.rb: dopo 200 run_app e GC.start «live Charming::Runtime: 200», «live RecordingRenderer: 200», «frames retained: 968000 bytes».
- Correzione proposta: Usare in run_app una sottoclasse di Runtime con `def install_exit_hook = nil` (il ripristino lo fa già headless), oppure svuotare renderer e frame dopo run.

### MVC-13 · low · lib/ratacharm/test_helper.rb:85

**Nessuna spec copre il timeout: di run_app**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: Mutazione: togliere Timeout.timeout e chiamare Runtime#run direttamente. Con il mutante, un'app che non esce (ctrl+c associato, ErrorScreen aperto) blocca la suite per sempre, eppure la suite passa.
- Prova: $R/review-mvc/mutate.rb (mutante no_timeout) → spec dell'area "97 examples, 0 failures". Suite completa: "1019 examples, 1 failure", e l'unico fallimento (generators_spec.rb:147) compare anche con la copia non modificata (mutante identity: 1019 examples, 1 failure). probe_timeout.rb mostra il comportamento corretto dell'originale: "Timeout::Error: execution expired, elapsed=1.10, terminal_active?=false".
- Verificatore: Riprodotto con un mutante mio: senza Timeout.timeout la suite intera passa. Nessuna spec esercita timeout:, e gallery_spec.rb:39 intercetta Timeout::Error solo in caso di guasto. Prova: $R/verify-core/mutate.rb no_timeout (test_helper.rb:85-87 sostituite dalla sola chiamata a Runtime#run): «1019 examples, 1 failure ["spec/generators_spec.rb:147"]», lo stesso artefatto di identity. In spec/, Timeout e timeout: compaiono solo in ratacharm_spec.rb:37 e gallery_spec.rb:39.
- Correzione proposta: Aggiungere una spec con un'app che associa ctrl+c e `timeout: 0.2`, che si aspetta Timeout::Error e il terminale di test chiuso.

### MVC-14 · low · spec/view_spec.rb:26

**La spec di GEN-10 copre solo i metodi definiti su Object, non quelli aggiunti con un modulo (try)**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: Mutazione realistica di View.ruby_method?: `Object.public_instance_method(name).owner != Object` al posto di `[Kernel, BasicObject].include?(owner)`. La suite passa, ma il mutante rompe un caso che il README cita: ActiveSupport aggiunge try con il modulo Tryable incluso in Object, e View.new(try: ...) solleva ArgumentError.
- Prova: $R/review-mvc/mutate.rb (mutante v_ruby_method) → "97 examples, 0 failures"; nella suite completa fallisce solo l'artefatto generators_spec.rb:147. probe_tryable.rb: con l'originale "kept library", con il mutante "ArgumentError: ...: View methods cannot be assign names (try)".
- Verificatore: Riprodotto. Il mutante di View.ruby_method? passa la suite intera ma rifiuta un try mescolato in Object da un modulo, come fa ActiveSupport::Tryable. La spec (view_spec.rb:26-35) definisce presence direttamente su Object. Prova: $R/verify-core/mutate.rb v_ruby_method: «1019 examples, 1 failure ["spec/generators_spec.rb:147"]». $R/verify-core/mvc14_effects.rb: identity «kept: "assign" / :lib»; mutante «ArgumentError: Ratacharm::View: View methods cannot be assign names (try)».
- Correzione proposta: Aggiungere alla spec di GEN-10 un metodo mescolato in Object da un modulo, per esempio `Object.include(Module.new { def try(*) = :lib })`, rimosso a fine esempio.

### MVC-15 · low · lib/ratacharm/controller_helpers.rb:34

**Nessuna spec disegna sotto un Ratacharm::Layout un body che risponde solo a draw**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: Mutazione: in compose `view.respond_to?(:draw)` al posto di `view.respond_to?(:assigns)`. Il Renderer supporta i body che rispondono solo a draw (CORE-02): con il mutante, un body così sotto un layout solleva NoMethodError su assigns, e la suite passa lo stesso.
- Prova: $R/review-mvc/mutate.rb (mutante ch_compose_lambda) → "97 examples, 0 failures"; nella suite completa fallisce solo l'artefatto generators_spec.rb:147. probe_drawonly_layout.rb: con l'originale "card      \n", con il mutante "NoMethodError: undefined method 'assigns' for #<Object:...>".
- Verificatore: Riprodotto. Con respond_to?(:draw) al posto di respond_to?(:assigns) in compose la suite intera passa, ma un body con solo draw sotto un Ratacharm::Layout solleva NoMethodError. Prova: $R/verify-core/mutate.rb ch_compose_draw: «1019 examples, 1 failure ["spec/generators_spec.rb:147"]». $R/review-mvc/probe_drawonly_layout.rb con la copia in -I: identity «"card      \n"», mutante «NoMethodError: undefined method 'assigns' for #<Object:...>».
- Correzione proposta: Aggiungere a layout_spec un body che risponde solo a draw sotto un layout, verificando che disegni su tutto il frame.

### NAV-4 · low · lib/ratacharm/components/viewport.rb:141

**Viewport follow: dopo un log svuotato o accorciato non segue più, anche se at_bottom? è true**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: follow: true. L'utente sale di una riga e @following diventa false. Il log viene svuotato o ruotato (content = ""): at_bottom? è true, ma settle porta l'offset in fondo senza riattivare il follow. Arrivano 20 righe nuove e il Viewport resta in cima ("new 1-3") con at_bottom? false. Il commento dice che il follow riparte in fondo e che at_bottom? lo indica. In Charming l'app ricava follow da at_bottom? e quindi seguirebbe. Lo stesso succede se il pane si allarga finché tutto il contenuto entra.
- Prova: $R/review-nav/vp_follow.rb. Output: "cleared: at_bottom?=true", poi "grown: at_bottom?=false offset=0 [\"new 1 ▲\", \"new 2 █\", \"new 3 ▼\"]".
- Verificatore: Riprodotto, ma la severità era sovrastimata. Lo scenario del log svuotato ha un rimedio documentato: viewport.rb:11-12 chiede scroll_to(0) quando il documento cambia, e scroll_to riattiva il follow (viewport.rb:111). Con quella chiamata il follow riparte. Resta un caso: il pane cresce fino a contenere tutto dopo uno scroll in su. Lì at_bottom? è vero ma il follow non riparte, contro «(at_bottom? tells)» di viewport.rb:22-24. È un caso stretto, quindi low. Prova: Rieseguito $R/review-nav/vp_follow.rb. Output: `cleared: at_bottom?=true`, poi `grown: at_bottom?=false offset=0 ["new 1 ▲", ...]`. Mio script $R/verify-components/nav4_follow.rb. Output: `grown pane: at_bottom?=true`, poi `after 4 appends (12-row pane): at_bottom?=false last row="old 12 ▼"`. Con scroll_to(0) dopo lo svuotamento: `at_bottom?=true ["new 18 ▲", "new 19 █", "new 20 ▼"]`.
- Correzione proposta: In settle, dopo il clamp, rimettere @following = true quando @follow è vero e @offset >= max_offset, così il follow riparte ogni volta che la vista è in fondo.

### NAV-5 · low · lib/ratacharm/components/tree.rb:171

**Tree.new(nodes: nil) solleva NoMethodError; il Tree di Charming accetta nil**

- Fonte: revisione (robustness). Verifica: CONFIRMED.
- Scenario: Con Tree.new(nodes: config["tree"]) e la chiave assente, il costruttore solleva NoMethodError (undefined method 'each' for nil) e l'azione del controller va in errore. Anche tree.nodes = nil solleva. Il Tree di Charming usa Array(list) e mostra un albero vuoto.
- Prova: $R/review-nav/nav_probe1.rb. Output: NoMethodError "undefined method 'each' for nil". Con Charming (eseguito con bundle exec ruby -e): Charming::Components::Tree.new(nodes: nil) dà render "" e current_node nil; nodes = nil dà cursor_index 0.
- Verificatore: Riprodotto. tree.rb:171 chiama nodes.each senza Array(), quindi nil solleva sia in new sia in nodes=. Charming usa Array(list) e mostra un albero vuoto. L'input non è documentato (nodes è un array), quindi low. Prova: Mio script $R/verify-components/nav5_tree_nil.rb. Output: `ratacharm new: NoMethodError: undefined method 'each' for nil`, lo stesso per `nodes=`. Charming: `charming new: ["", nil]` e `charming nodes=: 0`. Codice Charming: /Dati/Sviluppo/Vendor/charming/lib/charming/presentation/components/tree.rb:91 `Array(list).flat_map`.
- Correzione proposta: In flatten usare Array(nodes).each, come fa Charming.

### NAV-7 · low · lib/ratacharm/components/table.rb:133

**Test: nessuna spec clicca una riga di Table o Tree scrollati; un click che ignora l'offset passa tutta la suite**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: Mutazioni realistiche: row_at parte da 0 invece che da @state.offset (Table), e index = event.y invece di @state.offset + event.y (Tree, tree.rb:109). Con una tabella scrollata in fondo, un click sulla prima riga visibile selezionerebbe la riga 0, che è nascosta. La suite dell'area passa, e passa anche la suite completa. Per la List (list.rb:88) la suite dell'area passa; la mutazione la catturano solo le spec di MultiSelectList e Filepicker.
- Prova: Harness $R/review-nav/mutate.rb con mutations2.rb: TB14-click-nooffset e TR10-click-nooffset danno "189 examples, 0 failures"; la suite completa senza generators_spec dà "1009 examples, 0 failures". L5-click-nooffset (mutations1.rb): area 0 failures, suite completa 2 failures (filepicker_spec.rb:252, multi_select_list_spec.rb:113). generators_spec.rb:147 fallisce con qualsiasi copia di lib/, anche con la mutazione NOOP: è un artefatto della copia, quindi l'ho escluso.
- Verificatore: Confermato. Le mutazioni di Table e Tree passano tutta la suite, e un click sulla prima riga visibile seleziona una riga nascosta. Per la List la suite completa cattura la mutazione (2 fallimenti), come il finding dice già. Prova: $R/verify-components/mutations_full.log: `TB14-click-nooffset: 1009 examples, 0 failures`, `TR10-click-nooffset: 1009 examples, 0 failures`, `L5-click-nooffset: 1009 examples, 2 failures` (filepicker_spec.rb:252, multi_select_list_spec.rb:113). Effetto con $R/verify-components/nav7_click_scrolled.rb. Originale: `"row 26" -> ["row 26"]` e `"n25" -> {label: "n25"}`. TB14: `-> ["row 1"]`. TR10: `-> {label: "n1"}`.
- Correzione proposta: In table_spec, tree_spec e list_spec: portare la selezione in fondo (end + draw), cliccare la prima riga visibile e controllare quale riga è selezionata.

### NAV-8 · low · lib/ratacharm/components/viewport.rb:275

**Test: viewport.rb:275 (Span in plain) non è mai eseguita; se la si cancella si ottiene TypeError e la suite passa**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: Mutazione: cancellare il ramo when RatatuiRuby::Text::Span di plain. Un Viewport con content Array che contiene una Span solleva TypeError ("expected a String or object that converts to String") alla freccia destra e al draw con wrap: true. Nessuna spec fa scorrere in orizzontale una Span o la manda a capo.
- Prova: mutations1.rb V1-span-plain: "189 examples, 0 failures"; la suite completa fallisce solo nell'artefatto generators_spec. $R/review-nav/vp_mut_demo.rb con la mutazione: "Span sideways: TypeError" e "Span wrapped: TypeError". Con lib/ del repo: ["123456789A", ""] e ["0123456789", "ABCDEFGHIJ"].
- Verificatore: Confermato. La suite non esegue mai plain con una Span. Senza quel ramo, lo scroll orizzontale e wrap: di una Span sollevano TypeError, e la suite passa lo stesso. Prova: $R/verify-components/mutations_full.log: `V1-span-plain: 1009 examples, 0 failures`. Rieseguito review-nav/vp_mut_demo.rb con la mia copia mutata: `Span sideways: TypeError: expected a String or object that converts to String` e `Span wrapped: TypeError ...`. Con lib/ del repo: `["123456789A", ""]` e `["0123456789", "ABCDEFGHIJ"]`.
- Correzione proposta: Nella viewport_spec, un content [Span lunga, "x"] con la freccia destra e con wrap: true, che confronta le righe mostrate.

### NAV-9 · low · lib/ratacharm/components/table.rb:160

**Test: i bordi delle colonne nel click sull'header non sono testati; togliere le colonne di spazio passa la suite**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: Mutazione: in column_at, gap Constraint.length(0) invece di length(1). Con 3 colonne su 8-13 celle, un click sull'etichetta "BB" ordina la colonna C. Le spec cliccano solo vicino all'inizio di "size" e sulla colonna "> ", quindi non si accorgono del cambio.
- Prova: mutations2.rb TB10-gap-none: "189 examples, 0 failures"; suite completa "1009 examples, 0 failures". table_columns.rb con la mutazione: "checked=1410 mismatches=211", di cui 91 su etichette disegnate (per esempio "n=3 w=8 x=6: drawn=1 column_at=2"). Con lib/ del repo: 11 mismatch, tutti su celle vuote.
- Verificatore: Confermato. Senza le colonne di spazio la suite passa, e 91 click su etichette disegnate ordinano la colonna sbagliata. Prova: $R/verify-components/mutations_full.log: `TB10-gap-none: 1009 examples, 0 failures`. review-nav/table_columns.rb con la copia mutata: `checked=1410 mismatches=211`, di cui 91 con drawn numerico, per esempio `n=3 w=8 widths=default x=6: drawn=1 column_at=2 line="  AA BB "`. Log: $R/verify-components/tb10_columns.log. Con lib/ del repo le discrepanze sono 11, tutte su celle vuote.
- Correzione proposta: Nella table_spec, per ogni x della riga di header disegnata, il click deve ordinare la colonna della lettera disegnata e restituire nil sugli spazi. Usare 3 colonne su un pane stretto.

### NAV-10 · low · lib/ratacharm/components/scrollbar.rb:152

**Test: la spec «esaustiva» della Scrollbar copre 3 configurazioni; quattro mutazioni realistiche passano la suite**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: S10: togliere clamp(low, high) in position_at. S2: floor invece di round in thumb_center (riga 165). Su 3705 click (barre da 3 a 24 celle, content da 1 a 1000, viewport da nil a 50) il thumb non copre più la cella cliccata 92 volte con S10 e 100 con S2: con barra di 4, content 8, viewport 1 e click sulla cella 0, la posizione diventa 2 e il thumb finisce sulla cella 1. S8: page = PAGE invece del viewport (riga 78) passa perché la spec usa viewport 10, che è uguale a PAGE. S7: horizontal_top hit-testato sulla riga in basso (riga 137); un click sulla barra disegnata in alto dà nil, ma la spec usa solo pane alti 1.
- Prova: mutations2.rb: S2-floor, S7-left-line, S8-page-viewport e S10-simple-proportional danno "189 examples, 0 failures"; la suite completa dà 1009 esempi e 0 failures. $R/review-nav/sb_probe_plain.rb: "thumb_misses=92"; sb_probe_floor.rb: "floor_thumb_misses=100"; sb_probe.rb sul codice originale: "thumb_misses=0". sort_sb_demo.rb con S7: nil invece di changed(1).
- Verificatore: Confermato. Le quattro mutazioni passano tutta la suite e hanno effetti reali. La spec dei tasti usa viewport 10, che è uguale a PAGE (scrollbar_spec.rb:101-106). La spec esaustiva prova solo tre configurazioni (:192-196), e per horizontal_top usa un pane alto 1 (bar_text, :54-57). Prova: $R/verify-components/mutations_full.log: S2-floor, S7-left-line, S8-page-viewport e S10-simple-proportional danno tutte `1009 examples, 0 failures`. Rieseguiti review-nav/sb_probe.rb (`thumb_misses=0`), sb_probe_plain.rb (`thumb_misses=92`) e sb_probe_floor.rb (`floor_thumb_misses=100`). Mio script $R/verify-components/nav10_sb.rb: l'originale dà `changed(1) track="▲█║▼"`, S10 dà `changed(2) track="▲║█▼"`; con viewport 5 page_down dà changed(5), con S8 changed(10). review-nav/sort_sb_demo.rb con S7 dà `nil` invece di `changed(1)`.
- Correzione proposta: Aggiungere configurazioni dove il clamp serve (per esempio content 8, viewport 1, barra 4), un viewport diverso da 10 nel test di page_up e page_down, e un horizontal_top su un pane alto più di una riga.

### NAV-11 · low · lib/ratacharm/components/list.rb:146

**Test: l'off-by-one di rewind in List, Table e Tree passa la suite (end + up fa scorrere la finestra)**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: Mutazioni: < invece di <= (list.rb:146, tree.rb:162) e > invece di >= (table.rb:220). Quando le righe riempiono esattamente il pane, il draw azzera l'offset e ratatui fa scorrere di nuovo la vista. In fondo a una List di 30 voci su 6 righe, up mostra item 24..29 con il cursore in basso, invece di item 25..30 con il cursore su item 29.
- Prova: mutations1.rb L1-rewind-lt e mutations2.rb TB5-rewind-gt e TR9-rewind-lt: "189 examples, 0 failures"; suite completa 1009 esempi, 0 failures. $R/review-nav/offbyone_demo.rb: con il repo ["  item 25" … "> item 29", "  item 30"]; con L1 ["  item 24" … "> item 29"].
- Verificatore: Confermato per List, Table e Tree. Le mutazioni passano tutta la suite, e con end seguito da up la finestra scorre di una riga. Prova: $R/verify-components/mutations_full.log: L1-rewind-lt, TB5-rewind-gt e TR9-rewind-lt danno tutte `1009 examples, 0 failures`. review-nav/offbyone_demo.rb con L1: `["  item 24" … "> item 29"]` invece di `[… "> item 29", "  item 30"]`. Mio script $R/verify-components/nav11_rewind.rb: con TB5 `["  h", "  row 24" … "> row 29"]` invece di `[… "> row 29", "  row 30"]`; con TR9 `["    n24 ▲" … ">   n29 ▼"]` invece di `[… ">   n29 █", "    n30 ▼"]`.
- Correzione proposta: In list_spec, table_spec e tree_spec: end, draw, up, draw. La finestra deve restare la stessa e il cursore deve salire di una riga.

### NAV-12 · low · lib/ratacharm/components/viewport.rb:142

**Test: column: insieme a wrap: true non è testato; senza il clamp le righe a capo perdono le prime colonne**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: Mutazione: settle non fa il clamp della colonna quando wrap? è vero (unless @column.zero? || wrap?). Viewport.new(content: "0123456789ABCDEFGHIJ", wrap: true, column: 3) mostra "3456789ABC" e "DEFGHIJ": i primi tre caratteri spariscono. La suite passa.
- Prova: mutations1.rb V12-column-clamp-always: "189 examples, 0 failures"; suite completa 1009 esempi, 0 failures. $R/review-nav/vp_mut_demo.rb: con il repo ["0123456789", "ABCDEFGHIJ"]; con la mutazione ["3456789ABC", "DEFGHIJ"].
- Verificatore: Confermato. Senza il clamp con wrap: le righe a capo perdono le prime colonne, e la suite passa. Prova: $R/verify-components/mutations_full.log: `V12-column-clamp-always: 1009 examples, 0 failures`. review-nav/vp_mut_demo.rb con la copia mutata: `wrap+column: ["3456789ABC", "DEFGHIJ"]`. Con lib/ del repo: `["0123456789", "ABCDEFGHIJ"]`.
- Correzione proposta: Aggiungere al test di offset: e column: un caso con wrap: true che controlla le righe mostrate.

### NAV-13 · low · lib/ratacharm/components/tabs.rb:96

**Test: lo scorrimento indietro di Tabs quando i titoli stanno esattamente nel pane non è testato (< passa la suite)**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: Mutazione: < width invece di <= width in first_visible. Con i titoli aa bb cc dd, end su 10 colonne fa scorrere la barra. Poi su un pane di 19 colonne, dove tutti i titoli stanno esattamente, la barra resta " bb | cc | dd" e "aa" non torna. La suite passa.
- Prova: mutations1.rb T1-scrollback-lt: "189 examples, 0 failures"; suite completa 1009 esempi, 0 failures. offbyone_demo.rb: con il repo [" aa | bb | cc | dd"]; con la mutazione [" bb | cc | dd"].
- Verificatore: Confermato. Con < la barra non torna al primo titolo quando tutti i titoli entrano esattamente nel pane, e la suite passa. Prova: $R/verify-components/mutations_full.log: `T1-scrollback-lt: 1009 examples, 0 failures`. review-nav/offbyone_demo.rb con la copia mutata: `Tabs 19 cols after end at 10: [" bb | cc | dd"]`. Con lib/ del repo: `[" aa | bb | cc | dd"]`.
- Correzione proposta: Nella tabs_spec, dopo end, un pane largo esattamente quanto tutti i titoli: la barra deve tornare al primo.

### NAV-14 · low · lib/ratacharm/components/table.rb:189

**Test: l'ordinamento della Table con decimali e il terzo toggle sulla stessa colonna non sono testati**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: Mutazioni: cell.to_i invece di cell.to_f (riga 189), e toggle_sort senza && @sort_direction == :asc (riga 64). Con la prima, i valori 1.5, 1.2, 1.9 escono non ordinati. Con la seconda, il terzo toggle sulla stessa colonna resta discendente, mentre Charming torna ascendente. La suite passa con entrambe.
- Prova: mutations2.rb TB7-sortkey-int e TB8-toggle-always-desc: "189 examples, 0 failures"; suite completa 1009 esempi, 0 failures. $R/review-nav/sort_sb_demo.rb: con il repo ["1.2","1.5","1.9"] e ["a","b","c"]; con TB7 ["1.5","1.2","1.9"]; con TB8 ["c","b","a"].
- Verificatore: Confermato. Tutte e due le mutazioni passano la suite. In Charming il terzo toggle_sort torna ascendente (stessa condizione flipping), quindi TB8 romperebbe anche la parità. Prova: $R/verify-components/mutations_full.log: TB7-sortkey-int e TB8-toggle-always-desc danno `1009 examples, 0 failures`. review-nav/sort_sb_demo.rb: con TB7 `["1.5", "1.2", "1.9"]`, con TB8 `third toggle: ["c", "b", "a"]`; l'originale dà `["1.2", "1.5", "1.9"]` e `["a", "b", "c"]`. Charming: /Dati/Sviluppo/Vendor/charming/lib/charming/presentation/components/table.rb:96-98.
- Correzione proposta: Nella table_spec, una colonna di decimali e tre toggle_sort di fila sulla stessa colonna.

### NAV-15 · low · lib/ratacharm/components/tree.rb:181

**Test: un nodo del Tree con children: [] non è testato; trattarlo come ramo passa la suite**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: Mutazione: branch? diventa !node[:children].nil? invece di node[:children]&.any?. Una cartella vuota (children: []) mostra "▸" e invio dà Result.handled invece di selected(node), quindi on_select non scatta più. Charming tratta children vuoti come una foglia. La suite passa.
- Prova: mutations2.rb TR8-branch-empty: "189 examples, 0 failures"; suite completa "1009 examples, 0 failures". $R/review-nav/tree_empty_demo.rb: con il repo ">   empty_dir" e Result selected; con la mutazione "> ▸ empty_dir" e Result handled.
- Verificatore: Confermato. La mutazione passa la suite. Charming tratta children vuoti come una foglia, quindi la mutazione romperebbe anche on_select. Prova: $R/verify-components/mutations_full.log: `TR8-branch-empty: 1009 examples, 0 failures`. review-nav/tree_empty_demo.rb: l'originale dà `">   empty_dir"` e `Result kind=:selected`; il mutante dà `"> ▸ empty_dir"` e `kind=:handled`. Charming: /Dati/Sviluppo/Vendor/charming/lib/charming/presentation/components/tree.rb:111-113.
- Correzione proposta: Nella tree_spec, un nodo con children: [] disegnato senza freccia, su cui invio restituisce selected(node).

### OVL-4 · low · lib/ratacharm/components/modal.rb:72

**Tab persi in Modal, Toast, HelpOverlay, EmptyState, Palette e nel titolo di Block; un tab nella StatusBar nasconde il segmento di destra**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: Nel Modal il messaggio 'Name:\tAda' appare come 'Name:Ada'. Nell'HelpOverlay 'Quit\tnow' diventa 'Quitnow'. Nella Palette 'Go\thome' diventa 'Gohome', mentre la List mostra 'Go      home'. Il Toast misura il tab con Text.width e lascia una colonna vuota. StatusBar.new(left: 'a\tb', right: 'R') a 30 colonne: Charming misura il tab come una colonna, Ansi.text lo espande fino a 8 e la R finisce fuori dalla riga.
- Prova: $R/review-overlay/p03_tabs_titles.rb: Modal '│ Name:Ada │', Toast '│ ab  │', HelpOverlay '│ q  Quitnow', EmptyState 'ab', Palette '│▸ Gohome', Block '╭AB──', List '> Go      home'. $R/review-overlay/p14_statusbar_newline.rb: 'left con tab: ["a       b                     ", ...]', senza la R. È la stessa causa di TEXT-1 e CD-08: la correzione è arrivata solo in Tabs, Breadcrumbs, Badge, List, Paragraph e Ansi.text.
- Verificatore: Riprodotto. ratatui scarta i \t in Modal, Toast, HelpOverlay, EmptyState, Palette e nel titolo di Block. Il Toast misura il tab come una colonna. TEXT-1 e CD-08 hanno corretto solo Ansi.text, Paragraph, Tabs, Breadcrumbs, Badge e List. Nella StatusBar la R sparisce perché Ansi.text espande il tab dopo che Charming ha calcolato la riga. Nota: anche Charming su un terminale reale sposta la R (il terminale espande il tab), quindi per questa parte la parità tiene. Prova: Rieseguito $R/review-overlay/p03_tabs_titles.rb: Modal '│ Name:Ada │', Toast '│ ab  │', HelpOverlay '│ q  Quitnow', EmptyState 'ab', Palette '│▸ Gohome', Block '╭AB──', List di riferimento '> Go      home'. p14_statusbar_newline.rb: 'left con tab: ["a       b                     ", ...]', senza la R.
- Correzione proposta: Espandere i tab con Ansi.expand_tabs prima di passare il testo a ratatui: modal.rb:72 (e titolo e aiuto), toast.rb (anche in rect), help_overlay.rb:86, empty_state.rb:65, palette.rb:148, block.rb:89. Nella StatusBar, espandere i tab dei segmenti prima di passarli a Charming.

### OVL-5 · low · lib/ratacharm/components/block.rb:74

**Block attorno a una View semplice è una fermata di Tab che non prende tasti**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: slot(:stats) { Block.new(child: Stats.new, title: 'S') }, dove Stats è una Ratacharm::View semplice: è un caso documentato ('Frames ONE child component (or plain View)'). Tab porta il focus sul Block, che colora il bordo come a fuoco ma non gestisce tasti: invio non fa nulla e serve un altro Tab. Block#focusable? restituisce true perché la View non risponde a focusable?. Embed attorno a una Charming::View restituisce invece false. La regola di contract_spec vuole Block ed Embed come fermate solo attorno a qualcosa che prende tasti. La stessa causa si trova in ControllerHelpers#focusable_slot? (controller_helpers.rb:160): anche una View semplice in un pane è una fermata morta.
- Prova: $R/review-overlay/p10_block_plain_view.rb: '{block_focusable: true}' e '{embed_view_focusable: false}'. Nei frame 1-2, dopo tab e invio, il log resta vuoto; nel frame 3, dopo un secondo tab e invio, compare 'log: alpha'. $R/review-overlay/p10b_plain_view_pane.rb: stesso comportamento con la View nel pane, senza Block.
- Verificatore: Riprodotto. Block#focusable? restituisce true se il figlio non risponde a focusable?, come una View semplice, che il commento di Block cita come caso supportato. Il Block diventa così una fermata di Tab che non prende tasti. Contraddice la regola di contract_spec («Tab stops only around something that takes keys») e il commento «A frame is a Tab stop when what it frames is one». Embed invece dà false. Prova: Rieseguito $R/review-overlay/p10_block_plain_view.rb: '{block_focusable: true}', '{embed_view_focusable: false}'. Nei frame 1-2, dopo tab e invio, il log resta vuoto; nel frame 3 compare 'log: alpha'. p10b_plain_view_pane.rb dà lo stesso esito. Codice: block.rb:74 'def focusable? = !child.respond_to?(:focusable?) || child.focusable?'; la spec copre solo un figlio Paragraph (spec/components/contract_spec.rb:75-77).
- Correzione proposta: def focusable? = child.respond_to?(:focusable?) ? child.focusable? : child.respond_to?(:handle_key), come in Embed. In focusable_slot? considerare fermata senza focusable? solo lo slot senza componente (nil). Aggiungere al contract_spec il caso di un Block attorno a una View semplice.

### OVL-7 · low · lib/ratacharm/components/modal.rb:65

**Modal: tre mutazioni realistiche passano la suite dell'area (direzione della rotella, clamp dello scroll nel draw, confine del padding)**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: La suite dell'area resta verde con ognuna di queste mutazioni: rotella invertita (riga 65, scroll_up → +1); clamp di @scroll tolto dal draw (riga 87); `rect.height > CHROME` cambiato in `>=` (riga 77). Effetti: la rotella in giù scorre verso l'alto; un messaggio vivo che si accorcia mentre è scrollato mostra un corpo vuoto; un box alto 6 righe prende il padding e perde la riga vuota prima dell'aiuto. La spec della rotella fa due scroll_down e uno scroll_up partendo da 0: con il segno invertito il clamp a 0 dà lo stesso 'file 2'.
- Prova: $R/review-overlay/mutate.rb su copie di lib/ in $R/review-overlay/mut/modal_wheel, .../mut/modal_clamp e .../mut/v_m_pad: '269 examples, 0 failures' per ognuna sulle 14 spec dell'area. Sulla suite completa modal_wheel e modal_clamp danno '1019 examples, 1 failure', solo spec/generators_spec.rb:147, che fallisce anche con una copia identica (.../mut/identity1). $R/review-overlay/p11_modal_shrink.rb: l'originale mostra 'file 2..file 5', il mutante del clamp solo righe vuote; dopo scroll_down l'originale mostra 'file 2', il mutante della rotella 'file 1'.
- Verificatore: Riprodotto: le tre mutazioni sopravvivono alla suite completa. L'unico fallimento, generators_spec.rb:147, cade anche con la copia identica di lib, quindi è un artefatto della copia. Ho verificato che -I carica davvero la copia con un mutante di controllo. Gli effetti sono visibili. Prova: cd repo && bundle exec rspec -I <copia>: per review-overlay/mut/modal_wheel, modal_clamp e v_m_pad viene '1019 examples, 1 failure', solo spec/generators_spec.rb:147, uguale a mut/identity1. Mutante di controllo $R/verify-rest/mut/sanity (y → cancelled): modal_spec '16 examples, 3 failures'. Effetti con p11_modal_shrink.rb: l'originale mostra 'file 2..file 5', modal_clamp solo righe vuote; dopo scroll_down l'originale mostra 'file 2', modal_wheel 'file 1'. verify-rest/v_ovl7_pad.rb con height: 6: l'originale mostra 'one', 'two', una riga vuota e l'aiuto; v_m_pad mostra una riga vuota, 'one', l'aiuto e un'altra riga vuota.
- Correzione proposta: Nella spec della rotella partire da metà messaggio e controllare la direzione di ogni evento. Aggiungere un messaggio callable che si accorcia dopo 'end' e un Modal con height: 6.

### OVL-8 · low · lib/ratacharm/components/calendar.rb:129

**Calendar: nessuna spec copre il limite della colonna (weekday > 6)**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: Con `weekday > 7` al posto di `weekday > 6` la suite dell'area resta verde. Su un pane più largo di 21 colonne, che è consentito, un click a x = 22 o 23 sulla riga della settimana 14-20 giugno sceglie domenica 21 giugno invece di restituire nil. Le spec cliccano solo a x = 21, una colonna di separazione che dà già nil per column.zero?.
- Prova: $R/review-overlay/mut/cal_weekday2: '269 examples, 0 failures' sulla suite dell'area; '1019 examples, 1 failure' sulla suite completa (solo generators_spec.rb:147, artefatto della copia). $R/review-overlay/p18_calendar_wide_click.rb: l'originale dà '{x: 22, result: nil}', il mutante 'kind=:selected, value=2026-06-21'.
- Verificatore: Riprodotto: weekday > 7 sopravvive alla suite completa, a parte l'artefatto di generators_spec:147. Su un pane largo, un click a x = 22 o 23 sceglie la domenica della settimana dopo. Prova: bundle exec rspec -I review-overlay/mut/cal_weekday2/lib: '1019 examples, 1 failure', solo generators_spec.rb:147, come con identity1. Rieseguito $R/review-overlay/p18_calendar_wide_click.rb: l'originale dà '{x: 22, result: nil}' e '{x: 23, result: nil}', il mutante 'kind=:selected, value=2026-06-21' per entrambi. Codice: calendar.rb:129.
- Correzione proposta: In 'ignores headers, blanks, gutters, cells past the grid' aggiungere un click a x = 22 su un calendario disegnato in un pane di 30 colonne.

### OVL-9 · low · lib/ratacharm/components/sidebar.rb:31

**Sidebar: un title: non String (per esempio un Symbol) solleva TypeError a ogni draw**

- Fonte: revisione (robustness). Verifica: CONFIRMED.
- Scenario: Con Sidebar.new(routes: ..., title: :Menu), Ansi.utf8 restituisce il Symbol invariato e il Paragraph solleva TypeError a ogni draw: l'ErrorScreen compare su ogni schermata con la sidebar. Block, Modal e HelpOverlay accettano invece un Symbol come titolo e lo disegnano.
- Prova: $R/review-overlay/p03_tabs_titles.rb: 'Sidebar title Symbol: TypeError: expected String, Text::Span, Text::Line, or Array of Text::Lines/Spans, got :Menu'. Nella stessa prova 'Modal title Symbol' disegna '╭Delete──', 'HelpOverlay title Symbol' disegna '╭Help──' e 'Block title Integer' disegna '╭42──'.
- Verificatore: Riprodotto. Ansi.utf8 restituisce un Symbol o un Integer così come sono, e il Paragraph solleva a ogni draw. Block, Modal e HelpOverlay accettano gli stessi titoli. Il progetto ha già corretto casi analoghi (titoli non stringa di Tabs, CI-03 per le etichette di Select). Prova: $R/verify-rest/v_ovl9_sidebar.rb: 'title :Menu: TypeError: expected String, Text::Span, Text::Line, or Array of Text::Lines/Spans, got :Menu' e 'title 42: TypeError ... got 42'. In p03_tabs_titles.rb Modal disegna '╭Delete──', HelpOverlay '╭Help──' e Block '╭42──'. Codice: sidebar.rb:31 Ansi.utf8(@title).
- Correzione proposta: Usare Ansi.utf8(@title.to_s) alla riga 31.

### VIS-4 · low · lib/ratacharm/components/progressbar.rb:83

**Progressbar: il gradient ignora Charming::UI::ColorSupport.level e manda sempre colori a 24 bit**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: Con TERM=xterm-256color senza COLORTERM (Terminal.app di macOS, tmux senza Tc) il livello è :color256. Charming, il Theme e ActivityIndicator scendono a 38;5;n. Progressbar.new(gradient:) invece passa '#d5002b' a ratatui, che scrive 38;2;r;g;b: sui terminali senza truecolor i colori escono sbagliati. Con level :color16 Charming usa 31/35/34, ratacharm resta a 24 bit. Con level :none (TERM=dumb, o scelta dell'utente) Charming non colora e la barra di ratacharm sì. La parità con il gradient di Charming, promessa nel commento di classe, si rompe.
- Prova: $R/review-vis/probe_levels.rb. Con level color256: ratacharm_progressbar_fg ['#ff0000', '#d5002b', ..., '#0000ff']; Charming "[\e[38;5;196m=...\e[38;5;21m=]"; ratacharm_activity_fg [:indexed_196, :indexed_131, :indexed_80]. Con color16: ratacharm resta in esadecimale, Charming usa '\e[31m'. Con none: Charming "[====]", ratacharm ancora ['#ff0000', ...], mentre ActivityIndicator dà [nil, nil, nil].
- Verificatore: Riprodotto: il gradient ignora ColorSupport.level, mentre Theme e ActivityIndicator lo rispettano. Ho abbassato la severità: l'effetto è solo estetico e solo sui terminali senza truecolor (tmux approssima l'RGB). Con NO_COLOR crossterm toglie comunque i colori. Nessuna eccezione e nessun dato perso. Prova: Rieseguito $R/review-vis/probe_levels.rb. Con color256, color16 e none ratacharm_progressbar_fg resta ['#ff0000', '#d5002b', ..., '#0000ff']. Charming dà '\e[38;5;196m=...' con color256, '\e[31m=...' con color16 e '[====]' con none. ActivityIndicator dà [:indexed_196, ...] e [nil, nil, nil]. Codice: progressbar.rb:83 style: {fg: color}.
- Correzione proposta: Convertire ogni colore con il rendering di Charming, come fanno Theme e ActivityIndicator: style: Ansi.style(Charming::UI::Style.new(foreground: color)), che dà nil con :none. Aggiungere una spec con ColorSupport.level = :color256.

### VIS-5 · low · lib/ratacharm/components/chart.rb:148

**Chart: etichette e lettura arrotondate a 2 decimali danno 0 per dati piccoli e '-0' per negativi piccoli**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: Chart.new(series: [0.0012, 0.0034, 0.0021]) con latenze in secondi. Le due etichette dell'asse y dicono '0' e '0', anche se il minimo è 0.0012. Con il cursore su (1, 0.0034) la riga di lettura dice '1, 0'. Con series: [-0.004, 0.003] l'asse e la lettura mostrano '-0'. Result.selected porta il valore esatto, ma l'utente legge 0 su ogni punto: la lettura, che serve proprio a leggere i valori, non serve più.
- Prova: $R/review-vis/probe_chart_small.rb. Risultato: [[1, 0.0034], "                    1, 0\n0│s ...\n0│⡠⠔⠉ ..."]. Il secondo caso dà la lettura '0, -0' e le etichette '0' e '-0'.
- Verificatore: Riprodotto: con valori sotto 0,005 lettura ed etichette dicono 0, con negativi piccoli '-0'. Ho abbassato la severità: l'arrotondamento a 2 decimali è voluto e scritto nel commento (chart.rb:147, '0.125 → "0.13"'). Le etichette degli assi si possono passare con y_labels:, e Result.selected porta il valore esatto. Il '-0' è estetico. Resta il difetto: la riga di lettura non si può configurare. Prova: Rieseguito $R/review-vis/probe_chart_small.rb: [[1, 0.0034], "                    1, 0\n0│s ...\n0│⡠⠔⠉ ..."]. Con valori negativi piccoli la lettura dice '0, -0' e le etichette '0│' e '-0│'. Codice: chart.rb:148 value.round(2).to_s.delete_suffix('.0').
- Correzione proposta: Per |v| < 1 usare cifre significative, per esempio format('%.3g', v), e tenere round(2) sopra 1. Normalizzare -0.0 a 0. Aggiungere una spec con valori sotto 0.005.

### VIS-6 · low · lib/ratacharm/components/spinner.rb:51

**Spinner: i frame personalizzati letti come byte spariscono, ma il README promette che Spinner disegna testo non UTF-8**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: frames: File.read('frames.txt').split in locale C dà stringhe US-ASCII con byte alti; .b o Dir.children danno BINARY. Lo span del frame va a ratatui senza Ansi.utf8 e ratatui lo scarta: la riga mostra ' go' senza il frame, quindi l'animazione non si vede. Charming scrive i byte così come sono. README.md:151-158 elenca Spinner fra i componenti che disegnano testo non UTF-8. La correzione precedente (bug.md, 'Spinner perdeva l'etichetta') copre solo label.
- Prova: $R/review-vis/probe_bytes.rb. 'spinner frames US-ASCII' e 'spinner frames BINARY' danno entrambi " go       ". Il frame '⠋' manca.
- Verificatore: Riprodotto: un frame personalizzato letto come byte sparisce. Il README (righe 151-158) promette che Spinner disegna testo non UTF-8, ma la correzione precedente copre solo l'etichetta. È un caso raro: di solito i frame sono letterali nel sorgente. Prova: Rieseguito $R/review-vis/probe_bytes.rb: 'spinner frames US-ASCII: RESULT: " go       "' e 'spinner frames BINARY: " go       "', senza il frame '⠋'. Codice: spinner.rb:51 Span.new(content: frame) senza Ansi.utf8; l'etichetta invece passa per Ansi.utf8 (spinner.rb:52).
- Correzione proposta: Span.new(content: Ansi.utf8(frame), ...) in Spinner#line, con una spec in locale C sui frame.

### VIS-7 · low · lib/ratacharm/components/timer.rb:43

**Timer, Stopwatch, Spinner, Gauge e Audio mostrano come testo gli escape di un'etichetta con lo stile di Charming**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: Timer.new(duration: 150, label: Charming::UI::Style.new(foreground: '#ff0000').render('tea')) mostra '02:30 [38;2;255;0;0mtea[0m'. Charming rende '02:30 \e[38;2;255;0;0mtea\e[0m', cioè 'tea' in rosso. Stesso difetto in Stopwatch (stopwatch.rb:45), Spinner (spinner.rb:52), Gauge/LineGauge/Progressbar (gauge.rb:99) e Audio (audio.rb:45). Paragraph e ActivityIndicator invece convertono la stessa stringa. Il limite accettato in bug.md vale solo per Badge, Breadcrumbs e Toast.
- Prova: $R/review-vis/probe_ansi_labels.rb. Output: timer "02:30 [38;2;255;0;0mtea[0m"; stopwatch "00:00 [38;2;255;0;0mtea[0m"; spinner "- [38;2;255;0;0mtea[0m"; gauge "████[38;2;255;0;0mtea[0m"; audio "▶ [38;2;255;0;0mtea[0m"; paragraph "tea"; activity "B4 tea."; render di Charming "02:30 \e[38;2;255;0;0mtea\e[0m".
- Verificatore: Riprodotto: le etichette con lo stile di Charming mostrano gli SGR come testo in Timer, Stopwatch, Spinner, Gauge e Audio. Charming li mostra colorati, e Paragraph e ActivityIndicator li convertono. Il limite accettato di bug.md nomina solo Badge, Breadcrumbs e Toast. Non c'è iniezione nel terminale: ratatui scarta l'ESC. Prova: Rieseguito $R/review-vis/probe_ansi_labels.rb: timer "02:30 [38;2;255;0;0mtea[0m", stopwatch "00:00 [38;2;255;0;0mtea[0m", spinner "- [38;2;255;0;0mtea[0m", gauge "████[38;2;255;0;0mtea[0m", audio "▶ [38;2;255;0;0mtea[0m"; paragraph "tea"; render di Charming "02:30 \e[38;2;255;0;0mtea\e[0m". Codice: timer.rb:43 usa Ansi.utf8, non Ansi.text.
- Correzione proposta: Passare il testo di Timer e Stopwatch con Ansi.text(@timer.render) invece di Ansi.utf8. Per le etichette di Spinner, Gauge e Audio usare gli span di Ansi.text, come Paragraph. In alternativa, documentare il limite accanto a quello di Badge, Breadcrumbs e Toast.

### VIS-8 · low · lib/ratacharm/components/chart.rb:189

**Chart: un valore solo, o una serie costante, oltre 2**53 non si disegna, perché l'allargamento di ±1 si perde nei Float**

- Fonte: revisione (correctness). Verifica: CONFIRMED.
- Scenario: Primo campione di un grafico live con x in nanosecondi: datasets: [{data: [[1_730_000_000_000_000_000, 5]]}]. range dà [t-1, t+1] fra Integer, ma Axis.new li converte con Float() e tornano uguali. I limiti hanno ampiezza zero: ratatui non disegna il punto e highlight_cursor salta il cursore. Le etichette mostrano due numeri diversi che non corrispondono ai limiti reali. Succede lo stesso con series: [1e17, 1e17] sull'asse y. Il commento di classe promette 'a single value is widened by 1 on each side'.
- Prova: $R/review-vis/probe_chart.rb. 'chart costante 1e17': lettura '0, 1.0e+17', etichette '1.0e+17' due volte, area del grafico vuota. 'chart x ns timestamp single': lettura '1730000000000000000, 5', etichette x '99999999999999' e '0000000000001', nessun punto. 'chart un punto' con 5 disegna il punto.
- Verificatore: Riprodotto: oltre 2**53 l'allargamento di ±1 si perde nei Float, i limiti diventano uguali e non si disegna nulla. È un caso estremo e, con i timestamp, transitorio: dal secondo campione i limiti tornano diversi. Contraddice comunque il commento di classe. Prova: Rieseguito $R/review-vis/probe_chart.rb. 'chart costante 1e17': lettura '0, 1.0e+17', etichette '1.0e+17' due volte, grafico vuoto. 'chart x ns timestamp single': nessun punto, etichette x '99999999999999' e '0000000000001'. 'chart un punto' con 5 disegna il punto. Codice: chart.rb:189 [low - 1, high + 1].
- Correzione proposta: Confrontare e allargare in Float: se low.to_f == high.to_f, allargare di [1, low.abs * 1e-9].max, così i due limiti restano distinti dopo Float().

### VIS-9 · low · lib/ratacharm/components/paragraph.rb:17

**L'esempio nel commento di Paragraph usa Paragraph senza namespace e nel controller dà NameError**

- Fonte: revisione (docs). Verifica: CONFIRMED.
- Scenario: L'esempio di paragraph.rb:17 è '#   slot(:status) { Paragraph.new(text: -> { "#{jobs.count} jobs" }, token: :muted) }'. Copiato in un controller con include Ratacharm::ControllerHelpers, al primo draw dà l'ErrorScreen con NameError. Gli esempi degli altri componenti dell'area usano Ratacharm::Components::X.
- Prova: $R/review-vis/doc_paragraph_example.rb (run_app). Primo frame: 'NameError / uninitialized constant DocApp::HomeController::Paragraph'.
- Verificatore: Riprodotto: l'esempio copiato dà NameError. La stessa scorciatoia senza namespace c'è anche in breadcrumbs.rb:16, block.rb:19, embed.rb:23, paginator.rb:20 e toast.rb:23. È vero solo nell'area visualizzazione che gli altri esempi usano Ratacharm::Components::X. Il NameError è immediato ed esplicito, quindi low. Prova: Rieseguito $R/review-vis/doc_paragraph_example.rb: primo frame ErrorScreen 'NameError / uninitialized constant DocApp::HomeController::Paragraph'. Codice: paragraph.rb:17 '#   slot(:status) { Paragraph.new(...) }'. grep degli esempi con slot e costante non qualificata: breadcrumbs.rb:16, block.rb:19, embed.rb:23, paginator.rb:20, toast.rb:23.
- Correzione proposta: Scrivere Ratacharm::Components::Paragraph.new(...) nel commento.

### VIS-10 · low · spec/components/chart_spec.rb:138

**chart_spec non intercetta tre mutazioni realistiche di Chart: base delle barre con dataset misti, guardia sui limiti degeneri, '2.0' → '2'**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: Mutazione 1: in range, datasets.any? diventa datasets.all?. Con un dataset :bar e uno :line le barre non partono più da 0: la barra di 3 diventa vuota. Mutazione 2: si toglie '&& left < right && bottom < top' da highlight_cursor. Con y_bounds: [s.min, s.max] su una serie costante il draw solleva FloatDomainError: NaN. Mutazione 10: si toglie .delete_suffix('.0') e le etichette diventano '2.0' e '3.0', contro il commento di classe ('2.0 → "2"'). La suite dell'area resta verde in tutti e tre i casi.
- Prova: Runner $R/review-vis/mutate.rb con mutations.rb, ids 1, 2 e 10; copie in mut-1, mut-2 e mut-10 (diff -rq: cambia solo chart.rb). Risultato: '249 examples, 0 failures (copy loaded)' per tutte e tre. Effetti visti con show_mutants.rb 1 (originale: barre da 0, asse '0│'; mutata: asse '3│'), show_mutant2.rb (originale disegna, mutata 'FloatDomainError: NaN') e show_mutants.rb 10 (mutata: '3.0│' e '2.0│').
- Verificatore: Riprodotto: le mutazioni 1, 2 e 10 sopravvivono alla suite completa, a parte l'artefatto di generators_spec:147, e gli effetti si vedono. Prova: bundle exec rspec -I review-vis/mut-1, mut-2 e mut-10 (diff: cambia solo chart.rb, righe 185, 171 e 148): '1019 examples, 1 failure', solo spec/generators_spec.rb:147, che cade anche con la copia identica. show_mutants.rb 1: l'originale ha l'asse '0│', il mutante '3│'. show_mutant2.rb: l'originale disegna, il mutante dà 'FloatDomainError: NaN'. show_mutants.rb 10: il mutante mostra '3.0│', '2.0│' e la lettura '0, 2.0', l'originale '3│', '2│' e '0, 2'.
- Correzione proposta: Aggiungere tre esempi a chart_spec: dataset :bar più una linea (la riga dello 0 nell'asse y), y_bounds uguali senza eccezioni, e series: [2.0, 3.0] con etichette '2' e '3'.

### VIS-11 · low · spec/components/image_spec.rb:28

**image_spec non intercetta un'Image che disegna sotto il pane quando questo è più basso di rows (regressione di IMG-2)**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: La mutazione 39 sostituisce placeholder_rows(area.height, area.width) con placeholder_rows in Image#draw. Un'immagine di 4 righe in un pane di 2 righe in cima a uno schermo di 5 scrive le righe 2 e 3 sotto il pane, sopra i widget vicini. È proprio ciò che IMG-2 aveva corretto ('solo le celle visibili'). La spec controlla solo placeholder_rows(2, 3) e 'not_to raise_error' su uno schermo che ritaglia comunque.
- Prova: mutate.rb, id 39 ($R/review-vis/mut-39): '249 examples, 0 failures (copy loaded)'. show_mutants.rb 39: l'originale dà 'row 0: 3, row 1: 3, row 2: 0, row 3: 0' placeholder; la copia mutata 'row 0: 3, row 1: 3, row 2: 3, row 3: 3'.
- Verificatore: Riprodotto: con la mutazione 39 l'Image disegna sotto un pane più basso dell'immagine e la suite resta verde. La spec prova placeholder_rows(2, 3) e un draw in cui lo schermo è alto quanto il pane, quindi non vede nulla sotto il pane. Prova: bundle exec rspec -I review-vis/mut-39/lib (image.rb:58 placeholder_rows senza argomenti): '1019 examples, 1 failure', solo generators_spec.rb:147, artefatto. show_mutants.rb 39: l'originale dà 'row 2: 0 placeholder', 'row 3: 0 placeholder'; il mutante 'row 2: 3 placeholder', 'row 3: 3 placeholder'. Spec: spec/components/image_spec.rb:28-33.
- Correzione proposta: Aggiungere un esempio: draw_text(width: 6, height: 5) con un pane alto 2 e un'immagine di 4 righe, e controllare che le righe 2..4 non contengano PLACEHOLDER.

### VIS-12 · low · spec/components/progressbar_spec.rb:83

**progressbar_spec non intercetta un gradient con una cella in più (round invece di floor)**

- Fonte: revisione (test-quality). Verifica: CONFIRMED.
- Scenario: La mutazione 29 sostituisce .first((width * ratio).floor) con .round in paint_gradient. Con total: 3, update(1) e una riga di 8 celle, ratatui riempie 2 celle, ma il gradient dipinge 3 '=': la barra sembra più lunga del progresso. Le spec del gradient usano solo rapporti in cui width * ratio è intero (4 su 8, completo).
- Prova: mutate.rb, id 29 ($R/review-vis/mut-29): '249 examples, 0 failures (copy loaded)'. show_mutants.rb 29: l'originale dà " ==      \n", la copia mutata " ===     \n".
- Verificatore: Riprodotto: con round al posto di floor il gradient dipinge una cella in più e la suite resta verde. Le spec usano solo rapporti in cui width * ratio è intero. Prova: bundle exec rspec -I review-vis/mut-29/lib (progressbar.rb:79 .round): '1019 examples, 1 failure', solo generators_spec.rb:147, artefatto. show_mutants.rb 29 (total 3, update(1), larghezza 9): l'originale dà " ==      ", il mutante " ===     ". Spec del gradient: spec/components/progressbar_spec.rb:82-115.
- Correzione proposta: Aggiungere un caso con frazione ≥ 0,5, per esempio total: 3, update(1), width: 9, e controllare che le celle '=' siano 2.

## Smentiti

- NAV-6 (lib/ratacharm/components/table.rb:165): Table: un click su una cella vuota dell'header ordina una colonna vicina o una colonna senza etichetta → Non è un difetto con un esito sbagliato. Le 11 discrepanze su 1410 sono tutte celle vuote subito dopo un'etichetta troncata, in tabelle che non entrano nel pane. Nessun click su un'etichetta disegnata ordina la colonna sbagliata. La cella vuota ordina la colonna accanto, cioè quella che l'utente indica. Quando l'header ha meno etichette delle righe, il click ordina «the column under it», come dice table.rb:14-16. Il marker manca solo perché l'app non ha dato l'etichetta, e lo stesso vale per sort_by!.
- OVL-3 (lib/ratacharm/components/embed.rb:27): Embed: un Form di Charming costruito con form(name) in uno slot non si azzera con reset_form → Comportamento di Charming, documentato. Con Charming puro, un slot che memorizza form(:x) resta legato allo stato vecchio dopo reset_form, esattamente come con Embed. Charming chiede che i form builder restino metodi (CHANGELOG.md:96, UPGRADING.md:130), e ratacharm lo annota nell'insidia 17 di memory/integrazione-charming.md. Il pattern giusto funziona con Embed: un metodo che ricostruisce Embed.new(form(:signup) {...}) si azzera. La spec mancante è un promemoria interno, non un difetto per l'utente.
- OVL-6 (lib/ratacharm/components/filepicker.rb:9): Filepicker segue i symlink fuori da root: la promessa 'never climbs above root' non tiene → Il comportamento c'è, ma non è un difetto. 'It never climbs above root' parla della navigazione verso l'alto ('../', left, backspace), e quella tiene: alla radice ascend non sale. È la stessa promessa di Charming, che descrive root come «the upper boundary for navigation». Seguire i symlink è il comportamento normale di un file browser ed è identico in Charming 0.4.0. Nessun documento promette un confine di sicurezza sui path reali. Anche un symlink rotto elencato come file è standard (ls fa lo stesso).

## Scartati per il limite di 15 per area

- mvc: Shell non offre i nomi di Charming::Shell::Palette (open_command_palette, close_command_palette): un'app migrata da Charming solleva NoMethodError su ctrl+p (non riprodotto con uno script)
- gen: Test: togliere il flag executable da AppGenerator#file_templates passa la suite (impatto minimo: `bundle exec demo` e `bundle exec exe/demo` funzionano anche senza +x, verificato in PTY)

## Copertura dichiarata dai revisori

- core: Letti per intero: lib/ratacharm.rb, version.rb, backend.rb, renderer.rb, patches.rb, component.rb, theme.rb, ansi.rb; anche view.rb e test_helper.rb (catena Renderer/Component); le 8 spec dell'area; tutti i file in memory/, README.md, handoff.md.

Charming letti per intero: runtime.rb, internal/event_loop.rb, terminal/adapter.rb, events/*.rb, key_normalizer.rb, modified_key_parser.rb, tty_backend.rb, mouse_parser.rb, size.rb, controller/component_dispatch.rb, dispatching.rb, key_dispatch.rb, audio/system.rb, form/select.rb, form/multiselect.rb, ui/theme.rb (fino a riga 135), ui/ansi_codes.rb. Charming letti in parte: application.rb (temi), escape.rb, ui/style.rb, shell/sidebar.rb, presentation/components/image.rb, test_helper.rb. Anche tty-reader keys.rb e win_console.rb.

RatatuiRuby: letti events.rs, terminal/init.rs, storage.rs, rendering.rs, frame.rs e lib.rs (draw); in parte queries.rs, mutations.rs, style.rs; il Ruby di event, key, mouse, rect, gauge, line_gauge, terminal_lifecycle, output_guard e ratatui_ruby.rb.

PR #26 (lbpdevcodes/charming, aperta) letta via gh: local_mouse_event mantiene la stessa firma, Audio::System aggiunge un windows? privato senza conflitti, Runtime#render non cambia. Le patch restano innocue con la PR; anche un doppio caricamento è innocuo (prepend idempotente, ContentFocus protetto).

Verificato senza difetti:
- tabella di parità dei tasti TTY/Backend (key_parity.rb). Uniche differenze: LF diventa ctrl+j (TextArea gestisce già ctrl+j, quindi scartato), 0x1E e 0x1F.
- SIGTSTP/SIGCONT in PTY, sia a riposo sia durante il draw (pty_suspend.rb): terminale cooked mentre è sospeso, raw e ridisegno dopo CONT.
- dopo un panic il terminale viene ripristinato.
- i 44 componenti sono tutti richiesti; nessun warning con -w.
- testo ISO-8859-1 e Windows-1252 si disegna correttamente.
- la mutazione senza $stdout.flush in write_escape è equivalente: Ruby scrive subito su una TTY (verificato in PTY), quindi scartata.

Mutazioni: spec/generators_spec.rb:147 fallisce con qualsiasi copia passata con -I, anche non mutata: è un artefatto. La mutazione che toglie alt da character_event? è coperta fuori dall'area.

Non controllato:
- un host Windows reale: CORE-1 è simulato con inject_test_event; manca anche il paste su Windows.
- terminali reali oltre al PTY (Kitty, WezTerm).
- ControllerHelpers, Layout e Shell in profondità (letti solo mouse_target e register_view_artifacts).
- i componenti, se non tramite contract_spec e le repro (Viewport, Paragraph, List, TextInput, Embed).
- le prestazioni.

Repo e checkout di Charming intatti (git status invariato). Nessun processo lasciato attivo.
- mvc: Letti per intero: lib/ratacharm/shell.rb, controller_helpers.rb, view.rb, layout.rb, test_helper.rb; le spec dell'area (shell, controller_helpers, view, layout, test_helper, integration/runtime). Letti per intero anche backend.rb, renderer.rb, component.rb, patches.rb, theme.rb, components/palette.rb, README.md, handoff.md e memory/integrazione-charming.md, bug.md, decisioni.md, test.md, componenti.md, ratatui-ruby.md.

Charming, per intero: controller.rb, controller/{rendering, focus, focus_management, key_dispatch, dispatching, component_dispatch, class_methods, session_state, terminal}.rb, shell/palette.rb, test_helper.rb, runtime.rb, render_artifacts.rb, layout/rect.rb. Charming, in parte: application.rb, escape.rb, internal/event_loop.rb, shell/sidebar.rb, memory_backend.rb, generators/layout_generator.rb e il suo template sidebar.

RatatuiRuby: events.rs (inject_test_event e tabelle dei tasti), terminal_lifecycle.rb e i trap INT/TERM in ratatui_ruby.rb. Ratacharm, in parte: text_input, sidebar, list, select, toast, paragraph e i template dei generatori (app, screen, layout).

Mutazioni: circa 45 sulla copia di lib/ in mut/, con mutate.rb. Le mutazioni sopravvissute ma equivalenti o banali non sono finding: pop con if, LAYOUT_ASSIGNS senza :content, key_event con head, default di screen_text, close_palette senza render (Charming ridisegna dopo on_cancel), restore iniziale di headless, guard initialize*, etichette dei temi. th_raw_frame sopravvive nell'area ma contract_spec la cattura.

Attenzione: generators_spec.rb:147 fallisce con qualsiasi copia caricata con -I (lo fa anche la copia identica), è un artefatto della prova.

La cartella review-mvc conteneva già script di un run precedente (13:28–13:59, probe_exit_raise*, probe_layout_negative*, probe_kwargs, probe_layout_gen10...). Li ho usati solo come idee e ho riverificato ogni finding con script miei.

Non controllato: terminale reale (solo headless), percorsi solo Windows, tasti con ctrl+h/i/m che i terminali legacy non distinguono. Non controllato neanche la cache di Ratacharm::Theme, che non dipende da ColorSupport.level: fuori area e non verificata. Rischio principale: MVC-1 e MVC-2 colpiscono ogni app generata (Shell incluso) e chi la testa con run_app.
- input: Letti per intero: text_input.rb, text_area.rb, autocomplete.rb, select.rb, multi_select_list.rb, form.rb, button.rb. Letti per intero anche component.rb, components/list.rb, components/block.rb, view.rb, controller_helpers.rb, backend.rb, patches.rb, renderer.rb, test_helper.rb, ansi.rb e i file memory/ bug.md, componenti.md, decisioni.md, integrazione-charming.md, ratatui-ruby.md, test.md. Del README: righe 55-340 e 440-560.

Charming (codice sorgente): text_input, text_area, autocomplete, multi_select_list, form, form/field, select, multiselect, input, confirm, result, key_dispatch, component_dispatch, keyboard_handler, mouse_event. In parte: form/textarea, dispatching, controller.rb (paste), runtime.rb (dispatch).

RatatuiRuby: list_state.rb, Text.width (string_width.rs), Line#push_span, event/key/character.rb e modifier.rb, terminal_lifecycle (bracketed paste). Di events.rs ho letto i modificatori e il filtro dei rilasci. Di crossterm 0.29 ho letto windows/parse.rs nella parte dei tasti.

Spec: text_input_spec e contract_spec per intero. Delle altre ho letto i titoli di ogni esempio e le sezioni mirate (select: helper, mouse, data; form: Multiselect; autocomplete e multi_select_list: encoding).

Controlli senza difetti:
- Niente iniezione di escape: ratatui scarta ESC, BEL e C1 dalle celle (esc_probe.rb).
- Il cursore coincide con il layout di ratatui per ZWJ, bandiere, keycap, toni della pelle, VS16, congiunti indici e combinanti (width_probe.rb).
- Il Form end to end con tastiera e mouse funziona (form_e2e.rb, form_mouse.rb).
- Le mutazioni realistiche sono state 49 in quattro batch (batch1-4.sh). Le sopravvissute sono in INP-11..14.
- Su una riga di 100k caratteri tasto più draw costano circa 69 ms (perf_long_line.rb).

Non segnalati perché non promessi o in parità con Charming:
- il movimento per parola e un limite di lunghezza non esistono, né qui né in Charming;
- il Form trattiene Tab;
- un Select aperto resta aperto quando il focus va altrove (documentato);
- Select con `label: nil` va in crash, mentre List lo accetta.

Non controllato:
- Windows reale: INP-1 è riprodotto con l'evento iniettato, il comportamento di crossterm è letto dal codice;
- un terminale vero (ho usato solo l'harness headless), IME e tasti morti, il paste su Windows (crossterm non ha bracketed paste);
- Embed di un Form di Charming e gli altri componenti fuori dall'area.

Tutti gli script sono in $R/review-input/. Le copie mutate di lib/ sono in mut/. I due repository sono intatti (git status pulito) e non resta nessun processo avviato.
- nav: Ho letto per intero i 7 componenti dell'area (list, table, tree, tabs, paginator, scrollbar, viewport), le 8 spec dell'area, component.rb e block.rb. Lato Charming: List, Table, Tree, TabBar, Paginator, Viewport con content_lines.rb e position.rb, keyboard_handler, fuzzy_matcher, MouseEvent, ComponentDispatch e KeyDispatch. Lato RatatuiRuby: list.rs e list_state.rs, table.rs (render, parse_row, parse_cell, parse_constraints) e i wrapper Ruby di Table e Layout.split.

Ho letto solo in parte: renderer.rb (ClippedFrame), controller_helpers.rb (righe 100-188), backend.rb (traduzione di tasti e mouse), il README (catalogo e Known limits) e i documenti in memory/.

Non ho controllato: line_window.rb di Charming, i sorgenti Rust di tabs, scrollbar e paragraph (il loro comportamento l'ho dedotto da sonde e test), MultiSelectList, Sidebar e Filepicker (sottoclassi o utenti di List, di altre aree), le prestazioni su dati grandi, un terminale reale e Windows. Il hit-test dell'header della Table l'ho sondato su 1410 posizioni, con larghezze di default e alcune esplicite.

Mutazioni: il harness è $R/review-nav/mutate.rb, con i file mutations1.rb e mutations2.rb (66 mutazioni, ognuna su una copia di lib/ caricata per prima; il controllo LOADED conferma che si carica la copia). Le mutazioni sopravvissute che non segnalo sono equivalenti o di valore minimo: V3, V10, V11, V13, L4, L10, TB1, TB12, TB13. generators_spec.rb:147 fallisce con qualsiasi copia di lib/, anche senza mutazioni, quindi l'ho escluso dai conteggi della suite completa.

Non ho modificato nulla nel repo né in Charming. Un comando di pulizia con rm -rf è rimasto in coda per l'utente: non è stato eseguito e non serve.
- overlay: Letti per intero: i 13 file dell'area (modal, palette, help_overlay, toast, filepicker, calendar, breadcrumbs, sidebar, embed, status_bar, block, empty_state, badge); le fondamenta che usano (component, controller_helpers, renderer/ClippedFrame, view, layout, list, text_input, shell, ansi, theme, patches, test_helper); le 14 spec dell'area; handoff.md e memory (componenti, bug, integrazione-charming, ratatui-ruby, test, decisioni). Di Charming: controller/focus, key_dispatch, component_dispatch, dispatching, focus_management, session_state, render_artifacts, rendering, la parte di dispatch di controller.rb, events/mouse_event, Component, Modal, HelpOverlay, Toast, Filepicker, CommandPalette, CommandPaletteModal, FuzzyMatcher, Breadcrumbs, EmptyState, Badge, StatusBar, KeyboardHandler, shell/sidebar. Di RatatuiRuby: widgets/calendar.rb e src/widgets/calendar.rs.
Letti in parte: README (righe 140-340 e Known limits), examples/gallery/app.rb (layout e pagine Overlays, Lists, Data, Feedback, Media), runtime.rb di Charming (dispatch, resize, render), shell/palette.rb di Charming (prime 150 righe), view.rb di Charming.
Verificati e senza difetti: ESC, BEL e a capo nei nomi dei file vengono filtrati da ratatui, quindi nessuna iniezione nel terminale; l'intestazione del Calendar coincide con ratatui; la larghezza del Toast coincide con Charming; gli overlay più grandi dello schermo si adattano; Filepicker con radice /, cartelle illeggibili o sparite, 20k file (~15 ms a frame); Palette con 3000 comandi (~10 ms a tasto); il resize ridispaccia l'azione, quindi i bersagli degli overlay si ricalcolano; Button agisce sulla pressione, quindi il rilascio dopo la chiusura di un overlay non preme nulla; Embed con 15 componenti Charming senza tema (Filepicker e CommandPalette senza theme: sono già documentati). Altre 13 mutazioni (Palette, HelpOverlay, Toast, Calendar, Embed, Sidebar, Filepicker, Block) vengono uccise dalla suite dell'area.
Non controllati: terminale reale (solo il terminale di test) e doppio click reale; percorsi solo Windows; mutazioni sul codice degli overlay in controller_helpers.rb (area core); gallery_spec e spec di integrazione; sorgenti Rust di ratatui (non presenti in locale) oltre a calendar.rs; i campi del Form di Charming diversi da input dentro Embed.
Note sullo scratchpad: la cartella review-overlay conteneva già file di un'esecuzione precedente con lo stesso label (13:21-13:58). Ho riportato a 755 i permessi di fstree/root/locked, che quell'esecuzione aveva lasciato a 000. Un mio primo comando (mutate.sh, con un rm -rf solo dentro scratchpad/review/review-overlay/mut) è finito nella coda di conferma #7 e non l'ho rieseguito; il runner usato è mutate.rb, che non cancella nulla. Nessun file del repo né di Charming è stato modificato (git status pulito, salvo i quattro CLAUDE_*.md non tracciati già presenti). Nessun processo è rimasto attivo.
- vis: Letti per intero: i 17 file dell'area in lib/ratacharm/components; lib/ratacharm/{component,view,ansi,theme,renderer}.rb e lib/ratacharm.rb. Letti per intero anche gauge_spec, progressbar_spec, image_spec, ratatui_mascot_spec, ratatui_logo_spec e contract_spec. Documenti: handoff.md, memory/{bug,ratatui-ruby,componenti,test,decisioni,integrazione-charming}.md, README (righe 130-175, 315-391, 440-560).

Letti in parte: backend.rb (righe 1-85), test_helper.rb (1-120), patches.rb (solo SafeRender). Di chart_spec, bar_chart_spec, sparkline_spec, canvas_spec e markdown_spec ho letto i titoli e qualche esempio. Le spec di spinner, activity_indicator, stopwatch, timer, audio, paragraph e line_gauge non le ho lette: le ho esercitate solo con le mutazioni sulla suite dell'area (249 esempi).

Charming: spinner, time_display, stopwatch, timer, activity_indicator, progressbar, audio, image, chart, sparkline; image/{source,terminal,transmit,protocol/kitty}; markdown/renderer (in parte) e table_renderer; ui/color_support (in parte); internal/event_loop (in parte); runtime#enter_controller; events/mouse_event; on_select/timer in class_methods.

RatatuiRuby: ext/src/widgets/chart.rs, sparkline.rs e barchart.rs (righe 1-80); il wrapper Ruby di Chart/Axis/Dataset; Block#initialize; Gauge/LineGauge#initialize; Rect#centered. I sorgenti di ratatui 0.30 non ci sono: il comportamento l'ho verificato solo con prove.

Mutazioni: 44 eseguite su copie (mutate.rb/mutations.rb), 8 sopravvissute; riportate 1, 2, 10, 29 e 39. Non riportate: 4 e 7 (guardie di graph_rect su pane strettissimi) e 9 (marker del dataset: nessuna differenza visibile nei casi provati).

Candidati scartati perché l'input non è documentato o il limite è già noto: valore nil in BarChart (NoMethodError); Paragraph con un Array di String (la riga in byte sparisce, l'ANSI resta testo); tab persi nelle etichette di BarChart, Chart e Audio; x_bounds/y_bounds NaN espliciti (ArgumentError in highlight_cursor, stessa famiglia del limite accettato sui limiti espliciti); overflow vicino a 2**64 in Sparkline e BarChart (già in memory/ratatui-ruby.md); Stopwatch che conta i tick (l'EventLoop di Charming salta i tick persi, è il suo design); errore dei float in Timer (limite accettato).

Non controllato: terminale reale, salvo un PTY con `script` per VIS-1; Windows; filled_symbol/unfilled_symbol vuoti o larghi su un terminale vero (possibile spostamento della riga, non verificato); prestazioni su serie enormi; la cache di Theme quando il livello di colore cambia a runtime; la suite completa con NO_COLOR=1 e LANG=C (non rieseguita). Nella cartella review-vis ci sono file di una run precedente delle 13:xx (barchart_many*.rb, mut-m*, mut-n*, lib, fix-bars): non sono miei. I miei hanno orario 16:39-17:08, e ho controllato con diff che le mie copie mut-N cambiano solo il file mutato.
- gen: Cartella di lavoro: $R/review-gen. Le mie prove sono in r-bin/, r-qs/, r-trav/, r-outside/, r-names/, r-pkg/, r-db*/, r-readme/, r-apppkg/, r-ex/, r-mut/ e r-time/. Le cartelle a1..a11, mut/, names/, db/, pkg/ e checkout/ vengono da un tentativo precedente senza risultati. Le ho ignorate, tranne le gem activerecord e sqlite3 in db/dbapp/.gems, aggiunte in sola lettura al GEM_PATH per le app --database.

Letti per intero: exe/ratacharm, lib/ratacharm/cli.rb, lib/ratacharm/generators.rb, i 6 file di lib/ratacharm/generators/*.rb, i 13 template, ratacharm.gemspec, Gemfile, .gitignore, README.md, i 13 examples/*/app.rb (gallery compreso), spec/cli_spec.rb, spec/generators_spec.rb, spec/integration/examples_spec.rb e spec/integration/gallery_spec.rb. Poi handoff.md, memory/bug.md, integrazione-charming.md, decisioni.md, test.md, indice.md e ambiente.md. In lib/: ratacharm.rb, view.rb, layout.rb, shell.rb e test_helper.rb. In Charming: cli.rb, i generatori base, name, error, app_file, app, screen, component, controller, view, layout, database_installer, model e migration, tutti i template non sovrascritti e database/commands.rb.

Letti in parte: test_helper.rb di Charming (prime 100 righe), session_state.rb, focus.rb, patches.rb, controller_helpers.rb e component.rb (solo con grep). Non letti: memory/componenti.md, memory/ratatui-ruby.md e il codice di RatatuiRuby, usato solo tramite l'harness.

Provato davvero: il Quick start del README (new, bundle, screen, rspec, avvio reale in PTY con q); i blocchi "A screen" e "Testing" del README in un'app generata (2 esempi verdi); console con input da pipe; generate layout con ctrl+t e la palette; controller più view con una route; app --database con screen, modello, layout, 5 spec verdi e avvio in PTY. Inoltre gem build della gem, installazione in un GEM_HOME isolato e app generata da quella gem (bundle e spec verdi); i 13 esempi a 6 dimensioni (da 1x1 a 200x60, nessun errore); le promesse dei commenti degli esempi (click, paste, esc, rotella, ordinamento); le API citate dal README (tutte presenti, 44 componenti); 5 mutazioni.

Ipotesi verificate e scartate: GEM_HOME raggiunto via symlink (RubyGems risolve già il path), click sull'intestazione di widgets (a x=22 cade nello spazio tra le colonne), navigate_to (esiste come matcher), eseguibile senza bit +x (bundle exec funziona lo stesso).

Non controllato: Windows; bundle install con rete; i comandi db:migrate, db:rollback e db:schema:load lanciati dalla CLI; un secondo utente reale per GEN-14; screen con nomi assurdi come with_dispatch (sovrascriverebbe with_dispatch_state).

Il sistema di sicurezza ha messo in coda due miei comandi, che non ho ripetuto: #6 (rm -rf di una cartella dello scratch) e #9 (db:migrate e altri comandi in un'app dello scratch). Riguardano solo lo scratch e si possono scartare. Repo e checkout di Charming sono intatti (git status invariato) e non resta nessun processo avviato da me.

Gli ID GEN-1..GEN-15 seguono il prefisso richiesto, ma si sovrappongono agli ID GEN-1..GEN-10 già in memory/bug.md. Nei testi gli ID storici sono citati come GEN-01, GE-02 e CLI-1.
