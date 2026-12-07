---
name: chiusura-issue
description: Procedura di ratacharm dopo il merge della PR di un'issue («Chiusura dopo il merge»), regole per riscrivere handoff.md e formato del retain e del reflect in Hindsight. Usala in /trinity:workflow:5_remove-worktree, quando l'utente chiede di chiudere un'issue o di controllarne la chiusura, e quando l'utente chiude la sessione.
---

# Chiusura di un'issue e handoff.md

I percorsi sono dalla radice del repository. Bank, recall e pagine di Hindsight sono nella sezione
«Hindsight» di `CLAUDE.md`.

## Chiusura dopo il merge

`5_remove-worktree` esegue questa procedura dopo il merge, per intero e in ordine, senza
aspettare che l'utente la chieda. Prima di scrivere, controlla che il checkout principale sia su
`master`, allineato a `origin/master`, e che i file da toccare non abbiano modifiche. Se una
condizione manca, non scrivere e non committare: segnala all'utente che la chiusura resta da
fare.

1. Per ogni issue della PR, nella sua riga in `memory/bug.md` scrivi lo stato `corretto`, la
   PR, il commit di merge e la correzione in breve.
2. Controlla lo stato di ogni issue in Linear: dopo il merge deve essere Done.
3. Fai il retain in Hindsight (sezione «Retain» qui sotto).
4. Se la classe dell'issue resta senza issue aperte, valuta la spec di contratto descritta in
   `memory/piano.md` (sezione «Reflect» qui sotto).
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

Non scrivere in `handoff.md` la storia del lavoro (è in git, in Linear e in `memory/bug.md`) né
i fatti durevoli (vanno in `memory/`).

## Retain

**Retain** (`mcp__hindsight__retain`) dopo il merge (passo 3 della chiusura): causa radice,
correzione (file e metodo), decisioni, approcci scartati e trappole delle spec, con l'OS su cui
li hai osservati.

- `context`: una sola riga, che inizia con `Claude Code riferisce il proprio lavoro:` e nomina
  il dominio, per esempio `Claude Code riferisce il proprio lavoro: scroll del Modal di
  ratacharm`.
- `content`: testo ricco e concreto, in forma attiva, con soggetto `Claude Code`.
- `tags`: `["claude-code", "repo:ratacharm"]`. Aggiungi `branch:<nome>` solo per un fatto
  valido su un solo branch; per un fatto valido in tutti i progetti usa solo `claude-code`.
  Nessun altro tag.

Non salvare segreti, stato della sessione, output grezzo dei tool o regole già scritte in
`CLAUDE.md`.

## Reflect

**Reflect** (`mcp__hindsight__reflect`) solo al passo 4 della chiusura, quando una classe resta
senza issue aperte e valuti la spec di contratto: mette insieme cause radice, correzioni e
confini delle issue della classe. Costa una decina di chiamate LLM: per un fatto singolo
bastano recall e pagine.
