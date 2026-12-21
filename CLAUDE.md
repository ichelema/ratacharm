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
| `bin/mutate` | Verifica dei mutanti YAML definiti nel piano (regola «Mutanti nel piano») |
| `spec/` | Suite RSpec: fondamenta in `spec/`, componenti in `spec/components/`, end-to-end in `spec/integration/`, helper in `spec/support/` |
| `examples/` | App di esempio, una per cartella |
| `handoff.md` | Cosa fare nella prossima sessione |
| `memory/` | Memoria del progetto, con l'indice in `memory/indice.md` |
| `REPORT_REVIEW.md` | Revisione completa del 2026-11-06: scenario, prova e correzione di ogni finding |
| `CHANGELOG.md` | Cambi visibili per chi usa la gem: le voci stanno in `[Unreleased]` fino al rilascio (sezione «Rilascio») |
| `hindsight.config.json` | Missioni e pagine del bank Hindsight del progetto |
| `.claude/skills/` | Skill del progetto: `ratatuiRuby` (API della gem installata), `verify` (terminale headless `rcvt` su `libghostty-vt`), `chiusura-issue` (chiusura dopo il merge e `handoff.md`), `hindsight-ratacharm` (retain e reflect), `context7-mcp` |
| `.claude/rules/context7.md` | Quando usare Context7 |
| `.claude/worktrees/` | Worktree delle issue e delle review (`review+…`), ignorati da git |

## Come riprendere il lavoro

Quando l'utente chiede di riprendere:

1. Controlla di essere nel checkout principale su `master`. Se sei su un altro branch o in un
   worktree, fermati e chiedi all'utente.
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
suoi argomenti in un blocco di codice e fermati.

| Passo | Comando | Cosa fa |
|---|---|---|
| 1 | `/trinity:workflow:1_create-worktree master <ID...>` | Crea branch e worktree da `origin/master` |
| 2 | `/trinity:workflow:2_work-issue <ID...>` | Implementa le issue nel worktree fino alla PR |
| 3 | `/trinity:workflow:2_work-simplify <ID...>` | Semplifica il codice della PR |
| 4 | `/trinity:workflow:2_work-verify <ID...>` | Facoltativo: prova l'app sul terminale headless `rcvt` (skill `.claude/skills/verify/`) |
| 5 | `/trinity:workflow:3_independent-review <ID...> model=<reviewer> verify=<verify>` | Review avversaria in sola lettura: di solito `model=fable-high verify=deepseek` (l'ex `soft`), per modifiche più delicate `model=fable-xhigh verify=gpt-sol-high` (l'ex `hard`) |
| 6 | `/trinity:workflow:4_review-fix-loop <ID...> [round=N] [model=…] [model2=…] [lastcheck=…]` | In alternativa: due review in parallelo e fix in al massimo 3 round (o `round=N`, da 1 a 5); gli argomenti facoltativi cambiano i modelli delle due review e del round finale sul diff dei fix |
| 7 | Merge della PR | Lo fa l'utente, con tre suite verdi, `rubocop` pulito e nessun BLOCKER/HIGH aperto |
| 8 | `/trinity:workflow:5_remove-worktree <worktree>` | Rimuove il worktree creato allo step 1 (per esempio `bug+ICH-326-327`) ed esegue la chiusura di `.claude/skills/chiusura-issue/SKILL.md` |

Per aprire un'issue nuova usa `/trinity:workflow:0_create-issue <descrizione>`.

### Regole

- **Scelta**: prendi la prima issue aperta nell'ordine del titolo (`[001]`…`[104]`), con le
  eccezioni di [memory/piano.md](memory/piano.md). Le issue che la bloccano devono essere già in
  `master`.
