# Handoff — prossima sessione

Aggiornato il 2026-12-03. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #34 (ICH-352, `babf928`). Nessuna issue in corso, nessuna PR
  aperta.
- Nessun worktree aperto. ICH-632 e ICH-641 sono in Backlog, fuori dall'ordine.
- Fase F4 in corso: restano ICH-353…ICH-355, tutte in Backlog.
- Ultima suite, sul branch della PR #34 (`043ee50`): 1215 esempi, 0 fallimenti nelle tre
  configurazioni; `standardrb` pulito.

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. La prossima issue è **ICH-353** (`[040]`, RC-HOS-3, `Ansi.utf8` converte anche ISO-8859-1,
   Windows-1252 e Shift_JIS), da sola: ha la label `Bug`, non ha la riga «Nella stessa PR» e
   non è bloccata. Tocca `lib/ratacharm/ansi.rb` (`Ansi.utf8`) e cambia il testo che arriva a
   tutti i componenti: l'issue chiede spec con ISO-8859-1 e Windows-1252 per Select, Tree,
   Sidebar, StatusBar, TextInput e TextArea. ICH-388 e ICH-389 stanno nella stessa classe e
   hanno la stessa label, ma le loro correzioni proposte sono `.to_s` nei componenti
   (`form.rb:260`, `sidebar.rb:31`): la modifica di `Ansi.utf8` non le chiude, quindi restano
   fuori dal gruppo.
3. Proponi all'utente il comando qui sotto e fermati: lo lancia lui. Il branch atteso è
   `bug/ICH-353-fable`.

   ```text
   /trinity:workflow:1_create-worktree master ICH-353 fable
   ```

4. Poi continua nell'ordine di [memory/piano.md](memory/piano.md), da ICH-354.

## Decisioni che servono all'utente

- **ICH-641**: quando lavorarla. È nata dal piano di ICH-352 e non ha un posto nell'ordine di
  [memory/piano.md](memory/piano.md).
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
- **Carattere senza mapping UTF-8**: scrivere il punto 20 di
  [memory/punti-aperti.md](memory/punti-aperti.md) come commento su ICH-353 oppure lasciarlo lì.
  Conviene deciderlo prima del piano di ICH-353.
