# Handoff — prossima sessione

Aggiornato il 2026-12-01. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #26 (ICH-341, ICH-342 e ICH-343, `d2e2f78`). Nessuna issue in
  corso, nessun worktree aperto, nessuna PR aperta.
- Fase F3 chiusa. Fase F4 in corso: ICH-344…ICH-355; ICH-344, ICH-345 e ICH-346 sono in
  Backlog.
- La review della PR #26 ha aperto ICH-629 (bersaglio del mouse del Toast), in Backlog e fuori
  dall'ordine: vedi «Decisioni che servono all'utente».
- Ultima suite, sul branch della PR #26 (`7ad6f23`): 1176 esempi, 0 fallimenti nelle tre
  configurazioni; `standardrb` pulito.

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. La prossima issue è **ICH-344** (label `Improvement`, senza blocchi): solo spec in
   `ansi_spec`. La sua riga «Nella stessa PR» cita ICH-345 e ICH-346, che però hanno la label
   `Bug`: per la regola di [CLAUDE.md](CLAUDE.md) ICH-344 va da sola. La decisione 11 di
   [memory/decisioni.md](memory/decisioni.md) era un'eccezione solo per ICH-322 e ICH-323.
   Vincoli di [memory/piano.md](memory/piano.md): una spec che copre codice già corretto viene
   subito prima della correzione che tocca quel codice; su `ansi.rb` lavora una PR alla volta.
3. Proponi all'utente il comando qui sotto e fermati: lo lancia lui. Il branch atteso è
   `improvments/ICH-344-opus`.

   ```text
   /trinity:workflow:1_create-worktree master ICH-344 opus
   ```

4. Dopo ICH-344 continua nell'ordine di [memory/piano.md](memory/piano.md), da ICH-345.

## Decisioni che servono all'utente

- **ICH-629**: in quale punto dell'ordine farla, e con quale correzione. Le opzioni scritte
  nell'issue sono tre: tagliare allo schermo il `content_area` di `Layout`, che cambia la
  decisione approvata nella PR #26; dare lo schermo a `Toast#rect`; dichiarare il limite nella
  doc del Toast.
