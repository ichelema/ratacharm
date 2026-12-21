---
name: chiusura-issue
description: Procedura di ratacharm dopo il merge della PR di un'issue («Chiusura dopo il merge») e regole per riscrivere handoff.md. Usala in /trinity:workflow:5_remove-worktree, quando l'utente chiede di chiudere un'issue o di controllarne la chiusura, e quando l'utente chiude la sessione.
---

# Chiusura di un'issue e handoff.md

I percorsi sono dalla radice del repository.

## Chiusura dopo il merge

`5_remove-worktree` esegue questa procedura dopo il merge, per intero e in ordine, senza
aspettare che l'utente la chieda. Prima di scrivere, controlla che il checkout principale sia su
`master`, allineato a `origin/master`, e che i file da toccare non abbiano modifiche. Se una
condizione manca, non scrivere e non committare: segnala all'utente che la chiusura resta da
fare.

1. Per ogni issue della PR togli la sua riga da `memory/bug.md` e la sua voce dagli elenchi di
   issue aperte di `memory/piano.md`, se ci sono. Se la correzione lascia un limite accettato che
   non è già nel README, in Linear o in un altro file di `memory/`, scrivilo in «Limiti
   accettati» di `memory/bug.md` con l'ID dell'issue. PR, merge, causa e correzione vanno nel
   retain del passo 3.
2. Controlla lo stato di ogni issue in Linear: dopo il merge deve essere Done. Nella stessa
   richiesta chiedi le issue aperte del progetto con la label `Improvement` o `Performance`:
   servono al passo 3.
3. Fai il retain in Hindsight, con il formato di `.claude/skills/hindsight-ratacharm/SKILL.md`,
   compreso il paragrafo «Stato del lavoro».
4. Se la classe dell'issue resta senza issue aperte, valuta la spec di contratto descritta in
   `memory/piano.md` (reflect: `.claude/skills/hindsight-ratacharm/SKILL.md`).
5. Se la fase è chiusa, aggiorna «Avanzamento» in `memory/piano.md`.
6. Riscrivi `handoff.md` con il prossimo passo (sezione «Come scrivere handoff.md» qui sotto).
7. Committa su `master` i file cambiati, aggiunti per nome
   (`docs: record PR #<pr> merge for <ID>, next issue ICH-<m>`), e fai il push.

## Come scrivere handoff.md

`handoff.md` dice solo cosa fare nella prossima sessione. Riscrivilo per intero quando l'utente
chiude la sessione e dopo ogni merge. Scrivilo nel checkout principale, su `master`: la sessione
nuova legge quel file. Tre sezioni:

- **Stato**: data, ultimo merge su `master` (PR e commit), issue, branch, worktree e PR in
  corso, ultima suite.
- **Prossimo passo**: passi numerati, con il comando da proporre all'utente. Il primo passo
  rimanda ai passi 1–4 di «Come riprendere il lavoro» in `CLAUDE.md`.
- **Decisioni che servono all'utente**: le domande aperte, oppure «Nessuna».

Non scrivere in `handoff.md` la storia del lavoro (è in git, in Linear e in Hindsight) né
i fatti durevoli (vanno in `memory/`).
