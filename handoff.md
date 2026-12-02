# Handoff — prossima sessione

Aggiornato il 2026-12-02. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #30 (ICH-347, `bc1c1fc`). Nessuna issue in corso, nessuna PR
  aperta.
- Nessun worktree aperto. ICH-632 è in Backlog, fuori dall'ordine.
- Fase F3 chiusa. Fase F4 in corso: restano ICH-348…ICH-355, tutte in Backlog.
- Ultima suite, sul branch della PR #30 (`4b24949`): 1201 esempi, 0 fallimenti nelle tre
  configurazioni; `standardrb` pulito.

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. La prossima issue è **ICH-348** (`[035]`, label `Bug`, RC-VIS-3), da sola: non ha una riga
   «Nella stessa PR», e la sua unica dipendenza, ICH-345, è Done. Tocca `Image#draw` in
   `lib/ratacharm/components/image.rb` e una voce del README; non tocca `ansi.rb`.
3. Proponi all'utente il comando qui sotto e fermati: lo lancia lui. Il branch atteso è
   `bug/ICH-348-fable`.

   ```text
   /trinity:workflow:1_create-worktree master ICH-348 fable
   ```

4. Poi continua nell'ordine di [memory/piano.md](memory/piano.md), da ICH-349.

## Decisioni che servono all'utente

- **ICH-632**: quando lavorarla. Non ha un posto nell'ordine di
  [memory/piano.md](memory/piano.md).
- **Commento su ICH-345**: le decisioni del piano della PR #29 non sono su Linear. Stanno nella
  decisione 17 di [memory/decisioni.md](memory/decisioni.md) e nella PR. Il 2026-12-02 la
  scrittura su Linear ha funzionato (commento su ICH-347). Pubblicarle su Linear oppure no.
- **SGR con i due punti**: aprire un'issue per il punto 16 di
  [memory/punti-aperti.md](memory/punti-aperti.md) oppure lasciarlo lì.
- **SGR dentro un payload DCS**: aprire un'issue per la spec del punto 18 di
  [memory/punti-aperti.md](memory/punti-aperti.md) oppure lasciarlo lì.
