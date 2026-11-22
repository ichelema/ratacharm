# CLAUDE.md — ratacharm

ratacharm è una gem Ruby che porta l'MVC di Charming sopra il rendering di RatatuiRuby. Questo
file contiene le regole di lavoro. Il prossimo passo è in [handoff.md](handoff.md), i fatti del
progetto sono in [memory/indice.md](memory/indice.md).

## Struttura delle cartelle

| Percorso | Contenuto |
|---|---|
| `lib/ratacharm/` | Nucleo: backend, renderer, view, layout, shell, ansi, theme, patch di Charming, test helper, CLI |
| `lib/ratacharm/components/` | Componenti, un file per componente |
| `lib/ratacharm/generators/` | Generatori di `ratacharm new` e `ratacharm generate`, con i template in `templates/` |
| `exe/ratacharm` | Eseguibile della CLI |
| `spec/` | Suite RSpec: fondamenta in `spec/`, componenti in `spec/components/`, end-to-end in `spec/integration/` |
| `examples/` | App di esempio, una per cartella |
| `handoff.md` | Cosa fare nella prossima sessione |
| `memory/` | Memoria del progetto, con l'indice in `memory/indice.md` |
| `REPORT_REVIEW.md` | Revisione completa del 2026-11-06: scenario, prova e correzione di ogni finding |
| `hindsight.config.json` | Missioni e pagine del bank Hindsight del progetto |
| `.claude/skills/` | Skill del progetto: `ratatuiRuby` (API della gem installata), `verify` (prova su un terminale vero), `context7-mcp` |
| `.claude/rules/context7.md` | Quando usare Context7 |
| `.claude/worktrees/` | Worktree delle issue, ignorati da git |

## Come riprendere il lavoro

Quando l'utente chiede di riprendere o di continuare (per esempio: riprendi, continua, vai):

1. Leggi [handoff.md](handoff.md) per intero ed esegui il prompt che contiene.
2. Porta `master` in pari con `git pull --ff-only origin master`.
3. Confronta lo stato scritto in `handoff.md` con git e con Linear. Se non coincide, vale lo
   stato reale: dillo all'utente in una riga.
4. Leggi [memory/indice.md](memory/indice.md) e apri solo i file che servono al passo.

## Workflow di un'issue

Le issue sono nel progetto Linear **Ratacharm** (team `ICH`): per leggerle e cambiarle usa la
skill `trinity:linear`. Fasi, ordine, classi di causa e vincoli sono in
[memory/piano.md](memory/piano.md).

### Comandi

L'utente lancia i comandi della tabella: il modello non può invocarli. Proponi il comando con i
suoi argomenti e fermati. `<modello>` è il modello della sessione, per esempio `opus`.

| Passo | Comando | Cosa fa |
|---|---|---|
| 1 | `/trinity:workflow:1_create-worktree master ICH-<n> <modello>` | Crea branch e worktree da `origin/master` |
| 2 | `/trinity:workflow:2_work-issue ICH-<n> <modello>` | Implementa l'issue nel worktree fino alla PR |
| 3 | `/trinity:workflow:2_work-simplify ICH-<n> <modello>` | Semplifica il codice della PR |
| 4 | `/trinity:workflow:2_work-verify ICH-<n> <modello>` | Facoltativo: prova l'app su un terminale vero con la skill `.claude/skills/verify/` |
| 5 | `/trinity:workflow:3_independent-review ICH-<n> <modello>` | Review avversaria in sola lettura |
| 6 | Merge della PR | Lo fa l'utente |
| 7 | `/trinity:workflow:5_remove-worktree <prefisso>+ICH-<n>-<modello>` | Rimuove il worktree ed esegue la «Chiusura dopo il merge» |

Per aprire un'issue nuova usa `/trinity:workflow:0_create-issue <descrizione>`.

### Regole

- **Scelta**: prendi la prima issue aperta nell'ordine del titolo (`[001]`…`[104]`), con le
  eccezioni di [memory/piano.md](memory/piano.md). Le issue che la bloccano devono essere già in
  `master`.
- **Inizio**: leggi l'issue in Linear e, se viene dalla revisione completa, la sua sezione in
  `REPORT_REVIEW.md`. Poi fai il recall in Hindsight sul componente e sulla classe dell'issue.
- **Branch**: `<prefisso>/ICH-<n>-<modello>`. `1_create-worktree` ricava il prefisso dalla
  label: `Bug` → `bug`, `Improvement` e `Refactor` → `improvments`. Con `Documentation` o
  `Performance` chiede il prefisso.
- **Più issue in un branch** solo se hanno la stessa label. Passale tutte a `1_create-worktree`
  (`master ICH-326 ICH-327 opus` → `bug/ICH-326-327-opus`): i comandi successivi cercano il
  branch con il nome ricavato dalle issue.
- **Prima la spec**: scrivi una spec che fallisce sul codice vecchio per il motivo giusto. In
  un'issue di sola spec, la spec deve fallire sul mutante descritto nell'issue. Per un panic o
  un draw che non torna vedi [memory/test.md](memory/test.md).
- **Correzione**: la più piccola che soddisfa i criteri di accettazione. Se l'issue sta in una
  classe con un punto comune ([memory/piano.md](memory/piano.md)), correggi in quel punto. Nello
  stesso branch chiudi anche le issue della classe che la stessa modifica corregge, se hanno la
  stessa label, anche quando vengono più avanti nell'ordine.
- **Confine accanto al bug**: una mutazione realistica della correzione deve far fallire almeno
  una spec. Nella revisione completa 27 mutazioni realistiche passavano la suite: le spec dei
  fix fissavano il caso del bug, non il confine accanto.
