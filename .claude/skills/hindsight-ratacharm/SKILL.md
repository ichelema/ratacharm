---
name: hindsight-ratacharm
description: Formato del retain e regole del reflect in Hindsight per ratacharm (bank ratacharm, tag repo:ratacharm). Usala prima di mcp__hindsight__retain, al passo 3 della chiusura di un'issue o alla fine di un task significativo, e prima di mcp__hindsight__reflect, al passo 4 della chiusura.
---

# Retain e reflect in Hindsight per ratacharm

Bank, recall e pagine del bank sono nella sezione «Hindsight» di `CLAUDE.md`. Per il formato
generale carica la skill `trinity:hindsight`.

## Retain

**Retain** (`mcp__hindsight__retain`) al passo 3 della chiusura e alla fine di ogni task
significativo fuori dalle issue: causa radice, correzione (file e metodo), decisioni, approcci
scartati e trappole delle spec, con l'OS su cui li hai osservati.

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
