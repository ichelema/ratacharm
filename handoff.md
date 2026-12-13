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
  dall'ordine. ICH-641 è in Backlog, fuori dall'ordine.
- Ultima suite, su `master` dopo il merge della PR #49 (`45d4a8d`): 1394 esempi, 0 fallimenti
  nelle tre configurazioni; coverage delle righe 99,88 %; `rubocop` pulito (148 file). La PR #49
  è stata mergiata senza i commit di RuboCop e SimpleCov: questa è la prima suite con i due
  controlli sul suo codice.

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. La prossima issue è ICH-202 (far scegliere Select e Autocomplete solo con il tasto sinistro
   del mouse). [memory/piano.md](memory/piano.md) la mette subito dopo ICH-370, prima di
   ICH-371 ([058]), per scelta dell'utente del 2026-12-13: tocca lo stesso `handle_mouse` di
   Select e Autocomplete. Ha la
   label `Bug`, quindi il branch è `bug/ICH-202`. Non ha la sezione «Collegamenti»: va da
   sola. Priorità Low, stima 1. Proponi il comando e fermati.

   ```text
   /trinity:workflow:1_create-worktree master ICH-202
   ```

3. Dopo ICH-202 viene ICH-371 ([058]: rimettere il focus sullo slot precedente quando il Toast
   a fuoco sparisce), label `Bug`, branch `bug/ICH-371`, da sola (nessuna «Nella stessa PR»).
   Effort L: tocca la gestione del focus in `ControllerHelpers` e chiede e2e per click, escape
   e timer. Su `select.rb` e `text_input.rb` lavora una PR alla volta.
4. Se non sono ancora in Linear, apri con `/trinity:workflow:0_create-issue` le otto issue
   decise dall'utente il 2026-12-13: i punti 16, 17, 18, 19 con 20, 21 e 22 di
   [memory/punti-aperti.md](memory/punti-aperti.md), i quattro limiti LOW del commento sulla
   PR #40 e l'errore chiaro per uno slot con il nome di un metodo pubblico dei mixin (PR #39).
   Dopo la creazione togli da `punti-aperti.md` i punti diventati issue.

## Decisioni che servono all'utente

Nessuna.