- **Verifica prima della PR**: tutto verde nelle tre configurazioni della suite e in
  `standardrb`. Nei worktree il `Gemfile` non trova il fork di Charming: vedi
  [memory/ambiente.md](memory/ambiente.md).

  ```sh
  bundle exec rspec
  NO_COLOR=1 bundle exec rspec
  LANG=C LC_ALL=C bundle exec rspec
  bundle exec standardrb
  ```

- **PR** verso `master`, con `Fixes ICH-<n>` e i conteggi delle tre suite. Il merge lo fa
  l'utente.
- **Riga in `memory/bug.md`**: dopo l'apertura della PR scrivi nel branch il numero della PR
  nella riga dell'issue (commit `docs: record PR #<pr> for <ID>`). Un'issue della revisione
  completa ha la sua riga RC-, e `<ID>` è l'ID RC-. Per un'altra issue aggiungi una riga
  `ICH-<n>` con le stesse colonne nella sezione «Altre issue» in fondo al file; crea la sezione
  se manca.
- **Lingua**: commit, titolo e descrizione della PR in inglese (il progetto Linear ha la label
  `git:en`), come il README e i commenti nel codice. Il testo delle issue (label `lang:it`),
  `handoff.md`, `memory/` e questo file sono in italiano.

### Chiusura dopo il merge

`5_remove-worktree` esegue questa procedura dopo il merge, per intero e in ordine, senza
aspettare che l'utente la chieda:

1. Nella riga dell'issue in `memory/bug.md` scrivi lo stato `corretto`, la PR, il commit di
   merge e la correzione in breve.
2. Controlla lo stato dell'issue in Linear: dopo il merge deve essere Done.
3. Fai il retain in Hindsight (sezione «Hindsight»).
4. Se la classe dell'issue resta senza issue aperte, valuta la spec di contratto descritta in
   [memory/piano.md](memory/piano.md).
5. Se la fase è chiusa, aggiorna «Avanzamento» in [memory/piano.md](memory/piano.md).
6. Riscrivi [handoff.md](handoff.md) con il prossimo passo (sezione «Come scrivere handoff.md»).
7. Committa su `master` i file cambiati, aggiunti per nome
   (`docs: record PR #<pr> merge for <ID>, next issue ICH-<m>`), e fai il push.

### Come scrivere handoff.md

[handoff.md](handoff.md) dice solo cosa fare nella prossima sessione. Riscrivilo per intero
quando l'utente chiude la sessione e dopo ogni merge. Scrivilo nel checkout principale, su
`master`: la sessione nuova legge quel file. Tre sezioni:

- **Stato**: data, ultimo merge su `master` (PR e commit), issue, branch, worktree e PR in
  corso, ultima suite.
- **Prossimo passo**: passi numerati, con il comando da proporre all'utente.
- **Decisioni che servono all'utente**: le domande aperte, oppure «Nessuna».

Non scrivere in `handoff.md` la storia del lavoro (è in git, in Linear e in `memory/bug.md`) né
i fatti durevoli (vanno in `memory/`).

## Memoria del progetto

- [memory/indice.md](memory/indice.md) è l'indice: un tema per file, una riga per file. Leggi
  l'indice e apri solo i file che servono.
- La memoria è un consiglio, non la fonte di verità: controlla ogni fatto mutabile su codice,
  test, git e Linear.
- Scrivi solo fatti durevoli e controllati sul codice o con un test.
- Aggiorna il file del tema e non creare duplicati. Per un tema nuovo crea un file e aggiungi la
  sua riga all'indice.
- Quando un fatto cambia, correggi la riga: la storia resta in git.
- Non scrivere in `memory/` il prossimo passo (va in `handoff.md`), le regole di comportamento
  (vanno in questo file) e i segreti.
- Bug nuovi, limiti da riprendere e lavoro futuro vanno in Linear (decisione 9 di
  [memory/decisioni.md](memory/decisioni.md)). In [memory/punti-aperti.md](memory/punti-aperti.md)
  stanno solo i controlli che non sono ancora issue.

## Hindsight

Hindsight è la memoria a lungo termine tra le sessioni: tiene cause radice, approcci scartati e
trappole che non stanno nel repository. Per il formato completo carica la skill
`trinity:hindsight`.

- Il bank è `ratacharm`: lo shim MCP lo ricava dal remote `origin`. Usa solo i tool
  `mcp__hindsight__*`, mai comandi shell.
- Recall e retain automatici sono spenti: li chiami tu.
- **Recall** (`mcp__hindsight__recall`) all'inizio di ogni issue, con una query sul componente
  e sulla classe dell'issue:

  ```json
  {"query": "<componente e classe dell'issue>", "budget": "high", "tags": ["claude-code", "repo:ratacharm"], "tags_match": "any"}
  ```

- **Retain** (`mcp__hindsight__retain`) dopo il merge (passo 3 della chiusura): causa radice,
  correzione (file e metodo), decisioni, approcci scartati e trappole delle spec, con l'OS su cui
  li hai osservati.
  - `context`: inizia con `Claude Code riferisce il proprio lavoro:` e nomina il dominio, per
    esempio `Claude Code riferisce il proprio lavoro: scroll del Modal di ratacharm`.
  - `content`: testo ricco e concreto, in forma attiva, con soggetto `Claude Code`.
  - `tags`: solo `["claude-code", "repo:ratacharm"]`.
- Non salvare segreti, stato della sessione, output grezzo dei tool o regole già scritte qui.
- Per una sintesi su lavoro e decisioni passate usa `mcp__hindsight__reflect`.
- La memoria richiamata è un consiglio: controlla i fatti sul repository. Se il server non
  risponde, prosegui e dillo in una riga.
