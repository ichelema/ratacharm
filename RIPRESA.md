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

## Stato del codice

Il lavoro è completo e sta nel repo: la copia di lavoro nello scratchpad della sessione
`b5d4f5ed` non serve più. `spec/components/widgets_spec.rb` è stato diviso in una spec per
componente. I limiti accettati sono in [memory/bug.md](memory/bug.md) (sezioni "Limiti
accettati") e nel README ("Known limits").

## Prossimo passo

Correggere i finding aperti della revisione completa ([memory/bug.md](memory/bug.md),
sezione "Revisione completa"). Prima RC-ENV-1 (critical): quando il terminale si chiude,
l'app resta attiva al 100% di CPU e ignora SIGTERM. Poi i 4 high (RC-CORE-1, RC-MVC-1,
RC-MVC-2, RC-VIS-1) e i 38 medium. Controlli ancora non fatti, candidati a issue nel
progetto Linear Ratacharm:

- Windows: percorsi solo Windows (resize, audio, AltGr: vedi RC-CORE-1), perché manca un
  host Windows. Con la PR #26 di Charming la suite passa su Linux (1019 esempi, 0
  fallimenti, 2026-11-06);
- performance su log enormi: scroll orizzontale del Viewport (~40 ms a tasto su 70k righe);
- app generate con `--database`: la suite controlla solo i file generati. Provata a mano
  il 2026-10-26 (gem in `vendor/bundle` dell'app): screen, modello, spec dell'app e avvio
  funzionano; corretti gli assign con il nome di un metodo che una libreria aggiunge a
  `Object` (`presence`, vedi [memory/bug.md](memory/bug.md), GEN-10).

## Comandi

```sh
bundle install
bundle exec rspec
COVERAGE=1 bundle exec rspec
```
