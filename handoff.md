# Handoff — prossima sessione

Aggiornato il 2026-11-22. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #22 (ICH-338, `2c9aa58`). Nessuna issue in corso, nessun
  worktree aperto.
- Fase F3 in corso: ICH-333…ICH-338 chiuse. Restano ICH-339…ICH-343, tutte in Backlog.
- Ultima suite su `master`, dopo la PR #22: 1092 esempi, 0 fallimenti nelle tre configurazioni;
  `standardrb` pulito.

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. La prossima issue è **ICH-209** («Rifiutare in generate screen i nomi il cui codice generato
   fallisce», label `Bug`, low, nessuna milestone). Viene prima di ICH-339 per scelta
   dell'utente (vedi [memory/piano.md](memory/piano.md)). Il piano la legava al controllo dei
   nomi di `screen_generator.rb`.
3. ICH-209 non viene dalla revisione completa, quindi non ha una riga RC- né una sezione in
   `REPORT_REVIEW.md`. In `memory/bug.md` GEN-08 e RC-GEN-11 trattano già nomi rifiutati da
   `generate screen`.
4. Proponi all'utente il comando qui sotto e fermati: lo lancia lui. Il branch atteso è
   `bug/ICH-209-opus`.

   ```text
   /trinity:workflow:1_create-worktree master ICH-209 opus
   ```

5. Dopo ICH-209 vengono **ICH-339 e ICH-340** in un solo branch. La riga «Nella stessa PR»
   delle due issue le raggruppa, ed entrambe hanno la label `Improvement`. Sono low e di sola
   spec, su List, Table e Tree. Per ICH-339, su Table e Tree un click che ignora l'offset passa
   tutta la suite; su List lo fermano solo due spec indirette (riga RC-NAV-7 di
   `memory/bug.md`). Il comando è
   `/trinity:workflow:1_create-worktree master ICH-339 ICH-340 opus` (branch atteso
   `improvments/ICH-339-340-opus`).
6. Poi vengono ICH-341, ICH-342 e ICH-343, label `Bug`: la riga «Nella stessa PR» di ICH-341
   le raggruppa. Dopo continua nell'ordine di [memory/piano.md](memory/piano.md).

## Decisioni che servono all'utente

Nessuna.
