# Handoff — prossima sessione

Aggiornato il 2026-12-13. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #49 (ICH-370, `45d4a8d`). Nessuna issue in corso, nessuna PR
  aperta, nessun worktree aperto.
- Fase F5 in corso: aperte ICH-202 e ICH-371.
- ICH-712 (lista di un Select o di un Autocomplete dentro un Form o un Block, sotto il campo
  anche senza spazio) è nata dalla PR #49: Backlog, priorità Low, fuori dall'ordine.
- ICH-672 (offset `count - height` in `List.rewind` e `Tree#rewind`) è in Backlog, fuori
  dall'ordine.
- ICH-667 (slot `theme`) è in Backlog, fuori dall'ordine. ICH-632 è in Backlog, fuori
  dall'ordine. ICH-641 è fuori dall'ordine e risulta In Progress per il `Refs ICH-641` della
  PR #34, ma il lavoro non è cominciato.
- Ultima suite, su `master` dopo il merge della PR #49 (`45d4a8d`): 1394 esempi, 0 fallimenti
  nelle tre configurazioni; coverage delle righe 99,88 %; `rubocop` pulito (148 file). La PR #49
  è stata mergiata senza i commit di RuboCop e SimpleCov: questa è la prima suite con i due
  controlli sul suo codice.

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. La prossima issue è ICH-202 (far scegliere Select e Autocomplete solo con il tasto sinistro
   del mouse). [memory/piano.md](memory/piano.md) la mette subito dopo ICH-370, prima di
   ICH-371 ([058]), perché tocca lo stesso `handle_mouse` di Select e Autocomplete. Ha la
   label `Bug`, quindi il branch è `bug/ICH-202`. Non ha la sezione «Collegamenti»: va da
   sola. Priorità Low, stima 1. Proponi il comando e fermati.

   ```text
   /trinity:workflow:1_create-worktree master ICH-202
   ```

3. Dopo ICH-202 viene ICH-371 ([058]: rimettere il focus sullo slot precedente quando il Toast
   a fuoco sparisce), label `Bug`, branch `bug/ICH-371`, da sola (nessuna «Nella stessa PR»).
   Effort L: tocca la gestione del focus in `ControllerHelpers` e chiede e2e per click, escape
   e timer. Su `select.rb` e `text_input.rb` lavora una PR alla volta.

## Decisioni che servono all'utente

- **Ordine di ICH-202 e ICH-371**: questo file mette ICH-202 prima, leggendo «dopo ICH-370» di
  [memory/piano.md](memory/piano.md) come punto d'inserimento. Il handoff precedente elencava
  ICH-371 per prima. Conferma l'ordine.
- **ICH-712** (lista dentro un Form o un Block): quando lavorarla. Non ha un posto nell'ordine
  di [memory/piano.md](memory/piano.md).
- **README e sidebar di Charming**: aggiungere accanto al protocollo `open?` una riga che dice
  che anche la sidebar di `Charming::Shell::Sidebar` lascia il click ai bersagli disegnati
  sopra di lei (ICH-687), oppure lasciare così. È un suggerimento della review della PR #48.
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
