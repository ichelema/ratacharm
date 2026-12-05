# Handoff — prossima sessione

Aggiornato il 2026-12-05. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #37 (ICH-355, `faae812`). Nessuna issue in corso, nessuna PR
  aperta.
- Nessun worktree aperto. ICH-632 è in Backlog, fuori dall'ordine. ICH-641 è fuori dall'ordine
  e risulta In Progress per il `Refs ICH-641` della PR #34, ma il lavoro non è cominciato.
- Fase F4 chiusa. La F5 comincia con ICH-356: 16 issue, ICH-356…ICH-371, più ICH-202 dopo
  ICH-370.
- Ultima suite, sul branch della PR #37 (`32db149`): 1262 esempi, 0 fallimenti nelle tre
  configurazioni; `standardrb` pulito.

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. La prossima issue è **ICH-356** (`[043]`, RC-MVC-15, una spec per un body con solo `draw`
   disegnato sotto un `Ratacharm::Layout`), da sola: ha la label `Improvement`, non ha la riga
   «Nella stessa PR» e non è bloccata. È un'issue di sola spec: un esempio in
   `spec/layout_spec.rb` che fallisce sul mutante `respond_to?(:draw)` al posto di
   `respond_to?(:assigns)` in `ControllerHelpers#compose`
   (`lib/ratacharm/controller_helpers.rb:34`).
3. Proponi all'utente il comando qui sotto e fermati: lo lancia lui. Il branch atteso è
   `improvments/ICH-356`.

   ```text
   /trinity:workflow:1_create-worktree master ICH-356
   ```

4. Poi la F5 continua nell'ordine di [memory/piano.md](memory/piano.md), con i suoi vincoli:
   ICH-364 e ICH-369 prima di ICH-370, e una PR alla volta su `select.rb` e `text_input.rb`.

## Decisioni che servono all'utente

- **ICH-641**: quando lavorarla, e se riportarla in Backlog finché il lavoro non comincia. È
  nata dal piano di ICH-352 e non ha un posto nell'ordine di [memory/piano.md](memory/piano.md).
- **ICH-632**: quando lavorarla. Non ha un posto nell'ordine di
  [memory/piano.md](memory/piano.md).
- **Commento su ICH-345**: le decisioni del piano della PR #29 non sono su Linear. Stanno nella
  decisione 17 di [memory/decisioni.md](memory/decisioni.md) e nella PR. Pubblicarle su Linear
  oppure no.
- **Commento su ICH-355**: le due decisioni del piano della PR #37 non sono su Linear, perché i
  permessi della sessione hanno rifiutato la scrittura. Stanno nella decisione 20 di
  [memory/decisioni.md](memory/decisioni.md) e nella PR. Pubblicarle su Linear oppure no.
- **SGR con i due punti**: aprire un'issue per il punto 16 di
  [memory/punti-aperti.md](memory/punti-aperti.md) oppure lasciarlo lì.
- **SGR dentro un payload DCS**: aprire un'issue per la spec del punto 18 di
  [memory/punti-aperti.md](memory/punti-aperti.md) oppure lasciarlo lì.
- **Spec Windows-1252 per Viewport e Markdown**: aprire un'issue per il punto 19 di
  [memory/punti-aperti.md](memory/punti-aperti.md) oppure lasciarlo lì.
- **Due spec in più per il content Array del Viewport**: aprire un'issue per il punto 20 di
  [memory/punti-aperti.md](memory/punti-aperti.md) oppure lasciarlo lì.