- **Inizio**: all'avvio di `2_work-issue`, leggi l'issue in Linear e, se viene dalla revisione
  completa, la sua sezione in `REPORT_REVIEW.md`. Poi fai il recall in Hindsight sul componente e
  sulla classe dell'issue (non farlo nel turno che propone solo `1_create-worktree`).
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
  step 1: parti dalla riga «Nella stessa PR» nella sezione «Collegamenti» di ogni issue. Passa lo
  stesso elenco di issue nello stesso ordine al passo 1 (`master ICH-326 ICH-327` →
  `bug/ICH-326-327`) e ai passi di lavoro e review (`ICH-326 ICH-327`), che ricavano il branch da
  quell'elenco; `5_remove-worktree` usa invece il nome del worktree (`bug+ICH-326-327`).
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
- **Implementazione con `implementer`** (prevale sulla sezione «Implementazione» di `2_work-issue`):
  in `2_work-issue`, nel piano dichiara una riga «Chi implementa: `litellm-bridge:implementer`»
  oppure «Chi implementa: sessione (<motivo>)», così l'utente può cambiarla dando l'ok. Resta nella
  sessione principale per modifiche molto complesse, ad alto impatto o su codice delicato
  (terminale e segnali in `lib/ratacharm/backend.rb`, `lib/ratacharm/patches.rb`, runtime di
  Charming, thread e concorrenza, macchine a stati, sicurezza, refactor architetturali, cambi
  d'API pubblica non meccanici) e per modifiche minime dove l'handoff costa quanto farle. Se solo
  una parte è delicata, tienila tu e delega il resto (spec, widget, documentazione): nel piano la
  riga diventa «Chi implementa: sessione per <parte>, `litellm-bridge:implementer` per il resto».
  In tutti gli altri casi, dopo l'ok sul piano, delega unità coerenti (spec e correzione: un
  agente per issue o parte indipendente, in parallelo se non toccano gli stessi file) a
  `litellm-bridge:implementer` senza `model` (usa il `litellm-model` di `agents/implementer.md`,
  oggi DeepSeek Flash con effort max via LiteLLM). Nel prompt copia la sezione «Memoria
  consultata» e i «Mutanti» del piano, le regole «Prima la spec», «Correzione» e «Confine accanto
  al bug», e i comandi di «Verifica prima della PR». Riserva `trinity:fast-worker` a piccoli edit
  meccanici o puntuali. Il codice scritto dal subagente non è nel tuo contesto, quindi rileggi
  sempre il suo diff contro il piano: per difetti grandi continua lo stesso subagente con
  `SendMessage` (conserva contesto e cache); per difetti piccoli correggi tu.
- **Verifica prima della PR, dopo `2_work-simplify` e dopo ogni fix della review**: tutto verde
  nelle tre configurazioni della suite e in `rubocop` (e `bin/mutate` se la modifica tocca la
  correzione). La prima configurazione misura anche la coverage di `lib/` ed esce con 2 sotto il
  98 % delle righe o sotto il 90 % in un file. `.rubocop_todo.yml` congela le offense che c'erano
  quando RuboCop è entrato nel progetto: non rigenerarlo per far passare codice nuovo, correggi
  le offense. In un worktree senza `Gemfile.lock` esegui prima `bundle install --local`: vedi
  [memory/ambiente.md](memory/ambiente.md).

  ```sh
  COVERAGE=1 bundle exec rspec
  NO_COLOR=1 bundle exec rspec
  LANG=C LC_ALL=C bundle exec rspec
  bundle exec rubocop
  ```

- **Prima della review**: all'avvio di `3_independent-review` o di `4_review-fix-loop`, e prima
  di un `rm -rf` in un worktree, leggi la sezione «Harness: worktree, reviewer e hook» di
  [memory/ambiente.md](memory/ambiente.md). Dentro un worktree l'harness rifiuta alcuni comandi,
  il reviewer può rifiutare `git worktree add` e l'hook Blast Radius può mettere in coda la
  pulizia: la sezione dice come evitarlo.
