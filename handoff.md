# Handoff — prossima sessione

Aggiornato il 2026-12-23. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #64 (gruppo 5, «Form e campi»: ICH-388, ICH-389, ICH-396, ICH-397,
  ICH-392, ICH-393, ICH-394, ICH-395, `645f487`). Nessuna issue in corso, nessuna PR aperta, nessun
  worktree aperto.
- Si lavora sulla F8. L'ordine di lavoro è la tabella «Gruppi di lavoro» di
  [memory/piano.md](memory/piano.md).
- Ultima suite, sul branch della PR #64 (`42ad1c6`, uguale a `master` dopo il merge salvo i
  documenti): 1548 esempi, 0 fallimenti nelle tre configurazioni; coverage delle righe 100 %;
  `rubocop` pulito (151 file).

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. Il prossimo lavoro è il gruppo 6, «Tree»: ICH-391 e ICH-207, in un solo branch e in una sola PR.
   Hanno tutte e due la label `Bug`, quindi il prefisso è `bug`. Il loro unico bloccante, ICH-390, è
   chiuso. Toccano lo stesso `flatten` di `lib/ratacharm/components/tree.rb`. Dopo viene il gruppo
   7, «Viewport» (ICH-399, ICH-401, ICH-208). Proponi il comando e fermati.

   ```text
   /trinity:workflow:1_create-worktree master ICH-391 ICH-207
   ```

## Decisioni che servono all'utente

- Facoltativa: anticipare ICH-818 (medium), oggi nell'ultimo gruppo. Con `NO_COLOR` spariscono
  grassetto e negativo, e con loro il segno del focus. Senza risposta vale l'ordine della tabella.
- Facoltativa: aprire un'issue per i punti 18–25 di
  [memory/punti-aperti.md](memory/punti-aperti.md). I più utili sono il 24 (la spec di contratto sul
  testo, che impedisce a un componente nuovo di riaprire una classe da 9 issue), il 18 (`generate
  screen` che si ferma a metà e lascia file dentro un'app vera) e il 21 (uno slot nascosto che
  riceve i tasti).
