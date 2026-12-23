# Handoff — prossima sessione

Aggiornato il 2026-12-23. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #63 (gruppo 4, «Esempi»: ICH-386, ICH-387, ICH-210, `cbc4f95`).
  Nessuna issue in corso, nessuna PR aperta, nessun worktree aperto.
- F7 chiusa. Ora si lavora sulla F8. L'ordine di lavoro è la tabella «Gruppi di lavoro» di
  [memory/piano.md](memory/piano.md).
- Ultima suite, sul branch della PR #63 (`18964ea`, uguale a `master` dopo il merge salvo i
  documenti): 1533 esempi, 0 fallimenti nelle tre configurazioni; coverage delle righe 100 %;
  `rubocop` pulito (151 file).

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. Il prossimo lavoro è il gruppo 5, «Form e campi»: 8 issue in un solo branch e in una sola PR.
   Quattro su otto hanno la label `Bug`, quindi il prefisso è `bug`. Nessun bloccante aperto. Se
   la review va male, dividi dopo ICH-397. Su `select.rb` e `text_input.rb` lavora una PR alla
   volta. Dopo viene il gruppo 6, «Tree» (ICH-391, ICH-207). Proponi il comando e fermati.

   ```text
   /trinity:workflow:1_create-worktree master ICH-388 ICH-389 ICH-396 ICH-397 ICH-392 ICH-393 ICH-394 ICH-395
   ```

## Decisioni che servono all'utente

- Facoltativa: anticipare ICH-818 (medium), oggi nell'ultimo gruppo. Con `NO_COLOR` spariscono
  grassetto e negativo, e con loro il segno del focus. Senza risposta vale l'ordine della tabella.
- Facoltativa: aprire un'issue per i punti 18–22 di
  [memory/punti-aperti.md](memory/punti-aperti.md), nati dai gruppi 3 e 4. I più utili sono il 18
  (`generate screen` che si ferma a metà e lascia file dentro un'app vera) e il 21 (uno slot
  nascosto che riceve i tasti).
