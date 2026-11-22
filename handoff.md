# Handoff — stato del lavoro su ratacharm

Leggi questo file all'inizio di ogni sessione, poi [memory/indice.md](memory/indice.md).
Aggiornalo alla fine di ogni fase.

Issue: si tracciano nel progetto Linear **Ratacharm** (creato dall'utente il 2026-10-25).

## Obiettivo (richiesta dell'utente, 2026-10-25)

1. Integrazione completa con RatatuiRuby: tutti i widget, con un componente interattivo dove
   l'interazione ha senso.
2. Integrazione perfetta con Charming: un equivalente di ogni componente Charming, runtime,
   temi, generatori.
3. Correggere i bug dei widget esistenti e i bug evidenti incontrati lungo il lavoro, anche
   fuori dai widget. I bug di charming si correggono dentro ratacharm.
4. README aggiornato e suite di test completa.

**Criterio di fine:** tutti i widget integrati e funzionanti, suite di test completa e verde.

## Stato

- [x] Fondamenta, generatori, 44 componenti, audit e fix fino al 2026-11-06: storia in
      `git log`, cause ed esiti in [memory/bug.md](memory/bug.md), ambiente in
      [memory/ambiente.md](memory/ambiente.md), scelte in [memory/decisioni.md](memory/decisioni.md)
- [x] Revisione completa (2026-11-06): 104 finding, issue ICH-314…ICH-417; report e analisi
      in [REPORT_REVIEW.md](REPORT_REVIEW.md)
- [x] F1 chiusa (ICH-314…ICH-324, PR #4…#11). F2 chiusa (ICH-325…ICH-332, PR #12…#16; la
      PR #14 ha chiuso anche ICH-383 e ICH-384 della F7)
- [ ] F3 in corso: ICH-333 (PR #17), ICH-334 (PR #18), ICH-335 (PR #19), ICH-336 (PR #20),
      ICH-337 (PR #21) e ICH-338 (PR #22) chiuse
- Suite al 2026-11-22: 1092 esempi, 0 fallimenti nelle tre configurazioni; standardrb pulito

## Stato del codice

I limiti accettati sono in [memory/bug.md](memory/bug.md) (sezioni "Limiti accettati") e nel
README ("Known limits"). Dei 104 finding della revisione completa, lo stato di ognuno è in
Linear e nella sua riga RC- di `memory/bug.md`: vedi "Come riprendere il lavoro".

## Prossimo passo

Correggere le issue ICH-339…ICH-417 nell'ordine della sezione "Come riprendere il lavoro".
La fase F2 è chiusa: ICH-325…ICH-332 sono chiuse (ICH-383 e ICH-384, della fase F7, sono
chiuse con la PR #14). Nella fase F3 sono chiuse ICH-333 (PR #17), ICH-334 (PR #18),
ICH-335 (PR #19, che ha chiuso anche ICH-585, nata dal suo verify), ICH-336 (PR #20, solo
spec del Modal), ICH-337 (PR #21: tetto `MAX_SCROLL = 65_535` su `@max_scroll` del Modal)
e ICH-338 (PR #22: `Patches::ErrorModeResize` aggiorna `@screen` e il controller sui resize
in modalità errore, senza dispatch). Nella classe "Modalità errore di Charming" restano
ICH-352 e ICH-377. La prossima è ICH-339 (RC-NAV-7, low, label `Improvement`, nessun
blocco, solo spec): nessuna spec clicca una riga di Table, Tree e List scrollati, quindi un
click che ignora l'offset (`table.rb:133`, `tree.rb:109`, `list.rb:88`) passa la suite.
Branch da `/trinity:workflow:1_create-worktree master ICH-339 opus` (prefisso
`improvments`). Nella
classe "Validazione dei generatori" restano ICH-381 (label `Bug`) e, dalla PR #15, ICH-574
(un namespace esplicito è rifiutato da screen, view e controller) e ICH-575 (screen e
controller non confrontano `NOMEState` e `NOMEController` con i file dell'app), entrambe
medium. Usa i comandi `/trinity:workflow:1_create-worktree`, `2_work-issue`,
`2_work-simplify`, `2_work-verify` (facoltativo: prova l'app su un terminale vero con la
skill `.claude/skills/verify/`), `3_independent-review` e `5_remove-worktree`: se un
comando non è invocabile, chiedi all'utente di lanciarlo. Resta aperta da ICH-324 la issue
ICH-553 (low: lo spazio indivisibile scritto con AltGr su Windows resta un chord). Resta
aperta dalla review di ICH-326 la issue ICH-563 (low: `generate controller` accetta
un'ACTION con il nome di un metodo del controller, come `initialize`). Restano aperte dal
verify di ICH-335 ICH-583 (low: un resize subito dopo il primo frame non ridisegna fino al
primo input, e quel click usa la geometria vecchia) e ICH-584 (medium: un `Widgets::Canvas`
grezzo con limiti enormi blocca ancora l'app; il punto è `ClippedFrame#safe`, lo stesso del
BarChart grezzo qui sotto). Restano aperte da ICH-314 le segnalazioni upstream ICH-534 (il
loop di `read()` di crossterm 0.29 su un tty chiuso) e ICH-535 (la funzione di sblocco
mancante in `poll_event` di ratatui_ruby): finché mancano, resta la race tra il controllo
dell'hangup e `poll_event` mentre arriva input. Controlli ancora non fatti, candidati a
issue nel progetto Linear Ratacharm:

- F4 della review di ICH-314: dopo un resize da inattivo arriva un secondo `ResizeEvent` al
  primo input (un ridisegno in più, low). Nel verify di ICH-337 (rcvt, Linux, anche su
  `master`): dopo un resize il primo tasto (home nel Modal) cambia lo stato ma lo schermo non
  si ridisegna fino al tasto successivo; forse la stessa causa. Nel verify di ICH-338 (rcvt,
  Linux, anche su `master`): dopo un resize durante l'ErrorScreen il primo tasto non lo
  chiude, serve un secondo tasto;
- finding 1 della review di ICH-318: il `Timeout.timeout` di `run_app` conta anche il tempo
  in cui il processo è fermo con ctrl+z, quindi dopo `fg` una spec lunga può finire con
  `Timeout::Error`. Basta una nota accanto al timeout o nel README; ICH-321 ha fissato il
  `timeout:` senza toccare questo punto (low);
- review di ICH-320: un'eccezione che ridefinisce `message` non mostra l'ultimo frame nel
  messaggio di `run_app` (commento in `test_helper.rb`); `HeadlessRuntime` usa interni
  privati di Charming (`process_error_event`, `unbound_interrupt?`, `@error`): con una 0.x
  nuova va ricontrollata la spec dell'ErrorScreen in `test_helper_spec` (low);
- review di ICH-323: `type("one\r\ntwo")` manda due Invii, perché `"\r"` e `"\n"` sono
  ognuno un Invio. Un testo letto da un file CRLF dà una riga vuota in più (low);
- review di ICH-322: un nome che `keystroke` non conosce (`"pageup"` per `"page_up"`)
  costruisce ancora un tasto con quel nome, che il terminale non manda mai. Il README lo
  dichiara; un errore sui nomi sconosciuti chiuderebbe il caso (low);
- flake di `spec/integration/hangup_spec.rb:199` (stdin non terminale, lettura da
  `/dev/tty`): il 2026-11-20 è fallita 1 volta su 4 suite con `NO_COLOR=1` nella review
  della PR #10, poi 0 su 10 da sola. Stessa famiglia del flake qui sotto (low);
- flake di `spec/integration/hangup_spec.rb:209` (stdin su un altro terminale): il
  2026-11-18 è fallita una volta sulla suite completa con il seed 42241 (`gone_within?(2)` è
  false), poi 0 su 20 da sola e 0 su 6 con lo stesso seed. Nella review della PR #5 un
  fallimento singolo con `LANG=C` non ha l'esempio registrato. Il 2026-11-20, nel worktree
  di ICH-325, è fallita alla prima suite (seed 63364), poi 0 su 5 suite (2 con lo stesso
  seed) e 0 su 10 da sola. Il timeout di 2 s sotto carico o la race di ICH-534/ICH-535 sono
  le cause candidate (low);

- review di ICH-324: su Windows ctrl+alt+4 e ctrl+alt+5 arrivano come `:backslash` e
  `:square_close`, perché `CTRL_NAMES` (codici legacy di Unix) vale su ogni piattaforma.
  Un binding `key "ctrl+alt+4"` non scatta mai su Windows. C'era già prima della PR #11
  (low);
- Windows: percorsi solo Windows (resize, audio, AltGr di ICH-324: provato solo con l'evento
  simulato), perché manca un host Windows. Con la PR #26 di Charming la suite passa su Linux (1019 esempi, 0
  fallimenti, 2026-11-06);
- performance su log enormi: scroll orizzontale del Viewport (~40 ms a tasto su 70k righe);
  `BarChart#bars` costruisce un `Bar` per ogni dato a ogni draw (R1 della review di
  ICH-316: 19 ms a frame con 16_390 barre, 310 ms con 200_000), basterebbe la finestra
  visibile più il `max:` letto dai valori (low);
- un `RatatuiRuby::Widgets::BarChart` grezzo disegnato da una view, con migliaia di barre,
  va ancora in panic: la protezione andrebbe in `ClippedFrame#safe` (low);
- review di ICH-334: un componente Ratacharm (ha `#draw`, non è un widget di RatatuiRuby)
  messo nei `children` di un Block di RatatuiRuby viene saltato in silenzio da ratatui.
  C'era già prima della PR #18 (low);
- con `LANG=C` e un `TMPDIR` non ASCII la prova end-to-end di `generators_spec` solleva
  `ArgumentError`, anche su `master` (visto con ICH-330, low);
- ICH-383 (PR #14): la spec controlla i pane del layout generato e non fa un click, perché
  le righe della sidebar cambiano con ICH-385. Dopo ICH-385 un click sulla sidebar chiude il
  caso (low);
- app generate con `--database`: la suite controlla solo i file generati. Provata a mano
  il 2026-10-26 (gem in `vendor/bundle` dell'app): screen, modello, spec dell'app e avvio
  funzionano; corretti gli assign con il nome di un metodo che una libreria aggiunge a
  `Object` (`presence`, vedi [memory/bug.md](memory/bug.md), GEN-10).

## Cosa dice l'analisi dei 104 finding

L'analisi completa è in [REPORT_REVIEW.md](REPORT_REVIEW.md), sezione "Perché 104 finding".
In breve:

- 104 conta i sintomi, non i problemi gravi. Nell'uso normale solo 3 finding fanno uscire o
  bloccare l'app: ICH-314 (terminale chiuso), ICH-315 (uscita da Shell) e ICH-334 (Gauge
  annidato). 16 finding toccano l'utente nell'uso normale.
- 31 finding non sono difetti visibili oggi: 27 spec mancanti, 2 codici morti e 2 rischi
  futuri. Unendo i quasi duplicati, i difetti distinti sono 84. 87 finding hanno effort XS o
  S.
- 14 classi di causa coprono 95 finding. ratacharm traduce a mano lo stesso confine tra
  Charming e RatatuiRuby in 44 componenti. Le correzioni precedenti hanno chiuso casi, non
  classi: il testo non UTF-8 ha avuto tre ondate (ICH-199, ICH-212, ICH-228), e qui tornano
  altri 9 casi.
- La suite esegue il 99,84% delle righe, ma 27 mutazioni realistiche la passano: la spec che
  fallisce sul codice vecchio fissa il caso del bug, non il confine accanto.

Classi con un punto comune di correzione: una modifica in quel punto chiude più issue.

| Classe | Punto comune | Chiude | A parte |
|---|---|---|---|
| Validazione dei generatori | un validatore unico da `ModuleNameCheck` (`lib/ratacharm/generators.rb`), per ogni comando e argomento | ICH-326, ICH-327, ICH-328, ICH-329, ICH-330, ICH-332, ICH-381 | ICH-380, ICH-382 (pacchetto e messaggi della CLI) |
| `run_app` diverso dal percorso reale | Backend e Runtime di test in `lib/ratacharm/test_helper.rb:86` | ICH-317, ICH-318, ICH-319, ICH-320 | ICH-322, ICH-323 (riuso di `Backend#key_event`); ICH-321 (spec) |
| Nomi che collidono con i metodi | `read_over_object` (`lib/ratacharm/view.rb:70`) | ICH-359, ICH-360, ICH-361, ICH-362 | ICH-357, ICH-358 (prefisso sui metodi del mixin e sullo slot della palette) |
| Testo non UTF-8 | `Ansi.utf8` (`lib/ratacharm/ansi.rb:39`) | ICH-353, ICH-388, ICH-389 | ICH-348, ICH-349, ICH-350, ICH-351, ICH-354 (un punto per componente); ICH-352 (percorso d'errore) |
| Escape ANSI | parser SGR e altri escape in `lib/ratacharm/ansi.rb` | ICH-344, ICH-345, ICH-346, ICH-347 | ICH-348, ICH-355, ICH-407 (ogni componente passa da `Ansi.text`) |
| Modalità errore di Charming | percorso d'errore di `Charming::Runtime` in `lib/ratacharm/patches.rb` | ICH-338, ICH-352, ICH-377; sblocca ICH-387 | ICH-320 (backend di test); ICH-325 (gemspec); ICH-372, ICH-417 |
| Area disegnata ≠ area del mouse | un helper unico, dalla regola di `Component::NonNegativeArea` (`lib/ratacharm/component.rb:27`) | ICH-341, ICH-342, ICH-343 | ICH-369, ICH-370 (tendina aperta) |
| Numeri fuori dal dominio di ratatui | `ClippedFrame#safe` (`lib/ratacharm/renderer.rb`), già esteso ai figli dei contenitori (ICH-334); da estendere ad altri campi | ICH-316, ICH-334, ICH-335, ICH-337, ICH-584 | ICH-405 (Chart) |
| Offset di scroll delle liste | `List#rewind` (`lib/ratacharm/components/list.rb:145`) come helper unico | ICH-340, ICH-364 | ICH-398, ICH-399 (Viewport); ICH-339 (spec) |

## Come riprendere il lavoro

Ogni finding della revisione completa ha una issue nel progetto Linear Ratacharm. La gravità
è la priorità (critical = Urgent, high = High, medium = Medium, low = Low). L'effort è la
stima in taglie (XS…XL). L'ordine è il numero nel titolo (`[001]`…`[104]`) e la fase è la
milestone (F1…F9). I numeri ICH seguono l'ordine: ICH-314 è la prima issue, ICH-417
l'ultima. Le relazioni "blocks" di Linear indicano le dipendenze. Ogni issue rimanda alla sua
riga RC- di [memory/bug.md](memory/bug.md) e alla sua sezione di
[REPORT_REVIEW.md](REPORT_REVIEW.md), con scenario, prova e correzione proposta.

1. Leggi questo file e [memory/indice.md](memory/indice.md), poi l'issue in Linear e la sua
   sezione in `REPORT_REVIEW.md`. Porta `master` in pari con
   `git pull --ff-only origin master`. Poi fai il recall in Hindsight con
   `mcp__hindsight__recall` sul componente e sulla classe dell'issue (`budget: "high"`, tag
   `repo:ratacharm`): cause radice e decisioni delle issue vicine. Il recall automatico è
   spento. Se il server non risponde, prosegui e dillo in una riga.
2. Prendi la prima issue aperta nell'ordine del titolo. Controlla che le issue che la
   bloccano siano già in `master`. Guarda nella tabella sopra se l'issue sta in una classe
   con un punto comune.
3. Crea branch e worktree da `origin/master` con
   `/trinity:workflow:1_create-worktree master ICH-<numero> <modello>` (branch
   `bug/ICH-<numero>-<modello>`). Il comando ricava il prefisso dalla label: `Bug` → `bug`,
   `Improvement` e `Refactor` → `improvments`; con `Documentation` o `Performance` chiede il
   prefisso. Metti più issue nello stesso branch ("Nella stessa PR" nella descrizione) solo
   se hanno la stessa label. In quel caso passa tutte le issue già a `1_create-worktree`
   (`master ICH-326 ICH-327 opus` → `bug/ICH-326-327-opus`): i comandi successivi cercano il
   branch dal nome ricavato dalle issue, e con `bug/ICH-326-opus` non lo trovano.
4. Nel worktree (`/trinity:workflow:2_work-issue`) scrivi prima una spec che fallisce sul
   codice vecchio per il motivo giusto. Per le issue di sola spec, la spec deve fallire sul
   mutante descritto nell'issue. Se sul codice vecchio la spec manda ratatui in panic (un
   fatal che ferma tutto rspec), disegna in un processo figlio con timeout, come
   `renderer_spec` e `bar_chart_spec`. Se il draw non torna (ICH-335), controlla prima il
   widget su un frame finto e solo dopo `screen_text`.
5. Applica la correzione più piccola che soddisfa i criteri di accettazione. Se l'issue sta
   in una classe con un punto comune, correggi in quel punto. Nello stesso branch puoi
   chiudere anche le issue della classe che la stessa modifica corregge, se hanno la stessa
   label, anche quando vengono più avanti nell'ordine.
6. Prova anche il confine accanto al bug: una mutazione realistica della correzione deve far
   fallire almeno una spec. È la lezione dei 27 finding di sole spec.
7. Esegui la suite nelle tre configurazioni (normale, `NO_COLOR=1`, `LANG=C LC_ALL=C`) e
   `bundle exec standardrb`: tutto verde.
8. Apri la PR verso `master` con `Fixes ICH-<numero>` e i conteggi delle tre suite. Il merge
   lo fa l'utente. Lingua: il progetto Linear Ratacharm ha la label `lang:en`, quindi
   messaggi di commit, titolo e descrizione della PR vanno in inglese (dal passo 4 in poi).
   Il testo delle issue resta in italiano, come le issue esistenti, e così `handoff.md` e
   `memory/`.
9. Aggiorna la riga RC- in `memory/bug.md` (stato, PR) e lo stato in Linear. Dopo il merge,
   senza aspettare che l'utente lo chieda, fai il retain in Hindsight con
   `mcp__hindsight__retain`, tag `claude-code` e `repo:ratacharm`: causa radice, correzione
   (file e metodo), decisioni, approcci scartati e trappole delle spec, con l'OS su cui li hai
   osservati. Il retain automatico è spento: senza questo passo il lavoro dell'issue non
   arriva in memoria. Se il server non risponde, dillo in una riga. Poi rimuovi il worktree
   con `/trinity:workflow:5_remove-worktree`. A fine fase aggiorna questo file.
10. Quando una classe resta senza issue aperte, valuta una spec di contratto che la provi su
    tutti i componenti, come `spec/components/contract_spec.rb` per le aree vuote. Finora è
    l'unico mezzo che ha fermato una classe intera.

### Ordine di lavoro

| Fase | Issue | Obiettivo |
|---|---|---|
| F1 — Critical, high e harness di test | ICH-314…ICH-324 (11) | L'app esce e salva la sessione quando il terminale si chiude, i quattro high sono chiusi, e `run_app`, `key_event` e `type` si comportano come il terminale vero: ogni correzione successiva parte da una spec rossa affidabile. |
| F2 — Generatori, CLI e gemspec | ICH-325…ICH-332 (8) | I generatori rifiutano ACTION e nomi che scrivono fuori dall'app o producono codice che non carica; il gemspec accetta solo charming 0.4.x finché ratacharm usa interni privati di Charming. |
| F3 — Panic e aree visibili | ICH-333…ICH-343 (11) | Niente panic, RangeError o draw senza fine con valori estremi. Componenti e bersagli del mouse usano l'area davvero disegnata, anche dopo un resize durante l'ErrorScreen. |
| F4 — Testo ANSI e UTF-8 | ICH-344…ICH-355 (12) | Ansi riconosce gli SGR truecolor incompleti, il colore della sottolineatura e gli escape non CSI; `Ansi.utf8` converte anche ISO-8859-1, Windows-1252 e Shift_JIS. |
| F5 — Controller, focus e input | ICH-356…ICH-371 (16) | Slot e assign con qualsiasi nome non rompono draw, View e palette di Shell. Select, Autocomplete, TextInput e Toast scelgono, scorrono e restituiscono il focus come documentato. |
| F6 — Terminale reale e runtime | ICH-372…ICH-379 (8) | Sul terminale vero la shell torna normale se l'avvio fallisce, il mouse riporta solo i movimenti richiesti e lo schermo si ridisegna dopo resize e SIGCONT. |
| F7 — Generatori ed esempi: difetti low | ICH-380…ICH-387 (8) | L'app generata parte anche installata come gem, i generatori scrivono solo nella radice di un'app, ed esempi e layout generato fanno ciò che promette il README. |
| F8 — Componenti: difetti low | ICH-388…ICH-409 (22) | I componenti non sollevano su testo che non è una String o su `nodes: nil`, e trattano stili, tab, escape e numeri come dicono la loro documentazione e Charming. |
| F9 — Spec mancanti e rischi futuri | ICH-410…ICH-417 (8) | Le spec fermano le mutazioni che oggi passano in Table, Tabs, MultiSelectList, Calendar, Image e Scrollbar; `Result.changed` resta sicuro con un futuro `on_change` di Charming. |

### Issue già aperte dentro l'ordine

- ICH-209: in F2, tra ICH-330 e ICH-331: stesso controllo dei nomi di `screen_generator.rb`.
- ICH-202: in F5, dopo ICH-370: stesso `handle_mouse` di Select e Autocomplete.
- ICH-211: in F6, dopo ICH-377: patch su Charming in `patches.rb`, dopo i prepend su Runtime
  di ICH-338 e ICH-372.
- ICH-210: in F7, in fondo alla fase: stessi esempi di ICH-386 e ICH-387.
- ICH-207: in F8, dopo ICH-391: il flatten nuovo tiene `Array(nodes)` e il caso
  `children: []` di ICH-390.
- ICH-208: in F8, dopo ICH-401: stessa misura delle righe del Viewport, protetta da ICH-400.
- ICH-201: in F8, dopo ICH-406: stessa `chart.rb`; la soglia dei limiti estremi c'è già da
  ICH-335.
- ICH-205: in F8, dopo ICH-408: stesso Block con figlio View.
- ICH-204: in F8, in fondo alla fase: usa l'`Ansi.text` di ICH-345 e ICH-347, la scelta di
  ICH-407 sugli SGR e il Toast di ICH-409.
- ICH-200 e poi ICH-206: in F9, dopo ICH-410 e ICH-411, le cui spec fissano colonne e
  ordinamento della Table.
- ICH-203: in F9, dopo ICH-412 (e dopo ICH-393 e ICH-409, che toccano Select e i tab).

### Vincoli sull'ordine

- `run_app`: ICH-314 crea il backend di test che legge la coda di `inject_test_event`.
  ICH-317 e ICH-318 estendono la stessa sottoclasse; ICH-319 e ICH-320 condividono una sola
  sottoclasse di Runtime. ICH-322 riusa la normalizzazione di `Backend#key_event`, così
  ICH-324 (AltGr) la cambia in un punto solo.
- ICH-324 (AltGr, solo Windows) non blocca nulla: si chiude con l'evento simulato. La prova su
  Windows resta tra i controlli non fatti.
- ICH-325 limita il gemspec a charming 0.4.x. Il vincolo si alza solo dopo la suite sulla
  nuova minor e dopo ICH-417. Il checkout Windows della PR #26 di Charming resta 0.4.x.
- ICH-318, ICH-376 e ICH-387 hanno solo la prova dell'agente: riproducile prima di
  correggerle. Se non si riproducono, chiudile senza fermare la fase.
- Una spec che copre codice già corretto viene subito prima della correzione che tocca quel
  codice. Fa eccezione ICH-321, che fissa la nuova uscita di `run_app` e segue ICH-320.
- ICH-364 e ICH-369 vengono prima di ICH-370; ICH-373 e ICH-375 prima di ICH-376.
- Su `ansi.rb`, `select.rb` e `text_input.rb` lavora una PR alla volta.

## Comandi

```sh
bundle install
bundle exec rspec
NO_COLOR=1 bundle exec rspec
LANG=C LC_ALL=C bundle exec rspec
bundle exec standardrb
COVERAGE=1 bundle exec rspec
```
