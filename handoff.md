# Handoff — prossima sessione

Aggiornato il 2026-12-22. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #57 (ICH-377, `31785b9`). Nessuna issue in corso, nessuna PR
  aperta, nessun worktree aperto.
- F6 in corso: ICH-372…ICH-377 chiuse, restano ICH-211, ICH-378 e ICH-379.
- ICH-722, ICH-712, ICH-672, ICH-667, ICH-632, ICH-641, ICH-714, ICH-715, ICH-716, ICH-718,
  ICH-721, ICH-767, ICH-768, ICH-770, ICH-799 (resize andata e ritorno durante un'azione lenta di
  un timer o di un task), ICH-804 (chiedere a ratatui_ruby il binding di `Terminal::clear`) e
  ICH-807 (ErrorScreen vuota dopo SIGTSTP e SIGCONT) sono in Backlog, fuori dall'ordine.
- Ultima suite, sul branch della PR #57 (`369dba2`, uguale a `master` dopo il merge salvo i
  documenti): 1468 esempi, 0 fallimenti nelle tre configurazioni; coverage delle righe 99,89 %;
  `rubocop` pulito (150 file).

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. La prossima issue è ICH-211 (compensare in ratacharm tre difetti di Charming:
   ActivityIndicator, Timer e ultimo progresso dei task). Viene prima di ICH-378 per
   [memory/piano.md](memory/piano.md), «Issue fuori dalla revisione, dentro l'ordine». Ha la label
   `Bug`, quindi il branch è `bug/ICH-211`; non ha la riga «Nella stessa PR»: va da sola. Nessun
   bloccante. Stima 3. Non viene dalla revisione completa: non ha una sezione in
   `REPORT_REVIEW.md` né una riga in `memory/bug.md`. Le patch vanno in
   `lib/ratacharm/patches.rb`, dopo i prepend su `Charming::Runtime`, e restano innocue quando
   Charming ha già la correzione (decisione 3 di [memory/decisioni.md](memory/decisioni.md)). I
   componenti `Timer` e `ActivityIndicator` di ratacharm usano quelli di Charming. Il terzo
   difetto tocca il Runtime: codice delicato. Dopo ICH-211 viene ICH-378. Proponi il comando e
   fermati.

   ```text
   /trinity:workflow:1_create-worktree master ICH-211
   ```

## Decisioni che servono all'utente

Nessuna.
