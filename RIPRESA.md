# RIPRESA — stato del lavoro su ratacharm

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

- [x] Esplorazione di ratacharm, charming (`main` 0.4.0) e RatatuiRuby (1.5.2)
- [x] `RIPRESA.md` e `memory/`
- [x] Fondamenta: Backend (tasti, mouse, resize), patch charming, focus ring, ANSI → ratatui,
      temi, `ClippedFrame`, bersagli mouse degli overlay, `Ratacharm::TestHelper`
- [x] Generatori e CLI: `new`, `generate screen|component|view|controller`, delega a
      Charming di `model`, `migration`, `console`, `db:*`
- [x] Audit (workflow `ratacharm-audit`): input, navigazione, integrazione, copertura
      RatatuiRuby e Charming, generatori/esempi/documenti; ogni finding verificato
- [x] Componenti di input corretti (workflow `ratacharm-fix-input-components`)
- [x] Nuovi componenti, batch 1 e batch 2: 30 componenti, tutti caricati da `lib/ratacharm.rb`
- [x] Finding di integrazione (INT-xx) e di runtime: `coalesce_input`, sospensione
      (SIGTSTP/SIGCONT), errori di disegno al primo frame, focus ring esplicito, pane con
      nomi di metodi Kernel, assign con nomi Kernel, ctrl+\ e ctrl+], resize su Windows
- [x] Contratto dei componenti (`spec/components/contract_spec.rb`): Tab stop e disegno su
      aree vuote, negative o fuori schermo
- [x] CLI che si chiama ratacharm negli errori, `LICENSE.txt`, `Gemfile` con fallback,
      esempi hello/textarea/animation/audio/image
- [x] DSL `layout` di Charming: `Ratacharm::Layout` (decisione 8), esempio `shell` convertito
- [x] Esempi widgets/tree/sidebar_animation (EX-02, EX-03, EX-06, EX-07)
- [x] Fix di navigazione (workflow `ratacharm-nav-fixes`): fix e review di tutti i gruppi;
      esito in [memory/bug.md](memory/bug.md), sezione "Navigazione"
- [x] Viewport con colori ANSI e contenuto con `render` (parità Charming), nella copia di
      lavoro con 3 spec (mutazioni in `scratchpad/probe/vp-mutate.rb`); riga del README fatta
- [x] Review avversaria finale (`wf_59de3e43-9b0`): 71 finding, 70 confermati, in
      `scratchpad/fix/final-review.json`
- [x] Esempio galleria con tutti i 44 componenti (`examples/gallery`, temi con ctrl+t)
- [x] `ratacharm generate layout`, patch del tasto "+" (KEY-5), MultiSelectList su List,
      selezione con `:selected` del tema in Table/Tabs/Tree
- [x] README riscritto nel repo (catalogo dei 44 componenti, esempi, CLI, limiti)
- [x] Fix dei finding della review finale (workflow `ratacharm-final-fixes`, 5 gruppi con
      fix e review) e 4 fix miei dopo il workflow; esito in [memory/bug.md](memory/bug.md),
      sezione "Review finale"
- [x] Merge della copia di lavoro nel repo (2026-10-25): suite 981 esempi, 0 fallimenti
      (anche con `NO_COLOR=1` e con `LANG=C LC_ALL=C`), standardrb pulito; commit
- [x] Review avversaria della fase di fix (revisore + verificatore): 5 finding, tutti
      corretti; suite 986 esempi, 0 fallimenti (anche con `NO_COLOR=1` e con
      `LANG=C LC_ALL=C`); esito in [memory/bug.md](memory/bug.md), sezione "Review della
      fase di fix"
- [x] Testo letto in locale C o come byte in TextInput, Spinner, Gauge/LineGauge/Progressbar,
      Stopwatch e Timer (2026-10-26): suite 991 esempi, 0 fallimenti nelle tre configurazioni
- [x] App `--database` provata a mano e GEN-10 corretto (2026-10-26): la View legge gli
      assign sopra i metodi che le librerie aggiungono a `Object`; suite 993 esempi,
      0 fallimenti nelle tre configurazioni
- [x] Testo letto in locale C o come byte nei 16 componenti rimasti, UTF-16 in `Ansi.text` e
      Viewport, matcher `render_text`/`render_match` (ICH-199, 2026-10-26): suite 1012 esempi,
      0 fallimenti nelle tre configurazioni; esito in [memory/bug.md](memory/bug.md), sezione
      "Review della fase di fix"
- [x] Testo letto in locale C o come byte in Sidebar, Form (anche Form::Multiselect),
      ActivityIndicator, BarChart, Chart e Form::Multiselect di Charming dentro Embed (ICH-212,
      2026-10-26): suite 1019 esempi, 0 fallimenti nelle tre configurazioni; esito in
      [memory/bug.md](memory/bug.md), sezione "Review della fase di fix"
- [x] Ruby 4.0.7 di mise (2026-11-06): `bundle install`, permesso di esecuzione di
      `exe/ratacharm` ripristinato, test del Gemfile generato reso indipendente dal checkout
      di charming (su questo host charming 0.4.0 arriva da rubygems): suite 1019 esempi,
      0 fallimenti nelle tre configurazioni
- [x] Checkout di charming ripristinato in `/Dati/Sviluppo/Vendor/charming` (`main`
      upstream, `08b97c8`) e `Gemfile` che cerca anche `../../../Vendor/charming` per la
      nuova posizione del progetto (2026-11-06): suite 1019 esempi, 0 fallimenti nelle tre
      configurazioni; dettagli in [memory/ambiente.md](memory/ambiente.md)
