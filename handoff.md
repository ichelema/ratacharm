# Handoff — prossima sessione

Aggiornato il 2026-12-01. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #27 (ICH-629, `2e4083e`). Nessuna issue in corso, nessun
  worktree aperto, nessuna PR aperta.
- Fase F3 chiusa. Fase F4 in corso: ICH-344…ICH-355; ICH-344, ICH-345 e ICH-346 sono in
  Backlog.
- Ultima suite, sul branch della PR #27 (`4834d72`): 1183 esempi, 0 fallimenti nelle tre
  configurazioni; `standardrb` pulito.

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. La prossima issue è **ICH-344** (label `Improvement`, senza blocchi), da sola: è un'issue di
   sola spec su `ansi_spec`. La sua riga «Nella stessa PR» cita ICH-345 e ICH-346, che hanno la
   label `Bug`: la regola del progetto vuole la stessa label in un branch.
3. Proponi all'utente il comando qui sotto e fermati: lo lancia lui. Il branch atteso è
   `improvments/ICH-344-fable`.

   ```text
   /trinity:workflow:1_create-worktree master ICH-344 fable
   ```

4. Dopo ICH-344 vengono ICH-345 e ICH-346 insieme (label `Bug`, stessa riga «Nella stessa PR»;
   ICH-345 blocca ICH-346), con `master ICH-345 ICH-346 fable`. Poi continua nell'ordine di
   [memory/piano.md](memory/piano.md), da ICH-347.

## Decisioni che servono all'utente

- **Sequenza di escape incompleta** (punto 16 di [memory/punti-aperti.md](memory/punti-aperti.md),
  trovato nel verify di ICH-629, presente anche prima della PR #27): aprire un'issue con
  `/trinity:workflow:0_create-issue`, oppure lasciare il punto in memoria.
