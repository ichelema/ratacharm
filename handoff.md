# Handoff — prossima sessione

Aggiornato il 2026-12-01. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #26 (ICH-341, ICH-342 e ICH-343, `d2e2f78`). Nessuna issue in
  corso, nessun worktree aperto, nessuna PR aperta.
- Fase F3 chiusa. Fase F4 in corso: ICH-344…ICH-355; ICH-344, ICH-345 e ICH-346 sono in
  Backlog.
- ICH-629 (bersaglio del mouse del Toast), aperta dalla review della PR #26, è in Backlog: per
  scelta dell'utente viene prima di ICH-344 ([memory/piano.md](memory/piano.md), «Issue fuori
  dalla revisione, dentro l'ordine»).
- Ultima suite, sul branch della PR #26 (`7ad6f23`): 1176 esempi, 0 fallimenti nelle tre
  configurazioni; `standardrb` pulito.

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. La prossima issue è **ICH-629** (label `Bug`, senza blocchi), da sola. Sta nella classe «Area
   disegnata ≠ area del mouse» di [memory/piano.md](memory/piano.md). L'issue descrive tre
   correzioni possibili; la prima (tagliare allo schermo il `content_area` di `Layout`) cambia
   la decisione approvata nella PR #26, quindi il piano di `2_work-issue` deve chiedere
   all'utente quale usare.
3. Proponi all'utente il comando qui sotto e fermati: lo lancia lui. Il branch atteso è
   `bug/ICH-629-opus`.

   ```text
   /trinity:workflow:1_create-worktree master ICH-629 opus
   ```

4. Dopo ICH-629 la prossima è ICH-344 (label `Improvement`), da sola: la sua riga «Nella stessa
   PR» cita ICH-345 e ICH-346, che hanno la label `Bug`. Poi continua nell'ordine di
   [memory/piano.md](memory/piano.md), da ICH-345.

## Decisioni che servono all'utente

- **ICH-629**: quale correzione usare tra le tre scritte nell'issue (tagliare allo schermo il
  `content_area` di `Layout`, dare lo schermo a `Toast#rect`, dichiarare il limite nella doc
  del Toast). Si decide nel piano di `2_work-issue`.
