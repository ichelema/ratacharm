# Handoff — prossima sessione

Aggiornato il 2026-12-22. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #59 (ICH-813, `d68b0e4`). Prima, la PR #58 (ICH-211, `32bd9bb`).
  Nessuna issue in corso, nessuna PR aperta.
- La chiusura di ICH-211 è da fare: l'issue è Done in Linear, ma il worktree `bug+ICH-211` e il
  branch locale esistono ancora, e mancano il retain e il record delle metriche della PR #58.
- F6 in corso: restano ICH-378 e ICH-379, nel gruppo 2. Dal 2026-12-22 l'ordine di lavoro è la
  tabella «Gruppi di lavoro» di [memory/piano.md](memory/piano.md).
- Ultima suite, sul branch della PR #59 (`6b9a497`, uguale a `master` dopo il merge salvo i
  documenti): 1493 esempi, 0 fallimenti nelle tre configurazioni; coverage delle righe 99,89 %;
  `rubocop` pulito (150 file).

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. Se `git worktree list` mostra ancora `bug+ICH-211`, proponi questo comando e fermati:

   ```text
   /trinity:workflow:5_remove-worktree bug+ICH-211
   ```

3. Il prossimo lavoro è il gruppo 1, «Sole spec»: 12 issue in un solo branch e in una sola PR.
   Hanno tutte la label `Improvement`, quindi il prefisso è `improvments`. Nessun bloccante. Non
   c'è codice di produzione da cambiare: ogni spec deve fallire sul mutante descritto nella sua
   issue. Dopo viene il gruppo 2, «Livello di colore» (ICH-378, ICH-379, ICH-403, ICH-768).
   Proponi il comando e fermati.

   ```text
   /trinity:workflow:1_create-worktree master ICH-390 ICH-398 ICH-400 ICH-402 ICH-404 ICH-410 ICH-411 ICH-412 ICH-413 ICH-414 ICH-415 ICH-416
   ```

## Decisioni che servono all'utente

Nessuna.
