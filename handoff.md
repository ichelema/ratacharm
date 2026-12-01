# Handoff — prossima sessione

Aggiornato il 2026-12-02. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #29 (ICH-345 e ICH-346, `e775ce7`). Nessuna issue in corso,
  nessuna PR aperta.
- Nessun worktree aperto. ICH-632 è in Backlog, fuori dall'ordine.
- Fase F3 chiusa. Fase F4 in corso: restano ICH-347…ICH-355, tutte in Backlog.
- Ultima suite, sul branch della PR #29 (`a9837ca`): 1193 esempi, 0 fallimenti nelle tre
  configurazioni; `standardrb` pulito.

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. La prossima issue è **ICH-347** (`[034]`, label `Bug`, RC-CORE-6), da sola: non ha una riga
   «Nella stessa PR» e nessuna issue la blocca. Tocca `OTHER_ESCAPES` in `ansi.rb`, dove lavora
   una PR alla volta.
3. Proponi all'utente il comando qui sotto e fermati: lo lancia lui. Il branch atteso è
   `bug/ICH-347-fable`.

   ```text
   /trinity:workflow:1_create-worktree master ICH-347 fable
   ```

4. Poi continua nell'ordine di [memory/piano.md](memory/piano.md), da ICH-348.

## Decisioni che servono all'utente

- **ICH-632**: quando lavorarla. Non ha un posto nell'ordine di
  [memory/piano.md](memory/piano.md).
- **Commento su ICH-345**: le decisioni del piano della PR #29 non sono su Linear, perché i
  permessi della sessione hanno rifiutato la scrittura. Stanno nella decisione 17 di
  [memory/decisioni.md](memory/decisioni.md) e nella PR. Pubblicarle su Linear oppure no.
- **SGR con i due punti**: aprire un'issue per il punto 16 di
  [memory/punti-aperti.md](memory/punti-aperti.md) oppure lasciarlo lì.
