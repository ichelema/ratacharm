# Indice delle memorie

Memoria di progetto per le sessioni di lavoro su ratacharm. Ogni file tratta un solo tema.
Leggi prima [../RIPRESA.md](../RIPRESA.md) (stato del lavoro), poi solo i file che servono.

| File | Contenuto |
|---|---|
| [ambiente.md](ambiente.md) | Macchine, path, dipendenze, versioni, comandi |
| [decisioni.md](decisioni.md) | Decisioni prese con l'utente, con la motivazione |
| [integrazione-charming.md](integrazione-charming.md) | Contratto tra runtime Charming e ratacharm, insidie note |
| [ratatui-ruby.md](ratatui-ruby.md) | Panic, limiti e stranezze di RatatuiRuby, con le protezioni di ratacharm |
| [bug.md](bug.md) | Bug trovati: causa, stato, correzione |
| [componenti.md](componenti.md) | Catalogo dei componenti e convenzioni comuni |
| [test.md](test.md) | Struttura della suite e harness headless |

## Regole di manutenzione

- Aggiorna il file del tema, non creare duplicati.
- Scrivi solo fatti controllati sul codice o con un test.
- Quando un fatto cambia, correggi la riga: la storia resta in git.
- Memoria esterna: il bank Hindsight `ratacharm` (tag `repo:ratacharm`) contiene i fatti
  d'ambiente. Il repository resta la fonte di verità.
- Issue: si tracciano nel progetto Linear **Ratacharm** (decisione 9 in
  [decisioni.md](decisioni.md)).
