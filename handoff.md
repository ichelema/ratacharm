# Handoff — prossima sessione

Aggiornato il 2026-12-22. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #60 (gruppo 1, «Sole spec»: ICH-390, ICH-398, ICH-400, ICH-402,
  ICH-404, ICH-410…ICH-416, `b482191`). Nessuna issue in corso, nessuna PR aperta, nessun worktree
  aperto.
- F6 in corso: restano ICH-378 e ICH-379, nel gruppo 2. L'ordine di lavoro è la tabella «Gruppi di
  lavoro» di [memory/piano.md](memory/piano.md).
- Ultima suite, sul branch della PR #60 (`f7b638a`, uguale a `master` dopo il merge salvo i
  documenti): 1507 esempi, 0 fallimenti nelle tre configurazioni; coverage delle righe 99,94 %;
  `rubocop` pulito (150 file).

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. Il prossimo lavoro è il gruppo 2, «Livello di colore»: 4 issue in un solo branch e in una sola
   PR. Due su quattro hanno la label `Bug` (ICH-403 e ICH-768), quindi il prefisso è `bug`. Nessun
   bloccante aperto. ICH-378 e ICH-379 chiudono la F6. Dopo viene il gruppo 3, «App generata e
   CLI» (ICH-380, ICH-381, ICH-382, ICH-385). Proponi il comando e fermati.

   ```text
   /trinity:workflow:1_create-worktree master ICH-378 ICH-379 ICH-403 ICH-768
   ```

## Decisioni che servono all'utente

Nessuna.
