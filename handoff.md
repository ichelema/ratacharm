# Handoff — prossima sessione

Aggiornato il 2026-11-22. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #22 (ICH-338, `2c9aa58`). Nessuna issue in corso, nessun
  worktree aperto.
- Fase F3 in corso: ICH-333…ICH-338 chiuse. Restano ICH-339…ICH-343, tutte in Backlog.
- Ultima suite su `master`, dopo la PR #22: 1092 esempi, 0 fallimenti nelle tre configurazioni;
  `standardrb` pulito.

## Prossimo passo

1. Esegui «Come riprendere il lavoro» di [CLAUDE.md](CLAUDE.md).
2. La prossima issue è **ICH-209** («Rifiutare in generate screen i nomi il cui codice generato
   fallisce», label `Bug`, low, nessuna milestone). Il piano la metteva in F2, che si è chiusa
   senza di lei: l'utente ha scelto di farla prima di ICH-339. Il piano la legava al controllo
   dei nomi di `screen_generator.rb`.
3. ICH-209 non viene dalla revisione completa: non ha una riga RC- né una sezione in
   `REPORT_REVIEW.md`. In `memory/bug.md` GEN-08 e RC-GEN-11 trattano già nomi rifiutati da
   `generate screen`. La sua riga va nella sezione «Altre issue» di `memory/bug.md` (regola
   «Riga in `memory/bug.md`» di [CLAUDE.md](CLAUDE.md)).
4. Proponi all'utente il comando qui sotto e fermati: lo lancia lui. Il branch sarà
   `bug/ICH-209-opus`.

   ```text
   /trinity:workflow:1_create-worktree master ICH-209 opus
   ```

5. Dopo ICH-209 la prossima è **ICH-339** («[026] Testare il click su una riga di Table, Tree e
   List scrollati»): RC-NAV-7, label `Improvement`, low, nessun blocco, solo spec. Nessuna spec
   clicca una riga di Table, Tree e List scrollati, quindi un click che ignora l'offset
   (`table.rb:133`, `tree.rb:109`, `list.rb:88`) passa la suite. Il comando è
   `/trinity:workflow:1_create-worktree master ICH-339 opus` (branch `improvments/ICH-339-opus`).
6. Poi continua con ICH-340…ICH-343, nell'ordine di [memory/piano.md](memory/piano.md).

## Decisioni che servono all'utente

Nessuna.
