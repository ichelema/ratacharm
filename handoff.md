# Handoff — prossima sessione

Aggiornato il 2026-12-23. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #65 (gruppo 6, «Tree»: ICH-391, ICH-207, `bfae2b4`). Nessuna issue in
  corso, nessuna PR aperta, nessun worktree aperto.
- Si lavora sulla F8. L'ordine di lavoro è la tabella «Gruppi di lavoro» di
  [memory/piano.md](memory/piano.md).
- Ultima suite, sul branch della PR #65 (`17bc999`, uguale a `master` dopo il merge salvo i
  documenti): 1561 esempi, 0 fallimenti nelle tre configurazioni; coverage delle righe 100 %;
  `rubocop` pulito (151 file).

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. Il prossimo lavoro è il gruppo 7, «Viewport»: ICH-399, ICH-401 e ICH-208, in un solo branch e in
   una sola PR. Hanno tutte la label `Bug`, quindi il prefisso è `bug`. I loro bloccanti, ICH-398 e
   ICH-400, sono chiusi. Toccano `lib/ratacharm/components/viewport.rb`; ICH-208 viene dopo ICH-401,
   perché usa la stessa misura delle righe. Dopo viene il gruppo 8, «Numeri estremi» (ICH-405,
   ICH-406, ICH-201, ICH-584). Proponi il comando e fermati.

   ```text
   /trinity:workflow:1_create-worktree master ICH-399 ICH-401 ICH-208
   ```

## Decisioni che servono all'utente

- Facoltativa: anticipare ICH-818 (medium), oggi nell'ultimo gruppo. Con `NO_COLOR` spariscono
  grassetto e negativo, e con loro il segno del focus. Senza risposta vale l'ordine della tabella.
