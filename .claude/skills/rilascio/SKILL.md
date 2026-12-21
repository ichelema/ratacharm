---
name: rilascio
description: Regole di ratacharm per il rilascio della gem con trinity:github-pr-release (verifica prima del bump, voci della prima release, file della versione). Usala insieme a trinity:github-pr-release quando l'utente chiede un rilascio, un bump di versione o il tag.
---

# Rilascio di ratacharm

Il flusso è quello della skill `trinity:github-pr-release`. Questo file aggiunge le regole del
progetto ai suoi passi.

- **Verifica** (passo 3): la verifica della regola «Verifica prima della PR» di `CLAUDE.md`.
- **Prima release** (passo 4): il changelog è nato vuoto il 2026-12-13, e i cambi precedenti non
  hanno una voce. Prima del primo bump ricava dalla storia di git le voci di questi cambi, e
  l'utente le approva. Dopo il primo rilascio togli questo punto.
- La versione sta solo in `lib/ratacharm/version.rb`.
