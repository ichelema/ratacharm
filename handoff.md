# Handoff — prossima sessione

Aggiornato il 2026-12-22. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #55 (ICH-375, `6aa8de2`). Nessuna issue in corso, nessuna PR
  aperta, nessun worktree aperto.
- F6 in corso: ICH-372…ICH-375 chiuse, restano ICH-376…ICH-379 e ICH-211 (dopo ICH-377).
- ICH-722, ICH-712, ICH-672, ICH-667, ICH-632, ICH-641, ICH-714, ICH-715, ICH-716, ICH-718,
  ICH-721, ICH-767 (focus dopo un Toast sostituito sullo stesso slot), ICH-768 (Image di
  Charming in Embed con `NO_COLOR`) e ICH-770 (raw mode di crossterm dopo un `init_terminal`
  fallito nello stesso processo, da correggere in ratatui_ruby) sono in Backlog, fuori
  dall'ordine.
- Ultima suite, sul branch della PR #55 (`4135377`, uguale a `master` dopo il merge salvo i
  documenti): 1457 esempi, 0 fallimenti nelle tre configurazioni; coverage delle righe 99,88 %;
  `rubocop` pulito (150 file).

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. La prossima issue è ICH-376 ([063]: ridisegnare tutto lo schermo dopo un resize o un SIGCONT,
   come fa Charming). Ha la label `Bug`, quindi il branch è `bug/ICH-376`; non ha la riga «Nella
   stessa PR»: va da sola. Nessun bloccante. Effort M, in `lib/ratacharm/renderer.rb` e
   `lib/ratacharm/backend.rb`. Il finding ha solo la prova dell'agente: riproduci lo scenario
   prima di correggere. L'issue preferisce un frame sentinella al riavvio del terminale: un
   `init_terminal` in più riaccende `?1003h`, che `Backend#track_buttons_only` deve spegnere di
   nuovo. Scenario in `REPORT_REVIEW.md`, sezione «ENV-5». Proponi il comando e fermati.

   ```text
   /trinity:workflow:1_create-worktree master ICH-376
   ```

## Decisioni che servono all'utente

Nessuna.
