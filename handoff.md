# Handoff — prossima sessione

Aggiornato il 2026-12-05. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #39 (ICH-357 e ICH-358, `d0739b7`). Nessuna issue in corso,
  nessuna PR aperta.
- Nessun worktree aperto. ICH-632 è in Backlog, fuori dall'ordine. ICH-641 è fuori dall'ordine
  e risulta In Progress per il `Refs ICH-641` della PR #34, ma il lavoro non è cominciato.
- Fase F5 in corso: 13 issue aperte, ICH-359…ICH-371, più ICH-202 dopo ICH-370.
- Ultima suite, sul branch della PR #39 (`9df3023`): 1269 esempi, 0 fallimenti nelle tre
  configurazioni; `standardrb` pulito.

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. Le prossime issue sono ICH-359…ICH-362 (`[046]`…`[049]`), della classe «Nomi che collidono
   con i metodi» di [memory/piano.md](memory/piano.md): il punto comune `read_over_object`
   (`lib/ratacharm/view.rb`) le chiude tutte. Si citano a vicenda nella riga «Nella stessa PR»
   e nessuna è bloccata. ICH-359 (spec dei metodi che un modulo aggiunge a `Object`, come `try`)
   ha però la label `Improvement`, mentre ICH-360, ICH-361 e ICH-362 hanno `Bug`. Per la regola
   di CLAUDE.md vanno in due branch, a meno che l'utente non decida un'eccezione (vedi
   «Decisioni»).
3. Proponi all'utente il comando qui sotto e fermati: lo lancia lui. Il branch atteso è
   `improvments/ICH-359`. Se l'utente vuole un solo branch, il comando diventa
   `/trinity:workflow:1_create-worktree master ICH-359 ICH-360 ICH-361 ICH-362`.

   ```text
   /trinity:workflow:1_create-worktree master ICH-359
   ```

4. Dopo ICH-359 vengono ICH-360, ICH-361 e ICH-362 in un branch `bug/ICH-360-361-362`. Poi la
   F5 continua nell'ordine di [memory/piano.md](memory/piano.md), con i suoi vincoli: ICH-364 e
   ICH-369 prima di ICH-370, e una PR alla volta su `select.rb` e `text_input.rb`.

## Decisioni che servono all'utente

- **ICH-359 con ICH-360…ICH-362**: un solo branch e una sola PR, come eccezione alla regola
  delle label (come la decisione 11 per ICH-322 e ICH-323), oppure due PR.
- **Slot con il nome di un metodo pubblico dei mixin**: `slot(:draw)` o `slot(:close_palette)`
  rompono ancora l'app con un errore opaco. Il README li elenca come nomi vietati (PR #39).
  Aprire un'issue per un errore chiaro alla dichiarazione dello slot, oppure lasciare la sola
  documentazione.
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
