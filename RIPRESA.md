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
      con gravità, effort, ordine e fase (milestone F1…F9); report completo in
      [REPORT_REVIEW.md](REPORT_REVIEW.md) nella radice del repo
- [x] PR #3 (ICH-228) unita il 2026-11-07 (`ac2b7a6`), ICH-228 chiusa in Linear: sul nuovo
      `master` la suite ha 1020 esempi, 0 fallimenti nelle tre configurazioni, e standardrb è
      pulito
- [x] Analisi del perché dei 104 finding (workflow `ratacharm-findings-why`, 2026-11-07):
      sezione "Perché 104 finding" di [REPORT_REVIEW.md](REPORT_REVIEW.md), sintesi in "Cosa
      dice l'analisi dei 104 finding"
- [x] Checkout spostati (2026-11-17): il `Gemfile` cerca charming anche in
      `../../Fork/20261023_charming`; RatatuiRuby di riferimento in
      `/Dati/Sviluppo/Progetti/Vendor/20261023_RatatuiRuby`. Suite 1020 esempi, 0 fallimenti
      nelle tre configurazioni; dettagli in [memory/ambiente.md](memory/ambiente.md)
- [x] ICH-314 (RC-ENV-1, terminale chiuso), PR #4 unita il 2026-11-18 (`0fcdc37`): `Backend#poll`
      aspetta in Ruby sul tty, `run_app` usa `TestHelper::HeadlessBackend`, prove su PTY in
      `spec/integration/hangup_spec.rb`. La review indipendente (Sonnet) ha trovato F1-F5:
      F1 (busy-loop con oltre 1 KB di input arretrato), F2 (spec POSIX su Windows) e F3
      (`Ratacharm.run` sul terminale di test) corretti nella stessa PR; F4 (Resize doppio)
      e F5 (segnalazione upstream: ICH-534 e ICH-535) aperti. Sul nuovo `master` la suite
      ha 1039 esempi, 0 fallimenti nelle tre configurazioni, e standardrb è pulito; dettagli
      in [memory/ratatui-ruby.md](memory/ratatui-ruby.md)
- [x] ICH-315 (RC-MVC-1, uscita da Shell), PR #5 unita il 2026-11-18 (`51d9415`): `Shell#screen_exited` chiude
      la palette solo se il focus esiste già, quindi l'uscita non costruisce gli slot. Due spec
      in `spec/shell_spec.rb` (uscita con q dall'ErrorScreen, guardia che naviga prima del
      draw) contano le costruzioni dello slot e fermano anche i mutanti `if focus` e
      `rescue nil` (F1 della review con Sonnet). Sul nuovo `master` la suite ha 1041 esempi,
      0 fallimenti nelle tre configurazioni, e standardrb è pulito
- [x] ICH-316 (RC-VIS-1, panic di BarChart con migliaia di barre), PR #6 unita il 2026-11-19
      (`4eb54fb`): `BarChart#draw` passa a ratatui solo le barre che entrano
      (`first(fitting)`), quindi la somma u16 delle larghezze non va più in overflow. Una spec
      disegna in un processo figlio (`Open3`, timeout 30 s) i casi che sul codice vecchio vanno
      in panic: offset 0 e 1 con 16_390 barre, 1873 barre larghe, 32_770 barre orizzontali.
      La review con Sonnet ha trovato che il passo con 35 pressioni non va in overflow (16_374
      barre), quindi la spec ora prova anche l'offset 1 e le barre orizzontali. Sul nuovo
      `master` la suite ha 1043 esempi, 0 fallimenti nelle tre configurazioni, e standardrb è
      pulito
