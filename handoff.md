# Handoff — prossima sessione

Aggiornato il 2026-12-01. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #28 (ICH-344, `1d4a196`). Nessuna issue in corso, nessuna PR
  aperta.
- Worktree aperto: `.claude/worktrees/bug+ICH-632-fable`, branch `bug/ICH-632-fable`, creato da
  `c159587`, senza commit e mai inviato a `origin`. ICH-632 è in Backlog, fuori dall'ordine.
- Fase F3 chiusa. Fase F4 in corso: ICH-345…ICH-355; ICH-345 e ICH-346 sono in Backlog.
- Ultima suite, sul branch della PR #28 (`16d1644`): 1184 esempi, 0 fallimenti nelle tre
  configurazioni; `standardrb` pulito.

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. Le prossime issue sono **ICH-345** e **ICH-346** insieme: label `Bug`, stessa riga «Nella
   stessa PR». ICH-345 blocca ICH-346: correggi prima ICH-345. Toccano `ansi.rb`, dove lavora
   una PR alla volta.
3. Proponi all'utente il comando qui sotto e fermati: lo lancia lui. Il branch atteso è
   `bug/ICH-345-346-fable`.

   ```text
   /trinity:workflow:1_create-worktree master ICH-345 ICH-346 fable
   ```

4. Poi continua nell'ordine di [memory/piano.md](memory/piano.md), da ICH-347.

## Decisioni che servono all'utente

- **Worktree di ICH-632**: rimuovere worktree e branch `bug/ICH-632-fable`, che sono vuoti,
  oppure tenerli. Va deciso anche quando lavorare ICH-632, che non ha un posto nell'ordine di
  [memory/piano.md](memory/piano.md).
