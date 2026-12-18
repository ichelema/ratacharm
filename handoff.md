# Handoff — prossima sessione

Aggiornato il 2026-12-18. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #54 (ICH-374, `c7abc74`). Nessuna issue in corso, nessuna PR
  aperta, nessun worktree aperto.
- F6 in corso: ICH-372, ICH-373 e ICH-374 chiuse, restano ICH-375…ICH-379.
- ICH-722, ICH-712, ICH-672, ICH-667, ICH-632, ICH-641, ICH-714, ICH-715, ICH-716, ICH-718,
  ICH-721, ICH-767 (focus dopo un Toast sostituito sullo stesso slot), ICH-768 (Image di
  Charming in Embed con `NO_COLOR`) e ICH-770 (raw mode di crossterm dopo un `init_terminal`
  fallito nello stesso processo, da correggere in ratatui_ruby) sono in Backlog, fuori
  dall'ordine.
- Ultima suite, sul branch della PR #54 (`8b592a2`, uguale a `master` dopo il merge salvo i
  documenti): 1443 esempi, 0 fallimenti nelle tre configurazioni; coverage delle righe 99,88 %;
  `rubocop` pulito (150 file).

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. La prossima issue è ICH-375 ([062]: spegnere il tracking di ogni movimento del mouse se l'app
   non chiede `mouse_motion :all`). Ha la label `Bug`, quindi il branch è `bug/ICH-375`; non ha
   la riga «Nella stessa PR»: va da sola. I bloccanti ICH-314 e ICH-317 sono chiusi. Effort M:
   sequenze `?1003l`/`?1002h` con `write_escape` all'avvio e al resume, e drenaggio degli eventi
   non tradotti in `input_pending?`; serve una prova su PTY. Scenario in `REPORT_REVIEW.md`,
   sezione «ENV-3». Proponi il comando e fermati.

   ```text
   /trinity:workflow:1_create-worktree master ICH-375
   ```

## Decisioni che servono all'utente

Nessuna.