- **Fallimento inatteso**: quando una spec, una delle tre configurazioni della suite o
  `rubocop` falliscono per un motivo che il diff non spiega, prima del debug apri
  [memory/punti-aperti.md](memory/punti-aperti.md), [memory/test.md](memory/test.md) e, per un
  panic o un errore di RatatuiRuby, [memory/ratatui-ruby.md](memory/ratatui-ruby.md). Poi fai un
  recall sul sintomo (nome della spec, messaggio d'errore, configurazione). Se il fallimento è
  già noto, segui quello che dice la memoria.
- **PR**: nel corpo scrivi anche i conteggi delle tre suite.
- **Riga in `memory/bug.md`**: dopo l'apertura della PR scrivi nel branch il numero della PR
  nella riga di ogni issue (commit `docs: record PR #<pr> for <ID>`). Un'issue della revisione
  completa ha la sua riga RC-, e `<ID>` è l'ID RC-. Per un'altra issue aggiungi una riga
  `ICH-<n>` con le stesse colonne nella sezione «Altre issue» in fondo al file.
- **Lingua**: commit, titolo e descrizione della PR in inglese (il progetto Linear ha la label
  `git:en`), come il README e i commenti nel codice. Il testo delle issue (label `lang:it`),
  `handoff.md`, `memory/` e questo file sono in italiano.

### Chiusura dell'issue e handoff.md

Dopo il merge della PR, `5_remove-worktree` esegue la procedura di chiusura di
`.claude/skills/chiusura-issue/SKILL.md`: leggi il file per intero ed eseguila in ordine, senza
aspettare che l'utente la chieda. Leggi lo stesso file per riscrivere [handoff.md](handoff.md)
quando l'utente chiude la sessione.

## Rilascio

Un rilascio non fa parte del workflow di un'issue: parte solo quando l'utente lo chiede, da
`master`, senza worktree di issue aperti. Lo guida la skill `trinity:github-pr-release`, con lo
script `git bumpversion` (`scripts/bin/git-bumpversion.mjs` di Trinity, collegato nel PATH come
`git-bumpversion`).

- **Voci**: una modifica con un effetto visibile per chi usa la gem aggiunge la sua voce in
  `[Unreleased]` di [CHANGELOG.md](CHANGELOG.md), dentro la PR: in inglese, sotto `Added`,
  `Changed`, `Deprecated`, `Removed`, `Fixed` o `Security`, con l'ID dell'issue nudo (`ICH-202`).
  Refactor, spec e documenti interni non hanno una voce.
- **Prima release**: il changelog è nato vuoto il 2026-12-13. I cambi precedenti non hanno una
  voce: prima del primo bump la skill li ricava dalla storia di git, e l'utente li approva.
- **Numero**: `git bumpversion --dry-run` lo propone dai tipi dei commit dopo l'ultimo tag: un
  `feat` porta al MINOR, il resto al PATCH, e in `0.x` anche un cambio incompatibile porta al
  MINOR. Lo conferma l'utente. La versione sta solo in `lib/ratacharm/version.rb`.
- **Bump**: prima la verifica della regola «Verifica prima della PR», poi
  `git bumpversion <X.Y.Z>`: aggiorna versione e changelog, crea il commit
  `chore(release): X.Y.Z` e il tag `vX.Y.Z`, tutto in locale.
- **Pubblicazione**: `git bumpversion --publish` fa il push di `master` e del tag e crea la GitHub
  Release. Serve una conferma esplicita dell'utente, a parte da quella sul numero.

## Memoria del progetto

- [memory/indice.md](memory/indice.md) è l'indice: un tema per file, una riga per file. Leggi
  l'indice e apri solo i file che servono.
- La memoria è un consiglio, non la fonte di verità: controlla ogni fatto mutabile su codice,
  test, git e Linear.
- Scrivi solo fatti durevoli e controllati sul codice o con un test.
- Aggiorna il file del tema e non creare duplicati. Per un tema nuovo crea un file e aggiungi la
  sua riga all'indice.
- Quando un fatto cambia, correggi la riga. Quando un fatto non vale più o non serve più (workaround
  tolto, bug corretto, scelta sostituita, misura superata), rimuovi la riga: la storia resta in git.
- Se un controllo su codice, test, git o Linear smentisce un fatto di `memory/`, correggi o rimuovi
  il fatto nello stesso lavoro.
- Prima di scrivere un fatto cerca lo stesso tema negli altri file di `memory/`: correggi o rimuovi
  le righe che il fatto nuovo smentisce.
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
  `mcp__hindsight__*`, non comandi shell. Le eccezioni sono due: la lettura completa di un periodo
  con `curl` in GET, descritta nella skill, e la configurazione del bank (punto «Configurazione»).
- Recall e retain automatici sono spenti: li chiami tu. All'avvio un hook mostra solo il mental
  model «Apprendimenti ricorrenti e criticità»: è un consiglio, come il recall.
- **Recall** (`mcp__hindsight__recall`) all'avvio di `2_work-issue`, con una query sul componente e
  sulla classe dell'issue. Il piano di `2_work-issue` ne riporta l'esito (regola «Memoria nel
  piano»):

  ```json
  {"query": "<componente e classe dell'issue>", "budget": "high", "tags": ["claude-code", "repo:ratacharm"], "tags_match": "any"}
  ```

  Fai un recall anche prima di una domanda all'utente e davanti a un fallimento inatteso (regole
  «Prima di una domanda all'utente» e «Fallimento inatteso»), con una query sul tema della
  domanda o sul sintomo.

- **Pagine**: le 5 pagine di conoscenza del bank non vengono iniettate all'avvio; si leggono con
  `mcp__hindsight__get_page` e il loro id:

  <!-- prettier-ignore -->
  | Pagina | `page_id` |
  |---|---|
  | Decisions | `kp-20e0f25401ef4d4cb93c2008e400469f` |
  | Conventions | `kp-7e1550aecd4b46b6b1170cc52cf47d5d` |
  | Feature Work | `kp-52368e0baf514ec0b855e9b9ec407ee7` |
  | Components | `kp-602860cb2a794bb0b4ddcf6c01933f0e` |
  | Concepts | `kp-da4441e809824754908404fd40447637` |

  Se `get_page` risponde che la pagina non esiste, trova l'id con `mcp__hindsight__search_pages`
  e correggi questa tabella. È testo già sintetizzato, senza chiamate LLM: come il recall, è un
  consiglio da controllare sul codice.

- **Retain e reflect**: il retain (`mcp__hindsight__retain`) al passo 3 della chiusura e alla
  fine di ogni task significativo fuori dalle issue; il reflect (`mcp__hindsight__reflect`) solo al
  passo 4 della chiusura. Prima di chiamarli leggi `.claude/skills/hindsight-ratacharm/SKILL.md`:
  formato di `context`, `content` e `tags`, cosa non salvare e quando il reflect serve.
- **Configurazione**: `hindsight.config.json` non arriva da solo nel bank. Dopo ogni modifica del
  file applicala al bank come dice «Configurazione del bank» di
  `.claude/skills/hindsight-ratacharm/SKILL.md`.
- La memoria richiamata è un consiglio: controlla i fatti sul repository. Se il server non
  risponde, prosegui e dillo in una riga.