- [x] Revisione completa (workflow `ratacharm-full-review`, 2026-11-06): 10 agenti sul codice
      e 3 revisioni avversarie (terminale reale in PTY, dipendenze con la PR #26 di Charming,
      input ostile). 104 finding aperti: 1 critical, 4 high, 38 medium, 61 low; elenco in
      [memory/bug.md](memory/bug.md), sezione "Revisione completa"
- [x] Issue Linear per i 104 finding (2026-11-07): ICH-314…ICH-417 nel progetto Ratacharm,
      con gravità, effort, ordine e fase (milestone F1…F9); `REPORT.md` spostato nella radice
      del repo
- [x] PR #3 (ICH-228) unita il 2026-11-07 (`ac2b7a6`), ICH-228 chiusa in Linear: sul nuovo
      `master` la suite ha 1020 esempi, 0 fallimenti nelle tre configurazioni, e standardrb è
      pulito

## Stato del codice

Il codice sta tutto nel repo: la copia di lavoro nello scratchpad della sessione `b5d4f5ed`
non serve più. `spec/components/widgets_spec.rb` è stato diviso in una spec per componente.
I limiti accettati sono in [memory/bug.md](memory/bug.md) (sezioni "Limiti accettati") e nel
README ("Known limits"). Restano aperti i 104 finding della revisione completa: vedi "Come
riprendere il lavoro".

## Prossimo passo

Correggere le issue ICH-314…ICH-417 nell'ordine della sezione "Come riprendere il lavoro".
La prima è ICH-314 (RC-ENV-1, critical, effort L): nessuna issue la blocca. Controlli ancora
non fatti, candidati a issue nel progetto Linear Ratacharm:

- Windows: percorsi solo Windows (resize, audio, AltGr: vedi ICH-324), perché manca un
  host Windows. Con la PR #26 di Charming la suite passa su Linux (1019 esempi, 0
  fallimenti, 2026-11-06);
- performance su log enormi: scroll orizzontale del Viewport (~40 ms a tasto su 70k righe);
- app generate con `--database`: la suite controlla solo i file generati. Provata a mano
  il 2026-10-26 (gem in `vendor/bundle` dell'app): screen, modello, spec dell'app e avvio
  funzionano; corretti gli assign con il nome di un metodo che una libreria aggiunge a
  `Object` (`presence`, vedi [memory/bug.md](memory/bug.md), GEN-10).

## Come riprendere il lavoro

Ogni finding della revisione completa ha una issue nel progetto Linear Ratacharm. La gravità
è la priorità (critical = Urgent, high = High, medium = Medium, low = Low). L'effort è la
stima in taglie (XS…XL). L'ordine è il numero nel titolo (`[001]`…`[104]`) e la fase è la
milestone (F1…F9). I numeri ICH seguono l'ordine: ICH-314 è la prima issue, ICH-417
l'ultima. Le relazioni "blocks" di Linear indicano le dipendenze. Ogni issue rimanda alla sua
riga RC- di [memory/bug.md](memory/bug.md) e alla sua sezione di [REPORT.md](REPORT.md), con
scenario, prova e correzione proposta.

1. Leggi questo file e [memory/indice.md](memory/indice.md), poi l'issue in Linear e la sua
   sezione in `REPORT.md`. Porta `master` in pari con `git pull --ff-only origin master`.
2. Prendi la prima issue aperta nell'ordine del titolo. Controlla che le issue che la
   bloccano siano già in `master`.
3. Crea branch e worktree da `origin/master` con
   `/trinity:workflow:1_create-worktree master ICH-<numero> <modello>` (branch
   `bug/ICH-<numero>-<modello>`). Il comando ricava il prefisso dalla label: `Bug` → `bug`,
   `Improvement` e `Refactor` → `improvments`; con `Documentation` o `Performance` chiede il
   prefisso. Metti più issue nello stesso branch ("Nella stessa PR" nella descrizione) solo
   se hanno la stessa label.
4. Nel worktree (`/trinity:workflow:2_work-issue`) scrivi prima una spec che fallisce sul
   codice vecchio per il motivo giusto. Per le issue di sola spec, la spec deve fallire sul
   mutante descritto nell'issue. Sul codice vecchio le spec di ICH-316 (RC-VIS-1) e ICH-334
   (RC-CORE-2) mandano ratatui in panic e fermano tutto rspec, e il draw di ICH-335
   (RC-HOS-1) non torna: usa un sottoprocesso con timeout.
5. Applica la correzione più piccola che soddisfa i criteri di accettazione. Se la causa è
   comune a un gruppo di issue, correggila nel codice condiviso.
6. Esegui la suite nelle tre configurazioni (normale, `NO_COLOR=1`, `LANG=C LC_ALL=C`) e
   `bundle exec standardrb`: tutto verde.
7. Apri la PR verso `master` con `Fixes ICH-<numero>` e i conteggi delle tre suite. Il merge
   lo fa l'utente.
8. Aggiorna la riga RC- in `memory/bug.md` (stato, PR) e lo stato in Linear. Dopo il merge
   rimuovi il worktree con `/trinity:workflow:5_remove-worktree`. A fine fase aggiorna
   questo file.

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
COVERAGE=1 bundle exec rspec
```
