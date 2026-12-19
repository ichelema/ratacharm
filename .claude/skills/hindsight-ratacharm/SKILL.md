---
name: hindsight-ratacharm
description: Formato del retain e regole del reflect in Hindsight per ratacharm (bank ratacharm, tag repo:ratacharm). Usala prima di mcp__hindsight__retain, al passo 3 della chiusura di un'issue o alla fine di un task significativo, e prima di mcp__hindsight__reflect, al passo 4 della chiusura. Usala anche dopo una modifica di hindsight.config.json, per applicarla al bank.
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
`CLAUDE.md`. Lo stato del lavoro va solo nel paragrafo della sezione «Stato del lavoro».

### Stato del lavoro

Al passo 3 della chiusura chiudi il `content` con un paragrafo datato sullo stato del lavoro.
Le pagine del bank scrivono solo i fatti dei retain: senza questo paragrafo «Feature Work» non
conosce la prossima issue né il lavoro pianificato. Il 2026-12-19 la pagina non citava
ICH-375, la prossima issue. Scrivi queste righe, in quest'ordine, con ogni issue per esteso:

```text
Stato del lavoro di ratacharm al <AAAA-MM-GG>, dopo <issue>.
Chiuso: <issue>, PR #<n>, issue a <stato>.
Fase in corso: F<n>, restano <issue>…<issue>.
Prossima issue: <issue> (<tipo>, <file>). Poi <issue>.
Enhancement pianificati, in Backlog: <issue> (<tema>), <issue> (<tema>).
Decisioni aperte sugli enhancement: <decisione>, oppure «nessuna».
Ultima versione: v<X.Y.Z> del <AAAA-MM-GG>, oppure «nessun rilascio».
[Unreleased] ha voci non rilasciate, oppure è vuota.
```

- Gli enhancement pianificati sono le issue aperte del progetto con la label `Improvement` o
  `Performance` e senza il numero d'ordine (`[001]`…`[104]`) nel titolo: la riga della fase
  copre le issue dentro l'ordine. L'elenco viene da Linear, dalla richiesta del passo 2 della
  chiusura.
- La fase in corso viene da «Avanzamento» e «Fasi» di `memory/piano.md`, la prossima issue
  dalla regola «Scelta» di `CLAUDE.md`, le decisioni aperte da «Decisioni che servono
  all'utente» di `handoff.md`.
- Versione e `[Unreleased]` vengono da `lib/ratacharm/version.rb`, dai tag `v*` di git e da
  `CHANGELOG.md`.
- Scrivi il paragrafo anche nel retain di un rilascio e di una issue chiusa fuori dall'ordine:
  anche questi eventi cambiano le righe.

## Reflect

**Reflect** (`mcp__hindsight__reflect`) solo al passo 4 della chiusura, quando una classe resta
senza issue aperte e valuti la spec di contratto: mette insieme cause radice, correzioni e
confini delle issue della classe. Costa una decina di chiamate LLM: per un fatto singolo
bastano recall e pagine.

## Configurazione del bank

`hindsight.config.json` non arriva da solo nel bank. Dopo ogni modifica del file applica al
bank la parte cambiata, nello stesso lavoro. Lo script e le chiamate qui sotto sono
un'eccezione al divieto dei comandi shell di `CLAUDE.md`.

- **Mission** (`retain_mission`, `reflect_mission`, `observations_mission`): dalla radice del
  progetto lancia lo script di Trinity, che scrive le tre mission del file sul bank del
  progetto:

  ```bash
  bash ~/.claude/skills/trinity/hooks/hindsight/ops/hindsight-set-mission.sh
  ```

  Le mission nuove valgono per i retain, i consolidamenti e i reflect successivi.

- **Pagine** (`knowledge_pages`): `seed-kp` crea solo le pagine che mancano e non cambia una
  pagina esistente. Per una pagina esistente manda al bank i campi cambiati (`source_query`,
  `tags`), con il `page_id` della tabella di `CLAUDE.md`. Il cambio della `source_query` avvia
  da solo la riscrittura della pagina:

  ```bash
  curl -fsS -X PATCH http://127.0.0.1:8888/v1/default/banks/ratacharm/pages/nodes/<page_id> \
    -H 'Content-Type: application/json' --data-binary @<corpo.json>
  ```

- **Mental model** `recurring-learnings` (`mental_models`): `seed` crea solo un mental model
  che manca. Per quello esistente manda i campi cambiati con
  `PATCH /mental-models/recurring-learnings`: `source_query`, e `max_tokens` con il valore di
  `mental_model_max_tokens` del file. Qui il `PATCH` non avvia la riscrittura (prova del
  2026-12-18 sul bank `notcursesruby`, che sta sullo stesso server): avviala tu.

  ```bash
  curl -fsS -X POST \
    http://127.0.0.1:8888/v1/default/banks/ratacharm/mental-models/recurring-learnings/refresh \
    -H 'Content-Type: application/json' -d '{"mode": "full"}'
  ```

  Tieni `mental_model_max_tokens` sopra la misura del testo: oltre il limite il refresh `delta`
  toglie blocchi per liberare spazio, anche lezioni ancora valide (sul bank `notcursesruby`,
  il 2026-12-18, 19 paragrafi su 35). Il 2026-12-19 qui il limite era 1024 e il testo 7817
  caratteri.

- **Modalità** (`trigger.mode`): le 5 pagine e il mental model sono elenchi e stanno in
  modalità `full`, che riscrive la pagina da zero a ogni refresh. La modalità non sta in
  `hindsight.config.json`, e `seed` e `seed-kp` creano in `delta`: dopo un `seed` porta a
  `full` ogni pagina creata. `trigger` è una patch parziale: gli altri campi restano (prova del
  2026-12-19).

  ```bash
  curl -fsS -X PATCH http://127.0.0.1:8888/v1/default/banks/ratacharm/pages/nodes/<page_id> \
    -H 'Content-Type: application/json' -d '{"trigger": {"mode": "full"}}'
  curl -fsS -X PATCH \
    http://127.0.0.1:8888/v1/default/banks/ratacharm/mental-models/recurring-learnings \
    -H 'Content-Type: application/json' -d '{"trigger": {"mode": "full"}}'
  ```

  Con `delta` il refresh lavora per blocchi, e un elenco intero è un blocco solo: per cambiare
  una voce il refresh sostituisce o toglie tutto l'elenco. Così «Components» era scesa a 1
  voce e 1103 caratteri (controllo del 2026-12-19).

- **Controllo**: rileggi dal bank il valore cambiato e confrontalo con il file. Le mission si
  leggono con `curl -fsS http://127.0.0.1:8888/v1/default/banks/ratacharm/config`, il testo di
  una pagina con `mcp__hindsight__get_page`. `max_tokens` e `trigger` si leggono con una
  richiesta GET a `/mental-models/<id>`: l'elenco `/mental-models` dà gli id `mm-...` delle
  pagine, ma lascia a null questi campi.