- [x] ICH-317 (RC-MVC-2, sequenze OSC di `run_app` sul terminale vero), PR #7 unita il
      2026-11-19 (`66b596c`): `HeadlessBackend#write_escape` registra le sequenze come il
      `MemoryBackend` di Charming, e `run_app` restituisce `TestHelper::Frames` (un Array con
      `escapes`, nell'ordine di emissione). `Ratacharm::Backend` scrive ancora su stdout. Due
      spec: un tasto con `copy`, `notify`, `set_title` e `bell`, e l'esempio image con
      `FORCE_KITTY=1`; fermano 4 mutanti (anche `super`, ordine invertito). Sul nuovo `master`
      la suite ha 1045 esempi, 0 fallimenti nelle tre configurazioni, e standardrb è pulito
- [x] ICH-318 (RC-ENV-4, ctrl+z durante `run_app`) e ICH-319 (RC-MVC-12, memoria di ogni
      `run_app`), PR #8 unita il 2026-11-19 (`0a97bc1`). ICH-318 riprodotto prima su PTY:
      SIGTSTP e SIGCONT aprivano lo schermo alternato e `run_app` sollevava «Terminal is not
      initialized as TestBackend». `HeadlessBackend` toglie `suspend` e `resume`, quindi il
      Runtime non installa i trap TSTP e CONT; `run_app` usa `TestHelper::HeadlessRuntime`,
      con `install_exit_hook` vuoto (Runtime vivi dopo 50 `run_app`: da 50 a 0). Due spec:
      `Signal.trap` spiato e 20 `run_app` con `GC.start`. La review con Sonnet ha confermato
      un solo finding LOW, non corretto: il `Timeout.timeout` di `run_app` conta anche il
      tempo di ctrl+z. Sul nuovo `master` la suite ha 1047 esempi, 0 fallimenti nelle tre
      configurazioni, e standardrb è pulito
- [x] ICH-320 (RC-DEP-3, `run_app` sull'ErrorScreen) e ICH-321 (RC-MVC-13, spec del
      `timeout:`), PR #9 unita il 2026-11-20 (`4bea589`). In `run_app` ogni ctrl+c non
      associato sull'ErrorScreen ferma il run: `HeadlessRuntime#process_error_event` tiene
      l'errore in `failure`, e `run_app` lo solleva con `Exception#exception` (stessa classe
      e backtrace, l'ultimo frame nel messaggio). Un `q` sull'ErrorScreen restituisce ancora
      i frame; un'app che associa ctrl+c finisce con `Timeout::Error`. Il `rescue
      Timeout::Error` di `gallery_spec` non serve più. Due review con Sonnet: la prima ha
      portato a riconoscere il ctrl+c finale dalla posizione nella coda, la seconda ha
      mostrato che quel conteggio si confonde con `coalesce_input` e con gli eventi che il
      Backend scarta; l'utente ha scelto la forma semplice. Sul nuovo `master` la suite ha
      1049 esempi, 0 fallimenti nelle tre configurazioni, e standardrb è pulito
- [x] ICH-322 (RC-DEP-4, `key_event` e `press` come il Backend) e ICH-323 (RC-MVC-11, `type`
      con Invio e Tab), PR #10 unita il 2026-11-20 (`8f78d32`). L'utente ha scelto una sola PR
      sul branch `improvments`, anche se le label sono diverse. `key_event` costruisce
      l'`Event::Key` di `keystroke` e lo passa a `Backend#key_event`: la normalizzazione sta in
      un punto solo, pronto per ICH-324. `"\n"`, `"\r"` e `"\t"` stanno in `CODES`, quindi
      `type`, `keystroke` e `key_event` mandano Invio e Tab. Spec di parità su 18 tasti (la
      review ha provato 1290 combinazioni senza differenze), TextInput a fuoco con
      `key "space"`, TextArea con `type("one\ntwo")`. Due review: la prima ha portato la mappa
      unica in `CODES`, `clear_events` nella spec di parità e il limite nel README sui nomi
      che `keystroke` non conosce. Sul nuovo `master` la suite ha 1052 esempi, 0 fallimenti
      nelle tre configurazioni, e standardrb è pulito
- [x] ICH-324 (RC-CORE-1, AltGr su Windows), PR #11 unita il 2026-11-20 (`8044b50`): chiude
      la fase F1. Su Windows `Backend#key_event` toglie ctrl e alt da un tasto ctrl+alt con
      un carattere visibile che non è una lettera o una cifra ASCII (`altgr_char?`), quindi
      `@ # [ ] { } €` arrivano come testo. crossterm manda lo stesso evento per AltGr e per un
      vero ctrl+alt (`get_char_for_key` in `parse.rs`): ctrl+alt+virgola su Windows scrive una
      virgola. Le cifre restano chord per scelta dell'utente, presa due volte (la seconda dopo
      il caso del layout lituano, che scrive le cifre con AltGr e così non le digita); il README
      lo dichiara in "Known limits". Spec con `Gem.win_platform?` simulato e una `run_app` con
      TextInput («me@x.it»); 7 mutanti fermati. La review (Opus, verify con Sonnet) ha portato
      le spec di `]` e `\`, la riga del README e la spec Windows su `1` invece di `4`; lo
      spazio indivisibile con AltGr è ICH-553 (low). Sul nuovo `master` la suite ha 1056
      esempi, 0 fallimenti nelle tre configurazioni, e standardrb è pulito
- [x] ICH-325 (RC-GEN-8, gemspec limitato a charming 0.4.x), PR #12 unita il 2026-11-20
      (`b38bbf4`): apre la fase F2. Il gemspec dichiara `charming ~> 0.4.0` e il README dice
      «0.4.x». Una spec in `spec/ratacharm_spec.rb` carica il gemspec con
      `Gem::Specification.load`: il vincolo accetta 0.4.0 e 0.4.9 e rifiuta 0.3.9 e 0.5.0; 4
      mutanti fermati (`~> 0.4`, `= 0.4.0`, `>= 0.4.0`, `< 0.5`). Il vincolo si alza solo dopo
      la suite sulla nuova minor e dopo ICH-417. La review con Sonnet non ha trovato finding.
      La suite ha 1057 esempi, 0 fallimenti nelle tre configurazioni, sia con il fork locale di
      charming (nuovo `master`) sia con charming 0.4.0 di rubygems (worktree), e standardrb è
      pulito
- [x] ICH-326 (RC-GEN-1, ACTION con `../`) e ICH-327 (RC-GEN-2, ACTION che danno Ruby non
      valido), PR #13 unita il 2026-11-20 (`774e484`): stessa label `Bug`, stessa correzione.
      `ActionNameCheck` (`lib/ratacharm/generators.rb`), incluso solo da `ViewGenerator` e
      `ControllerGenerator`, rifiuta in `initialize` ogni ACTION fuori da
      `Charming::Generators::Name::VALID_NAME`, con «Invalid action: …» ed exit 1, prima di
      ogni scrittura. Non sta in `ModuleNameCheck`, che vale anche per screen e, con ICH-330,
      per i modelli. 3 mutanti fermati (solo `..` e `/`, solo la prima ACTION, controller senza
      controllo). La review con Sonnet non ha trovato finding e ha fermato altri 5 mutanti; il
      suo rischio residuo è ICH-563 (low: `generate controller settings initialize` esce con
      0 e il controller generato solleva `ArgumentError` alla costruzione). La suite ha 1059
      esempi, 0 fallimenti nelle tre configurazioni, sia con il fork locale di charming (nuovo
      `master`) sia con charming 0.4.0 di rubygems (worktree), e standardrb è pulito
- [x] ICH-328 (RC-GEN-11), ICH-331 (RC-GEN-15), ICH-383 (RC-GEN-9) e ICH-384 (RC-GEN-12),
      PR #14 unita il 2026-11-20 (`c5205e4`): stessa label `Improvement`, sola spec, nessuna
      modifica a `lib/`. `generators_spec` rifiuta `generate screen panes`; l'app generata
      della prova end-to-end controlla che `Layouts::ApplicationLayout#panes` dia
      `[:sidebar, :counter]`, con `:counter` nel rettangolo di `content_area` (il conteggio
      passa a «15 examples»); `cli_spec` prova `new demo` due volte, senza e con `--force`, e
      si aspetta il binding ctrl+t con `scope: :global`. Per ICH-383 la spec controlla i pane
      e non fa un click: il criterio lo ammette, e le righe della sidebar cambiano con ICH-385.
      4 mutanti delle issue fermati. La review con Sonnet ha trovato 2 finding low, corretti
      nella PR: i mutanti che non spostano il pane dello screen in `content_area` o tolgono
      solo `scope: :global` passavano. La suite ha 1060 esempi, 0 fallimenti nelle tre
      configurazioni, sia con il fork locale di charming sia con charming 0.4.0 di rubygems
      (worktree), e standardrb è pulito
