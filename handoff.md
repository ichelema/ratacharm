# Handoff — prossima sessione

Aggiornato il 2026-12-21. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #54 (ICH-374, `c7abc74`). Dopo il merge `master` ha solo commit di
  documenti.
- Issue in corso: ICH-375, In Progress in Linear dal 2026-12-18. Il worktree
  `.claude/worktrees/bug+ICH-375` (branch `bug/ICH-375`, solo locale, senza commit propri) ha
  modifiche non committate del 2026-12-18 in `CHANGELOG.md`, `lib/ratacharm/backend.rb` e quattro
  file di spec. Nessuna PR aperta.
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
2. Riprendi ICH-375 ([062]: spegnere il tracking di ogni movimento del mouse se l'app non chiede
   `mouse_motion :all`), non rifare il passo 1 del workflow. Il piano è approvato: le decisioni sono
   nel commento Linear del 2026-12-18. Prima di continuare rileggi il diff non committato del
   worktree e confrontalo con il piano e con i criteri di accettazione: non risulta se le suite e i
   mutanti sono già stati eseguiti. Scenario in `REPORT_REVIEW.md`, sezione «ENV-3». Proponi il
   comando e fermati.

   ```text
   /trinity:workflow:2_work-issue ICH-375
   ```

## Decisioni che servono all'utente

Nessuna.
