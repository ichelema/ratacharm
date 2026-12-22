# Handoff — prossima sessione

Aggiornato il 2026-12-22. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #61 (gruppo 2, «Livello di colore»: ICH-378, ICH-379, ICH-403,
  ICH-768, `a009c08`). Nessuna issue in corso, nessuna PR aperta, nessun worktree aperto.
- F6 chiusa. In F7 restano ICH-380, ICH-381, ICH-382, ICH-385, ICH-386 e ICH-387. L'ordine di
  lavoro è la tabella «Gruppi di lavoro» di [memory/piano.md](memory/piano.md).
- Ultima suite, sul branch della PR #61 (`14a18dd`, uguale a `master` dopo il merge salvo i
  documenti): 1519 esempi, 0 fallimenti nelle tre configurazioni; coverage delle righe 100 %;
  `rubocop` pulito (150 file).

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. Il prossimo lavoro è il gruppo 3, «App generata e CLI»: 4 issue in un solo branch e in una sola
   PR. Due su quattro hanno la label `Bug` (ICH-380 e ICH-381), quindi il prefisso è `bug`. Nessun
   bloccante aperto. ICH-385 chiede all'utente una scelta tra Sidebar e documentazione. Dopo viene
   il gruppo 4, «Esempi» (ICH-386, ICH-387, ICH-210). Proponi il comando e fermati.

   ```text
   /trinity:workflow:1_create-worktree master ICH-380 ICH-381 ICH-382 ICH-385
   ```

## Decisioni che servono all'utente

- Facoltativa: anticipare ICH-818 (medium), oggi nell'ultimo gruppo. Con `NO_COLOR` spariscono
  grassetto e negativo, e con loro il segno del focus. Senza risposta vale l'ordine della tabella.