- [x] ICH-329 (RC-GEN-3) e ICH-330 (RC-GEN-5), PR #15 unita il 2026-11-20 (`0638fba`):
      `ModuleNameCheck` rifiuta un nome se un file in `lib/APP/` o in `app/*/` dà la stessa
      costante con l'inflessione del loader (`Zeitwerk::Inflector`, `version` → `VERSION`),
      anche un namespace esplicito; `generate model` passa da
      `Ratacharm::Generators::ModelGenerator`, che rifiuta anche le directory
      `app/views/*/` e i controller `NOME_controller.rb`, ma non il proprio file con
      `--force` (salvo `application_record`). `active_record` è rifiutato come `file`. Il
      review-fix loop (3 round, Fable e GPT) ha corretto 11 finding; restano ICH-574 e
      ICH-575 (medium). La suite ha 1066 esempi, 0 fallimenti nelle tre configurazioni, sia
      con il fork locale di charming sia con charming 0.4.0 di rubygems (worktree), e
      standardrb è pulito. Con `LANG=C` e un `TMPDIR` non ASCII la prova end-to-end di
      `generators_spec` solleva `ArgumentError`, anche su `master` (candidato a issue, low)
- [x] ICH-332 (RC-GEN-4), PR #16 unita il 2026-11-21 (`01204c6`): `ratacharm new` rifiuta,
      anche con `--force`, i nomi che sono una gem dell'app (`APP_GEMS`), una costante
      top-level o di `ModuleNameCheck::HIDDEN`, un file trovato da `require` nel load path o
      una gem tolta dalla stdlib (`Gem::BUNDLED_GEMS::SINCE`). `yaml` e `socket` sono
      rifiutati per scelta. La review Sonnet ha trovato 2 finding (`activesupport` e
      `activemodel`; `active_record` e `csv` senza Bundler), corretti nella PR. La suite ha
      1070 esempi, 0 fallimenti nelle tre configurazioni, e standardrb è pulito. La fase F2
      è chiusa
