# Handoff — prossima sessione

Aggiornato il 2026-12-23. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #62 (gruppo 3, «App generata e CLI»: ICH-380, ICH-381, ICH-382,
  ICH-385, `0fa897d`). Nessuna issue in corso, nessuna PR aperta, nessun worktree aperto.
- F6 chiusa. In F7 restano ICH-386 e ICH-387. L'ordine di lavoro è la tabella «Gruppi di lavoro»
  di [memory/piano.md](memory/piano.md).
- Ultima suite, sul branch della PR #62 (`e9cc224`, uguale a `master` dopo il merge salvo i
  documenti): 1523 esempi, 0 fallimenti nelle tre configurazioni; coverage delle righe 100 %;
  `rubocop` pulito (150 file).

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. Il prossimo lavoro è il gruppo 4, «Esempi»: 3 issue in un solo branch e in una sola PR, tutte
   con la label `Bug`, quindi il prefisso è `bug`. Nessun bloccante aperto. Riproduci prima
   ICH-387, che ha solo la prova dell'agente: se non si riproduce, chiudila. Con questo gruppo si
   chiude la F7. Dopo viene il gruppo 5, «Form e campi» (8 issue). Proponi il comando e fermati.

   ```text
   /trinity:workflow:1_create-worktree master ICH-386 ICH-387 ICH-210
   ```

## Decisioni che servono all'utente

- Facoltativa: anticipare ICH-818 (medium), oggi nell'ultimo gruppo. Con `NO_COLOR` spariscono
  grassetto e negativo, e con loro il segno del focus. Senza risposta vale l'ordine della tabella.
- Facoltativa: aprire un'issue per i punti 18, 19 e 20 di
  [memory/punti-aperti.md](memory/punti-aperti.md), nati dal gruppo 3. Il più utile è il 18:
  `generate screen` che si ferma a metà e lascia file dentro un'app vera.
