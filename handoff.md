# Handoff — prossima sessione

Aggiornato il 2026-12-22. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #56 (ICH-376, `041aed3`). Nessuna issue in corso, nessuna PR
  aperta, nessun worktree aperto.
- F6 in corso: ICH-372…ICH-376 chiuse, restano ICH-377, ICH-378, ICH-379 e ICH-211 (dopo
  ICH-377).
- ICH-722, ICH-712, ICH-672, ICH-667, ICH-632, ICH-641, ICH-714, ICH-715, ICH-716, ICH-718,
  ICH-721, ICH-767, ICH-768, ICH-770, ICH-799 (resize andata e ritorno durante un'azione lenta di
  un timer o di un task) e ICH-804 (chiedere a ratatui_ruby il binding di `Terminal::clear`) sono
  in Backlog, fuori dall'ordine.
- Ultima suite, sul branch della PR #56 (`f7eee81`, uguale a `master` dopo il merge salvo i
  documenti): 1465 esempi, 0 fallimenti nelle tre configurazioni; coverage delle righe 99,89 %;
  `rubocop` pulito (150 file).

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. La prossima issue è ICH-377 ([064]: mostrare l'ErrorScreen quando una view o un componente non
   definisce `draw`). Ha la label `Bug`, quindi il branch è `bug/ICH-377`; non ha la riga «Nella
   stessa PR»: va da sola. Nessun bloccante. Effort XS. `View#draw` solleva
   `NotImplementedError`, che non è uno `StandardError`, quindi `SafeRender#render` in
   `lib/ratacharm/patches.rb` non lo prende. L'issue dà due strade: allargare quel rescue, oppure
   cambiare l'eccezione di `View#draw` in `lib/ratacharm/view.rb` (e la sua spec). Scenario in
   `REPORT_REVIEW.md`, sezione «CORE-7». Dopo ICH-377 viene ICH-211. Proponi il comando e fermati.

   ```text
   /trinity:workflow:1_create-worktree master ICH-377
   ```

## Decisioni che servono all'utente

Nessuna.
