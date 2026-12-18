# Handoff — prossima sessione

Aggiornato il 2026-12-18. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #53 (ICH-373, `f0aa69f`). Nessuna issue in corso, nessuna PR
  aperta, nessun worktree aperto.
- F6 in corso: ICH-372 e ICH-373 chiuse, restano ICH-374…ICH-379.
- ICH-722, ICH-712, ICH-672, ICH-667, ICH-632, ICH-641, ICH-714, ICH-715, ICH-716, ICH-718,
  ICH-721, ICH-767 (focus dopo un Toast sostituito sullo stesso slot), ICH-768 (Image di
  Charming in Embed con `NO_COLOR`) e ICH-770 (raw mode di crossterm dopo un `init_terminal`
  fallito nello stesso processo, da correggere in ratatui_ruby) sono in Backlog, fuori
  dall'ordine.
- Ultima suite, sul branch della PR #53 (`546fbc7`, uguale a `master` dopo il merge): 1443
  esempi, 0 fallimenti nelle tre configurazioni; coverage delle righe 99,88 %; `rubocop` pulito
  (150 file).

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. La prossima issue è ICH-374 ([061]: verificare in `backend_spec` che un hover non diventi un
   drag del tasto sinistro). Ha la label `Improvement`, quindi il branch è
   `improvments/ICH-374`; non ha la riga «Nella stessa PR»: va da sola. Effort XS, solo spec:
   due attributi in più nell'esempio esistente di `backend_spec`; la spec deve fermare il
   mutante di RC-CORE-12 (`REPORT_REVIEW.md`, sezione «CORE-12»). Proponi il comando e fermati.

   ```text
   /trinity:workflow:1_create-worktree master ICH-374
   ```

## Decisioni che servono all'utente

Nessuna.