- [x] ICH-333 (RC-CORE-10), PR #17 unita il 2026-11-21 (`11be268`): tre esempi in
      `renderer_spec` fermano le tre mutazioni (frame grezzo ai body con solo draw e ai
      componenti, altezza negativa in `clip`). Solo spec, nessun cambio in `lib`. La review
      Sonnet non ha trovato finding. La suite ha 1073 esempi, 0 fallimenti nelle tre
      configurazioni, e standardrb è pulito
- [x] ICH-334 (RC-CORE-2), PR #18 unita il 2026-11-21 (`525bd95`): `ClippedFrame#safe` scende
      nei figli dei quattro contenitori che ratatui_ruby 1.5.2 disegna da sé (`Block#children`,
      `Layout#children`, `Overlay#layers`, `Center#child`, mappa `CONTAINERS`) e li ricostruisce
      con `with`, quindi un Gauge o un LineGauge annidato con ratio fuori da 0..1 o NaN non manda
      più ratatui in panic. La spec disegna in un processo figlio (sul codice vecchio exit 1 al
      primo caso) e legge l'output come UTF-8, altrimenti con `LANG=C` la pipe è US-ASCII. 6
      mutanti fermati. La review Sonnet non ha trovato finding; rischio fuori scope: un
      componente Ratacharm nei `children` di un Block di RatatuiRuby viene saltato in silenzio
      da ratatui (c'era già prima). La suite ha 1075 esempi, 0 fallimenti nelle tre
      configurazioni, e standardrb è pulito

## Stato del codice

Il codice sta tutto nel repo: la copia di lavoro nello scratchpad della sessione `b5d4f5ed`
non serve più. `spec/components/widgets_spec.rb` è stato diviso in una spec per componente.
I limiti accettati sono in [memory/bug.md](memory/bug.md) (sezioni "Limiti accettati") e nel
README ("Known limits"). Restano aperti i 104 finding della revisione completa: vedi "Come
riprendere il lavoro".

## Prossimo passo

Correggere le issue ICH-335…ICH-417 nell'ordine della sezione "Come riprendere il lavoro".
La fase F2 è chiusa: ICH-325…ICH-332 sono chiuse (ICH-383 e ICH-384, della fase F7, sono
chiuse con la PR #14). Nella fase F3 ICH-333 (PR #17) e ICH-334 (PR #18) sono chiuse. La
prossima è ICH-335 (RC-HOS-1, medium, label `Bug`): un Canvas con limiti enormi o non
finiti (`[0, 5e306]`, NaN, Infinity) fa girare il Painter di ratatui senza fine, e l'app
ignora TERM e INT. La guardia usa la soglia 1e300 di Chart (CD-04). Sul codice vecchio il
draw non torna: la spec controlla prima un frame finto, poi `screen_text` (passo 4). Branch
da `/trinity:workflow:1_create-worktree master ICH-335 opus` (prefisso `bug`). Nella
classe "Validazione dei generatori" restano ICH-381 (label `Bug`) e, dalla PR #15, ICH-574
(un namespace esplicito è rifiutato da screen, view e controller) e ICH-575 (screen e
controller non confrontano `NOMEState` e `NOMEController` con i file dell'app), entrambe
medium. Usa
i comandi `/trinity:workflow:1_create-worktree`,
`2_work-issue`, `3_independent-review` e `5_remove-worktree`: se un comando non è
invocabile, chiedi all'utente di lanciarlo. Resta aperta da ICH-324 la issue ICH-553 (low:
lo spazio indivisibile scritto con AltGr su Windows resta un chord). Resta aperta dalla
review di ICH-326 la issue ICH-563 (low: `generate controller` accetta un'ACTION con il nome
di un metodo del controller, come `initialize`). Restano aperte da ICH-314
le segnalazioni upstream ICH-534 (il loop di `read()` di crossterm 0.29 su un tty chiuso) e
ICH-535 (la funzione di sblocco mancante in `poll_event` di ratatui_ruby): finché mancano,
resta la race tra il controllo dell'hangup e `poll_event` mentre arriva input. Controlli
ancora non fatti, candidati a issue nel progetto Linear Ratacharm:

- F4 della review di ICH-314: dopo un resize da inattivo arriva un secondo `ResizeEvent` al
  primo input (un ridisegno in più, low);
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
| Validazione dei generatori | un validatore unico da `ModuleNameCheck` (`lib/ratacharm/generators.rb:26`), per ogni comando e argomento | ICH-326, ICH-327, ICH-328, ICH-329, ICH-330, ICH-332, ICH-381 | ICH-380, ICH-382 (pacchetto e messaggi della CLI) |
| `run_app` diverso dal percorso reale | Backend e Runtime di test in `lib/ratacharm/test_helper.rb:86` | ICH-317, ICH-318, ICH-319, ICH-320 | ICH-322, ICH-323 (riuso di `Backend#key_event`); ICH-321 (spec) |
| Nomi che collidono con i metodi | `read_over_object` (`lib/ratacharm/view.rb:70`) | ICH-359, ICH-360, ICH-361, ICH-362 | ICH-357, ICH-358 (prefisso sui metodi del mixin e sullo slot della palette) |
| Testo non UTF-8 | `Ansi.utf8` (`lib/ratacharm/ansi.rb:39`) | ICH-353, ICH-388, ICH-389 | ICH-348, ICH-349, ICH-350, ICH-351, ICH-354 (un punto per componente); ICH-352 (percorso d'errore) |
| Escape ANSI | parser SGR e altri escape in `lib/ratacharm/ansi.rb` | ICH-344, ICH-345, ICH-346, ICH-347 | ICH-348, ICH-355, ICH-407 (ogni componente passa da `Ansi.text`) |
| Modalità errore di Charming | percorso d'errore di `Charming::Runtime` in `lib/ratacharm/patches.rb` | ICH-338, ICH-352, ICH-377; sblocca ICH-387 | ICH-320 (backend di test); ICH-325 (gemspec); ICH-372, ICH-417 |
| Area disegnata ≠ area del mouse | un helper unico, dalla regola di `Component::NonNegativeArea` (`lib/ratacharm/component.rb:27`) | ICH-341, ICH-342, ICH-343 | ICH-369, ICH-370 (tendina aperta) |
| Numeri fuori dal dominio di ratatui | `ClippedFrame#safe` (`lib/ratacharm/renderer.rb:70`), esteso ai figli e ad altri campi | ICH-316, ICH-334, ICH-335, ICH-337 | ICH-405 (Chart) |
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
   `git pull --ff-only origin master`.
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
   mutante descritto nell'issue. Sul codice vecchio le spec di ICH-316 (RC-VIS-1) e ICH-334
   (RC-CORE-2) mandano ratatui in panic e fermano tutto rspec, e il draw di ICH-335
   (RC-HOS-1) non torna: usa un sottoprocesso con timeout.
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
   Il testo delle issue resta in italiano, come le issue esistenti, e così `RIPRESA.md` e
   `memory/`.
9. Aggiorna la riga RC- in `memory/bug.md` (stato, PR) e lo stato in Linear. Dopo il merge
   rimuovi il worktree con `/trinity:workflow:5_remove-worktree`. A fine fase aggiorna
   questo file.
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
COVERAGE=1 bundle exec rspec
```
