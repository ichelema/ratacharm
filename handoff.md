# Handoff — prossima sessione

Aggiornato il 2026-12-17. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #52 (ICH-372, `707d9f4`). Nessuna issue in corso, nessuna PR
  aperta, nessun worktree aperto.
- F6 in corso: ICH-372 chiusa, restano ICH-373…ICH-379.
- ICH-722, ICH-712, ICH-672, ICH-667, ICH-632, ICH-641, ICH-714, ICH-715, ICH-716, ICH-718,
  ICH-721, ICH-767 (focus dopo un Toast sostituito sullo stesso slot) e ICH-768 (Image di
  Charming in Embed con `NO_COLOR`) sono in Backlog, fuori dall'ordine.
- Ultima suite, sul branch della PR #52 (`7493e98`, uguale a `master` dopo il merge): 1421
  esempi, 0 fallimenti nelle tre configurazioni; coverage delle righe 99,88 %; `rubocop` pulito
  (148 file).

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. La prossima issue è ICH-373 ([060]: ripristinare il terminale quando `init_terminal`
   fallisce a metà, stdout non scrivibile). Ha la label `Bug`, quindi il branch è `bug/ICH-373`;
   non ha la riga «Nella stessa PR»: va da sola. Effort M: un helper usato da `Ratacharm.run` e
   da `Backend#enter_alt_screen` che salva e rimette il modo della console; serve un giro su PTY
   con stdout su `/dev/full` e il caso SIGCONT. Proponi il comando e fermati.

   ```text
   /trinity:workflow:1_create-worktree master ICH-373
   ```

## Decisioni che servono all'utente

- La ricetta per verificare le immagini Kitty senza display (byte dell'app catturati su PTY con
  `bundle exec`, poi dati allo `Screen` di Kitty con `kitty +runpy`) non è salvata nella skill
  `verify`: i file sono in `~/.claude/tmp/verify.Yy3xln` (`capture.rb`, `kitty_replay.py`,
  `app.rb`). Chiedi se aggiungerla a `.claude/skills/verify/` prima che la cartella sparisca.
