# Handoff — prossima sessione

Aggiornato il 2026-12-01. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #27 (ICH-629, `2e4083e`). Nessuna PR aperta.
- ICH-344 in corso: branch `improvments/ICH-344-fable` e worktree
  `.claude/worktrees/improvments+ICH-344-fable`, creati da `ae4ebf4`, senza commit. La stima
  dell'effort dello step 1 non è stata fatta.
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
3. Lo step 1 è fatto. Proponi all'utente il comando qui sotto e fermati: lo lancia lui.

   ```text
   /trinity:workflow:2_work-issue ICH-344 fable
   ```

4. Dopo ICH-344 vengono ICH-345 e ICH-346 insieme (label `Bug`, stessa riga «Nella stessa PR»;
   ICH-345 blocca ICH-346), con `master ICH-345 ICH-346 fable`. Poi continua nell'ordine di
   [memory/piano.md](memory/piano.md), da ICH-347.

## Decisioni che servono all'utente

Nessuna.
