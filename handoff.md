# Handoff — prossima sessione

Aggiornato il 2026-12-24. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #66 (gruppo 7, «Viewport»: ICH-399, ICH-401, ICH-208, `911a4c7`).
  Nessuna issue in corso, nessuna PR aperta, nessun worktree aperto.
- Si lavora sulla F8. L'ordine di lavoro è la tabella «Gruppi di lavoro» di
  [memory/piano.md](memory/piano.md).
- Ultima suite, sul branch della PR #66 (`c00af0e`, uguale a `master` dopo il merge salvo i
  documenti): 1573 esempi, 0 fallimenti nelle tre configurazioni; coverage delle righe 100 %;
  `rubocop` pulito (151 file).

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. Il prossimo lavoro è il gruppo 8, «Numeri estremi»: ICH-405, ICH-406, ICH-201 e ICH-584, in un
   solo branch e in una sola PR. Hanno tutte la label `Bug`, quindi il prefisso è `bug`. Il
   bloccante delle prime tre, ICH-404, è chiuso; ICH-584 non ha bloccanti. Le prime tre toccano
   `lib/ratacharm/components/chart.rb`; ICH-584 usa la stessa soglia 1e300 in `ClippedFrame#safe`
   (`lib/ratacharm/renderer.rb`). Dopo viene il gruppo 9, «Tab nel testo» (ICH-409, ICH-203).
   Proponi il comando e fermati.

   ```text
   /trinity:workflow:1_create-worktree master ICH-405 ICH-406 ICH-201 ICH-584
   ```

## Decisioni che servono all'utente

- Facoltativa: anticipare ICH-818 (medium), oggi nel gruppo 22. Con `NO_COLOR` spariscono
  grassetto e negativo, e con loro il segno del focus. Senza risposta vale l'ordine della tabella.
- Facoltativa: aprire un'issue per i punti 18 e 19 di
  [memory/punti-aperti.md](memory/punti-aperti.md), trovati con il gruppo 7. Il 18 (medium) è il
  testo arabo e khmer che si disegna più largo della sua misura; il 19 (low) è il doppio a capo di
  una riga lunga non ASCII nel Viewport. Senza risposta restano lì.
