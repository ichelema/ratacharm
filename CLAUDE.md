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

1. Controlla di essere nel checkout principale su `master`. Se sei su un altro branch, fermati
   e chiedi all'utente.
2. Porta `master` in pari con `git pull --ff-only origin master`.
3. Leggi [handoff.md](handoff.md) per intero. Confronta lo stato che descrive con git e con
   Linear: se non coincide, vale lo stato reale; dillo all'utente in una riga.
4. Leggi [memory/indice.md](memory/indice.md) e apri solo i file che servono al passo.
5. Esegui il «Prossimo passo» di `handoff.md`.

## Workflow di un'issue

Le issue sono nel progetto Linear **Ratacharm** (team `ICH`): per leggerle e cambiarle usa la
skill `trinity:linear`. Fasi, ordine, classi di causa e vincoli sono in
[memory/piano.md](memory/piano.md).

### Comandi

L'utente lancia i comandi della tabella: il modello non può invocarli. Proponi il comando con i
suoi argomenti e fermati.

| Passo | Comando | Cosa fa |
|---|---|---|
| 1 | `/trinity:workflow:1_create-worktree master ICH-<n>` | Crea branch e worktree da `origin/master` |
| 2 | `/trinity:workflow:2_work-issue ICH-<n>` | Implementa l'issue nel worktree fino alla PR |
| 3 | `/trinity:workflow:2_work-simplify ICH-<n>` | Semplifica il codice della PR |
| 4 | `/trinity:workflow:2_work-verify ICH-<n>` | Facoltativo: prova l'app su un terminale vero con la skill `.claude/skills/verify/` |
| 5 | `/trinity:workflow:3_independent-review ICH-<n>` | Review avversaria in sola lettura |
| 6 | Merge della PR | Lo fa l'utente |
| 7 | `/trinity:workflow:5_remove-worktree <worktree>` | Rimuove il worktree creato allo step 1 (per esempio `bug+ICH-326-327`) ed esegue la «Chiusura dopo il merge» |

Per aprire un'issue nuova usa `/trinity:workflow:0_create-issue <descrizione>`.

### Regole

- **Scelta**: prendi la prima issue aperta nell'ordine del titolo (`[001]`…`[104]`), con le
  eccezioni di [memory/piano.md](memory/piano.md). Le issue che la bloccano devono essere già in
  `master`.
- **Inizio**: leggi l'issue in Linear e, se viene dalla revisione completa, la sua sezione in
  `REPORT_REVIEW.md`. Poi fai il recall in Hindsight sul componente e sulla classe dell'issue.
- **Memoria nel piano**: il piano di `2_work-issue` ha una sezione «Memoria consultata». Contiene:
  - la query del recall (regola «Inizio») e i fatti utili trovati, con la data, oppure «nessun
    fatto utile». Vale anche un recall fatto prima nella stessa sessione, se la query copriva le
    issue;
  - i file di `memory/` aperti e cosa dicono per queste issue: la riga dell'issue in
    [memory/bug.md](memory/bug.md), se c'è; [memory/test.md](memory/test.md) quando la spec deve
    fermare un panic o un draw senza fine; [memory/ratatui-ruby.md](memory/ratatui-ruby.md) e
    [memory/integrazione-charming.md](memory/integrazione-charming.md) quando l'issue tocca
    RatatuiRuby o il runtime Charming;
  - le pagine del bank che toccano l'issue, di solito «Decisions» e «Conventions» (sezione
    «Hindsight», «Pagine»).

  Copia questi fatti nel prompt dei subagenti: i subagenti non leggono Hindsight.
- **Prima di una domanda all'utente**: cerca la risposta in
  [memory/decisioni.md](memory/decisioni.md), nella pagina «Decisions» del bank e con un recall
  sul tema della domanda. Se una decisione registrata risponde già per questo caso, applicala e
  dillo all'utente in una riga, con la fonte. Se la memoria non risponde, o il caso è diverso da
  quello deciso, chiedi e scrivi nella domanda cosa hai trovato, oppure «niente in memoria». Le
  domande che una regola di questo file impone, per esempio prima di chiudere un'issue scoperta
  durante il lavoro, restano domande.
