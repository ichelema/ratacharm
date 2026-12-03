# Handoff — prossima sessione

Aggiornato il 2026-12-03. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #33 (ICH-351, `c92b26c`). Nessuna issue in corso, nessuna PR
  aperta.
- Nessun worktree aperto. ICH-632 è in Backlog, fuori dall'ordine.
- Fase F3 chiusa. Fase F4 in corso: restano ICH-352…ICH-355, tutte in Backlog.
- Ultima suite, sul branch della PR #33 (`3e46f69`): 1209 esempi, 0 fallimenti nelle tre
  configurazioni; `standardrb` pulito.

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. La prossima issue è **ICH-352** (`[039]`, RC-HOS-5, ErrorScreen con un messaggio d'errore non
   UTF-8), da sola: ha la label `Bug`, non ha la riga «Nella stessa PR» e non è bloccata. Tocca
   `lib/ratacharm/patches.rb` (una patch sul percorso d'errore di `Charming::Runtime`: converte
   solo il testo che l'ErrorScreen mostra, il logger riceve il messaggio originale) e due spec
   `run_app`; non tocca `ansi.rb`. ICH-377 (F6) sta nella stessa classe e ha la stessa label, ma
   chiede un'altra modifica (il `rescue` di `SafeRender`): resta fuori dal gruppo.
3. Proponi all'utente il comando qui sotto e fermati: lo lancia lui. Il branch atteso è
   `bug/ICH-352-fable`.

   ```text
   /trinity:workflow:1_create-worktree master ICH-352 fable
   ```

4. Poi continua nell'ordine di [memory/piano.md](memory/piano.md), da ICH-353.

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
- **SGR dentro un grafema decomposto**: aprire un'issue per il punto 19 di
  [memory/punti-aperti.md](memory/punti-aperti.md) oppure lasciarlo lì.
- **Carattere senza mapping UTF-8**: scrivere il punto 20 di
  [memory/punti-aperti.md](memory/punti-aperti.md) come commento su ICH-353 oppure lasciarlo lì.
