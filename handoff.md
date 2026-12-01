# Handoff — prossima sessione

Aggiornato il 2026-12-01. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #25 (ICH-339 e ICH-340, `8464b17`). Nessuna issue in corso,
  nessun worktree aperto.
- Fase F3 in corso: ICH-333…ICH-340 chiuse. Restano ICH-341, ICH-342 e ICH-343, tutte in
  Backlog.
- Ultima suite, sul branch della PR #25: 1108 esempi, 0 fallimenti nelle tre configurazioni;
  `standardrb` pulito.

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. Le prossime issue sono **ICH-341, ICH-342 e ICH-343** in un solo branch, tutte con la label
   `Bug` e senza blocchi. La riga «Nella stessa PR» di ICH-341 cita le altre due; ICH-343 non ha
   la riga, ma ha la stessa label. Stanno nella classe «Area disegnata ≠ area del mouse» di
   [memory/piano.md](memory/piano.md): il punto comune è un helper unico, dalla regola di
   `Component::NonNegativeArea` (`lib/ratacharm/component.rb`).
3. Proponi all'utente il comando qui sotto e fermati: lo lancia lui. Il branch atteso è
   `bug/ICH-341-342-343-opus`.

   ```text
   /trinity:workflow:1_create-worktree master ICH-341 ICH-342 ICH-343 opus
   ```

4. Dopo F3 continua nell'ordine di [memory/piano.md](memory/piano.md): la fase F4 parte da
   ICH-344.

## Decisioni che servono all'utente

Nessuna.