- **Branch**: `<prefisso>/ICH-<n>`. `1_create-worktree` sceglie il prefisso dal tipo
  dell'issue: bug → `bug`, miglioramento o refactoring → `improvments`. Usa la label solo se il
  tipo manca. Chiede il prefisso quando né il tipo né la label lo indicano, per esempio con
  `Documentation` o `Performance`. Il nome esatto lo conferma lo step 1.
- **Più issue in un branch** solo se hanno la stessa label. È una regola del progetto, più
  stretta del comando, che chiede solo lo stesso prefisso. Eccezione: issue della stessa classe
  di [memory/piano.md](memory/piano.md) che si citano a vicenda nella riga «Nella stessa PR»
  vanno nello stesso branch anche con label diverse. Il prefisso segue la label della
  maggioranza, `bug` a parità: allo step 1 usalo senza chiedere. Decidi il gruppo prima dello
  step 1: parti dalla riga «Nella stessa PR» nella sezione «Collegamenti» di ogni issue. Passa lo stesso
  elenco di issue a ogni comando (`master ICH-326 ICH-327` → `bug/ICH-326-327`): i
  comandi successivi cercano il branch con il nome ricavato dalle issue.
- **Prima la spec**: scrivi una spec che fallisce sul codice vecchio per il motivo giusto. In
  un'issue di sola spec, la spec deve fallire sul mutante descritto nell'issue. Per un panic o
  un draw che non torna vedi [memory/test.md](memory/test.md).
- **Correzione**: la più piccola che soddisfa i criteri di accettazione. Se l'issue sta in una
  classe con un punto comune ([memory/piano.md](memory/piano.md)), correggi in quel punto. Se
  la stessa modifica corregge altre issue della classe con la stessa label, anche più avanti
  nell'ordine, mettile nel gruppo prima dello step 1. Se lo scopri durante il lavoro, non
  chiuderle in silenzio: chiedi all'utente.
- **Confine accanto al bug**: una mutazione realistica della correzione deve far fallire almeno
  una spec. Nella revisione completa 27 mutazioni realistiche passavano la suite: le spec dei
  fix fissavano il caso del bug, non il confine accanto.
- **Mutanti nel piano**: il piano di `2_work-issue` ha una sezione «Mutanti», con le mutazioni
  realistiche di ogni correzione, almeno una per lato del confine, nel formato YAML di
  `bin/mutate` (`id`, `file`, `from`, `to`, `specs`). Dopo l'implementazione eseguile con
  `bin/mutate <file>.yml`, con il file nello scratchpad. Un mutante sopravvissuto diventa una
  spec, oppure una riga nella PR che spiega perché è equivalente. La PR riporta i mutanti
  fermati sul totale.
- **Verifica prima della PR**: tutto verde nelle tre configurazioni della suite e in
  `standardrb`. In un worktree senza `Gemfile.lock` esegui prima `bundle install --local`:
  vedi [memory/ambiente.md](memory/ambiente.md).

  ```sh
  bundle exec rspec
  NO_COLOR=1 bundle exec rspec
  LANG=C LC_ALL=C bundle exec rspec
  bundle exec standardrb
  ```

