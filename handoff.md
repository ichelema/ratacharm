# Handoff — prossima sessione

Aggiornato il 2026-12-16. Questo file dice solo cosa fare nella prossima sessione. Le regole di
lavoro sono in [CLAUDE.md](CLAUDE.md), la memoria del progetto in
[memory/indice.md](memory/indice.md).

## Stato

- Ultimo merge su `master`: PR #51 (ICH-371, `cd0809f`). Nessuna issue in corso, nessuna PR
  aperta, nessun worktree aperto.
- F5 chiusa. Si apre F6 (ICH-372…ICH-379).
- ICH-722, ICH-712, ICH-672, ICH-667, ICH-632, ICH-641, ICH-714, ICH-715, ICH-716, ICH-718 e
  ICH-721 sono in Backlog, fuori dall'ordine.
- Ultima suite, sul branch della PR #51 (`e622c24`, uguale a `master` dopo il merge): 1415
  esempi, 0 fallimenti nelle tre configurazioni; coverage delle righe 99,88 %; `rubocop` pulito
  (148 file).

## Prossimo passo

1. Se non li hai già fatti, esegui i passi 1–4 di «Come riprendere il lavoro» in
   [CLAUDE.md](CLAUDE.md).
2. La prossima issue è ICH-372 ([059]: inviare al terminale gli escape registrati nel draw, come
   l'Image di Charming in Embed). Ha la label `Bug`, quindi il branch è `bug/ICH-372`; non ha la
   riga «Nella stessa PR»: va da sola. Effort S: una patch su `Runtime#render` in `patches.rb`,
   sul modello di `SafeRender`. Proponi il comando e fermati.

   ```text
   /trinity:workflow:1_create-worktree master ICH-372
   ```

## Decisioni che servono all'utente

- La issue della coda di notifiche, nata dal piano di ICH-371, non è ancora in Linear: il click su
  un Toast che lascia subito il posto a un'altra notifica sullo stesso slot tiene il focus sul
  Toast. L'utente ha chiesto il comando per aprirla il 2026-12-15; chiedi se aprirla con
  `/trinity:workflow:0_create-issue`.
