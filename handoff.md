# Handoff — prossima sessione

Aggiornato il 2026-12-13. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #50 (ICH-202, `e64d301`). Nessuna issue in corso, nessuna PR
  aperta, nessun worktree aperto.
- Fase F5 in corso: resta aperta ICH-371.
- ICH-722 (List, Table, Tree, Tabs e gli altri componenti selezionabili scelgono anche con il
  click destro o centrale) è nata dal piano di ICH-202: Backlog, priorità Low, fuori
  dall'ordine. Vedi «Issue nate durante il lavoro» in [memory/piano.md](memory/piano.md).
- ICH-712, ICH-672, ICH-667, ICH-632, ICH-641, ICH-714, ICH-715, ICH-716, ICH-718 e ICH-721
  sono in Backlog, fuori dall'ordine.
- Ultima suite, sul branch della PR #50 (`02c50aa`, uguale a `master` dopo il merge): 1399
  esempi, 0 fallimenti nelle tre configurazioni; coverage delle righe 99,88 %; `rubocop` pulito
  (148 file).

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. La prossima issue è ICH-371 ([058]: rimettere il focus sullo slot precedente quando il Toast
   a fuoco sparisce). Ha la label `Bug`, quindi il branch è `bug/ICH-371`; non ha la riga
   «Nella stessa PR»: va da sola. Effort L: tocca la gestione del focus in `ControllerHelpers`
   e chiede e2e per click, escape e timer. Proponi il comando e fermati.

   ```text
   /trinity:workflow:1_create-worktree master ICH-371
   ```

## Decisioni che servono all'utente

Nessuna.
