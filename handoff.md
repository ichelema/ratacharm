# Handoff — prossima sessione

Aggiornato il 2026-11-23. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #23 (ICH-209, `eb21abb`). Nessuna issue in corso, nessun
  worktree aperto.
- Fase F3 in corso: ICH-333…ICH-338 chiuse. Restano ICH-339…ICH-343, tutte in Backlog.
- Ultima suite, sul branch della PR #23: 1095 esempi, 0 fallimenti nelle tre configurazioni;
  `standardrb` pulito.

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. Le prossime issue sono **ICH-339 e ICH-340** in un solo branch. La riga «Nella stessa PR»
   delle due issue le raggruppa, ed entrambe hanno la label `Improvement`. Sono low e di sola
   spec, su List, Table e Tree. Per ICH-339, su Table e Tree un click che ignora l'offset passa
   tutta la suite; su List lo fermano solo due spec indirette (riga RC-NAV-7 di
   `memory/bug.md`).
3. Proponi all'utente il comando qui sotto e fermati: lo lancia lui. Il branch atteso è
   `improvments/ICH-339-340-opus`.

   ```text
   /trinity:workflow:1_create-worktree master ICH-339 ICH-340 opus
   ```

4. Poi vengono ICH-341, ICH-342 e ICH-343, label `Bug`: la riga «Nella stessa PR» di ICH-341
   le raggruppa. ICH-343 non ha la riga «Nella stessa PR», ma ha la stessa label. Dopo continua
   nell'ordine di [memory/piano.md](memory/piano.md).

## Decisioni che servono all'utente

- Aprire in Linear un'issue per `q` che non chiude l'app dopo palette e resize (punto 1 di
  [memory/punti-aperti.md](memory/punti-aperti.md), osservato anche su `master`)? L'utente non
  ha ancora risposto.