- **Fallimento inatteso**: quando una spec, una delle tre configurazioni della suite o
  `standardrb` falliscono per un motivo che il diff non spiega, prima del debug apri
  [memory/punti-aperti.md](memory/punti-aperti.md), [memory/test.md](memory/test.md) e, per un
  panic o un errore di RatatuiRuby, [memory/ratatui-ruby.md](memory/ratatui-ruby.md). Poi fai un
  recall sul sintomo (nome della spec, messaggio d'errore, configurazione). Se il fallimento è
  già noto, segui quello che dice la memoria.
- **PR** verso `master`, con un `Fixes ICH-<n>` per ogni issue, ognuno sulla sua riga, e i
  conteggi delle tre suite. Il merge lo fa l'utente.
- **Riga in `memory/bug.md`**: dopo l'apertura della PR scrivi nel branch il numero della PR
  nella riga di ogni issue (commit `docs: record PR #<pr> for <ID>`). Un'issue della revisione
  completa ha la sua riga RC-, e `<ID>` è l'ID RC-. Per un'altra issue aggiungi una riga
  `ICH-<n>` con le stesse colonne nella sezione «Altre issue» in fondo al file; crea la sezione
  se manca.
- **Lingua**: commit, titolo e descrizione della PR in inglese (il progetto Linear ha la label
  `git:en`), come il README e i commenti nel codice. Il testo delle issue (label `lang:it`),
  `handoff.md`, `memory/` e questo file sono in italiano.

### Chiusura dopo il merge

`5_remove-worktree` esegue questa procedura dopo il merge, per intero e in ordine, senza
aspettare che l'utente la chieda. Prima di scrivere, controlla che il checkout principale sia su
`master`, allineato a `origin/master`, e che i file da toccare non abbiano modifiche. Se una
condizione manca, non scrivere e non committare: segnala all'utente che la chiusura resta da
fare.

1. Per ogni issue della PR, nella sua riga in `memory/bug.md` scrivi lo stato `corretto`, la
   PR, il commit di merge e la correzione in breve.
2. Controlla lo stato di ogni issue in Linear: dopo il merge deve essere Done.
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
- **Prossimo passo**: passi numerati, con il comando da proporre all'utente. Il primo passo
  rimanda ai passi 1–4 di «Come riprendere il lavoro».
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
  stanno solo i controlli che non sono ancora issue. Quando un punto diventa issue o si chiude,
  rimuovi la sua voce.

## Hindsight

Hindsight è la memoria a lungo termine tra le sessioni: tiene cause radice, approcci scartati e
trappole che non stanno nel repository. Per il formato completo carica la skill
`trinity:hindsight`.

- Il bank è `ratacharm`: lo shim MCP lo ricava dal remote `origin`. Usa i tool
  `mcp__hindsight__*`, non comandi shell. L'unica eccezione è la lettura completa di un periodo
  con `curl` in GET, descritta nella skill.
- Recall e retain automatici sono spenti: li chiami tu.
- **Recall** (`mcp__hindsight__recall`) all'inizio di ogni issue, con una query sul componente
  e sulla classe dell'issue. Il piano di `2_work-issue` ne riporta l'esito (regola «Memoria nel
  piano»):

  ```json
  {"query": "<componente e classe dell'issue>", "budget": "high", "tags": ["claude-code", "repo:ratacharm"], "tags_match": "any"}
  ```

  Fai un recall anche prima di una domanda all'utente e davanti a un fallimento inatteso (regole
  «Prima di una domanda all'utente» e «Fallimento inatteso»), con una query sul tema della
  domanda o sul sintomo.

- **Pagine**: all'avvio l'hook mostra solo «Apprendimenti ricorrenti e criticità». Le altre
  pagine del bank («Decisions», «Conventions», «Components», «Concepts», «Feature Work») si
  leggono con `mcp__hindsight__search_pages`, con una query sul tema, e poi con
  `mcp__hindsight__get_page` sull'id trovato. È testo già sintetizzato, senza chiamate LLM: come
  il recall, è un consiglio da controllare sul codice.

- **Retain** (`mcp__hindsight__retain`) dopo il merge (passo 3 della chiusura): causa radice,
  correzione (file e metodo), decisioni, approcci scartati e trappole delle spec, con l'OS su cui
  li hai osservati.
  - `context`: una sola riga, che inizia con `Claude Code riferisce il proprio lavoro:` e nomina
    il dominio, per esempio `Claude Code riferisce il proprio lavoro: scroll del Modal di
    ratacharm`.
  - `content`: testo ricco e concreto, in forma attiva, con soggetto `Claude Code`.
  - `tags`: `["claude-code", "repo:ratacharm"]`. Aggiungi `branch:<nome>` solo per un fatto
    valido su un solo branch; per un fatto valido in tutti i progetti usa solo `claude-code`.
    Nessun altro tag.
- Non salvare segreti, stato della sessione, output grezzo dei tool o regole già scritte qui.
- **Reflect** (`mcp__hindsight__reflect`) solo al passo 4 della chiusura, quando una classe resta
  senza issue aperte e valuti la spec di contratto: mette insieme cause radice, correzioni e
  confini delle issue della classe. Costa una decina di chiamate LLM: per un fatto singolo
  bastano recall e pagine.
- La memoria richiamata è un consiglio: controlla i fatti sul repository. Se il server non
  risponde, prosegui e dillo in una riga.
