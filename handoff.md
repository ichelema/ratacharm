# Handoff — prossima sessione

Aggiornato il 2026-12-04. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #35 (ICH-353, `157a37a`). Nessuna issue in corso, nessuna PR
  aperta.
- Nessun worktree aperto. ICH-632 è in Backlog, fuori dall'ordine. ICH-641 è fuori dall'ordine
  e risulta In Progress per il `Refs ICH-641` della PR #34, ma il lavoro non è cominciato.
- Fase F4 in corso: restano ICH-354 e ICH-355, tutte e due in Backlog.
- Ultima suite, sul branch della PR #35 (`4aa3c7b`): 1225 esempi, 0 fallimenti nelle tre
  configurazioni; `standardrb` pulito.

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. La prossima issue è **ICH-354** (`[041]`, RC-INP-4, Autocomplete invia il suggerimento
   originale, non la copia convertita in UTF-8), da sola: ha la label `Bug`, non ha la riga
   «Nella stessa PR» e non è bloccata. Tocca `lib/ratacharm/components/autocomplete.rb` e il
   Form, che rimette il valore nel campo con `value=`. Dopo ICH-353 `Ansi.utf8` converte anche
   ISO-8859-1, Windows-1252 e Shift_JIS: anche questi suggerimenti diventano copie UTF-8, e la
   spec deve coprirli.
3. Proponi all'utente il comando qui sotto e fermati: lo lancia lui. Il branch atteso è
   `bug/ICH-354`.

   ```text
   /trinity:workflow:1_create-worktree master ICH-354
   ```

4. Poi ICH-355, l'ultima issue della F4, e avanti nell'ordine di
   [memory/piano.md](memory/piano.md).

## Decisioni che servono all'utente

- **ICH-641**: quando lavorarla, e se riportarla in Backlog finché il lavoro non comincia. È
  nata dal piano di ICH-352 e non ha un posto nell'ordine di [memory/piano.md](memory/piano.md).
- **ICH-632**: quando lavorarla. Non ha un posto nell'ordine di
  [memory/piano.md](memory/piano.md).
- **Commento su ICH-345**: le decisioni del piano della PR #29 non sono su Linear. Stanno nella
  decisione 17 di [memory/decisioni.md](memory/decisioni.md) e nella PR. Pubblicarle su Linear
  oppure no.
- **SGR con i due punti**: aprire un'issue per il punto 16 di
  [memory/punti-aperti.md](memory/punti-aperti.md) oppure lasciarlo lì.
- **SGR dentro un payload DCS**: aprire un'issue per la spec del punto 18 di
  [memory/punti-aperti.md](memory/punti-aperti.md) oppure lasciarlo lì.
- **SGR dentro un grafema decomposto**: aprire un'issue per il punto 19 di
  [memory/punti-aperti.md](memory/punti-aperti.md) oppure lasciarlo lì.
- **Spec Windows-1252 per Viewport e Markdown**: aprire un'issue per il punto 20 di
  [memory/punti-aperti.md](memory/punti-aperti.md) oppure lasciarlo lì.
