# Handoff — prossima sessione

Aggiornato il 2026-12-09. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #46 (ICH-368, `39ba158`). Nessuna issue in corso, nessuna PR
  aperta, nessun worktree aperto.
- Fase F5 in corso: 3 issue aperte, ICH-369…ICH-371, più ICH-202 dopo ICH-370.
- ICH-672 (offset `count - height` in `List.rewind` e `Tree#rewind`) è in Backlog, fuori
  dall'ordine.
- ICH-667 (slot `theme`) è in Backlog, fuori dall'ordine. ICH-632 è in Backlog, fuori
  dall'ordine. ICH-641 è fuori dall'ordine e risulta In Progress per il `Refs ICH-641` della
  PR #34, ma il lavoro non è cominciato.
- Ultima suite, sul branch della PR #46 (`0c9a2f3`): 1336 esempi, 0 fallimenti nelle tre
  configurazioni; `standardrb` pulito.

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. La prossima issue dell'ordine è ICH-369 (`[056]`, il click deve arrivare alla tendina
   aperta di un Select quando la tendina copre un altro pane). Non è bloccata e ha la label
   `Bug`, quindi il branch è `bug/ICH-369`. La sua sezione «Collegamenti» non ha «Nella stessa
   PR»: va da sola. Gravità medium, effort M secondo l'issue. La correzione sta in
   `ControllerHelpers` (ordine dei bersagli del mouse, `controller_helpers.rb:128`): sposta in
   fondo solo i bersagli, non l'ordine di Tab. La classe è «Area disegnata ≠ area del mouse»
   di [memory/piano.md](memory/piano.md), colonna «A parte». Proponi il comando e fermati.

   ```text
   /trinity:workflow:1_create-worktree master ICH-369
   ```

3. Dopo ICH-369 la F5 continua nell'ordine di [memory/piano.md](memory/piano.md), con i suoi
   vincoli: ICH-369 prima di ICH-370, ICH-202 dopo ICH-370, e una PR alla volta su `select.rb`
   e `text_input.rb`.

## Decisioni che servono all'utente

- **Palette su una schermata disegnata solo da un timer**: aprire un'issue per il punto 21 di
  [memory/punti-aperti.md](memory/punti-aperti.md) oppure lasciarlo lì. Nasce dalla seconda
  review della PR #44.
- **Bersagli dei pane di un `draw` sotto un `render` successivo**: aprire un'issue per il
  punto 22 di [memory/punti-aperti.md](memory/punti-aperti.md) oppure lasciarlo lì.
- **ICH-672** (offset `count - height`): quando lavorarla. Non ha un posto nell'ordine di
  [memory/piano.md](memory/piano.md). Serve prima una via per impostare l'offset, che
  `ListState` di RatatuiRuby 1.5.2 non espone, oppure una segnalazione a ratatui_ruby.
- **ICH-667** (slot `theme`): quando lavorarla. Non ha un posto nell'ordine di
  [memory/piano.md](memory/piano.md). Tocca `ratacharm_theme`, che dopo la PR #41 legge
  `application.theme` quando esiste `slot(:theme)`.
- **Limiti LOW della PR #40**: il commento sulla PR elenca quattro limiti non corretti
  (`warn(uplevel:)` dietro un lettore, `private :presence` in una sottoclasse di View, la spec di
  `warn` con `RUBYOPT=-W0`, il nome `title` nella spec dei privati). Aprire issue oppure
  lasciarli nel commento.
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
