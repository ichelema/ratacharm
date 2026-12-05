# Handoff — prossima sessione

Aggiornato il 2026-12-05. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #38 (ICH-356, `6be08a3`). Nessuna issue in corso, nessuna PR
  aperta.
- Nessun worktree aperto. ICH-632 è in Backlog, fuori dall'ordine. ICH-641 è fuori dall'ordine
  e risulta In Progress per il `Refs ICH-641` della PR #34, ma il lavoro non è cominciato.
- Fase F5 in corso: 15 issue aperte, ICH-357…ICH-371, più ICH-202 dopo ICH-370.
- Ultima suite, sul branch della PR #38 (`b33fd68`): 1263 esempi, 0 fallimenti nelle tre
  configurazioni; `standardrb` pulito.

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. Le prossime issue sono **ICH-357** (`[044]`, RC-MVC-3) e **ICH-358** (`[045]`, RC-MVC-10),
   nella stessa PR: tutte e due hanno la label `Bug`, si citano a vicenda nella riga «Nella
   stessa PR» e non sono bloccate. ICH-357 rinomina con il prefisso `ratacharm_` gli helper
   privati di `ControllerHelpers` e `Shell`, perché uno slot con quel nome rompe il draw.
   ICH-358 protegge la palette di Shell da uno slot `:palette`. ICH-358 chiede una scelta tra
   rinomina ed errore chiaro: portala nel piano.
3. Proponi all'utente il comando qui sotto e fermati: lo lancia lui. Il branch atteso è
   `bug/ICH-357-358`.

   ```text
   /trinity:workflow:1_create-worktree master ICH-357 ICH-358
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
