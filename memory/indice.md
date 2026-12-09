# Indice della memoria

Memoria persistente di ratacharm: i fatti durevoli che servono a più sessioni. Ogni file tratta
un solo tema. Leggi questo indice, poi apri solo i file che servono. Le regole d'uso sono in
[CLAUDE.md](../CLAUDE.md), sezione «Memoria del progetto».

| File | Contenuto |
|---|---|
| [piano.md](piano.md) | Obiettivo, avanzamento, fasi F1–F9 della revisione completa, ordine, vincoli e classi di causa delle issue |
| [punti-aperti.md](punti-aperti.md) | Controlli non fatti e difetti sospetti che non sono ancora issue |
| [ambiente.md](ambiente.md) | Macchine, path, dipendenze, versioni, harness (worktree, reviewer, hook), comandi, git |
| [decisioni.md](decisioni.md) | Decisioni prese con l'utente, con la motivazione |
| [integrazione-charming.md](integrazione-charming.md) | Contratto tra runtime Charming e ratacharm, insidie note |
| [ratatui-ruby.md](ratatui-ruby.md) | Panic, limiti e stranezze di RatatuiRuby, con le protezioni di ratacharm |
| [bug.md](bug.md) | Bug trovati: causa, stato, correzione e limiti accettati; righe RC- della revisione completa |
| [componenti.md](componenti.md) | Catalogo dei componenti e convenzioni comuni |
| [test.md](test.md) | Struttura della suite, harness headless, spec per un panic o un draw senza fine |
| [metriche.jsonl](metriche.jsonl) | Metriche delle PR dalla #25, una riga JSON per PR: sessioni, token per modello, review e finding |

Fuori da `memory/`:

- [REPORT_REVIEW.md](../REPORT_REVIEW.md): scenario, prova e correzione di ogni finding della
  revisione completa del 2026-11-06.
- La sezione «Known limits» del [README](../README.md): i limiti dichiarati agli utenti della gem.
- Il bank Hindsight `ratacharm`: vedi [CLAUDE.md](../CLAUDE.md), sezione «Hindsight».
