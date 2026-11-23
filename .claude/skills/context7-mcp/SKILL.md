---
name: context7-mcp
description: Usa questa skill solo quando l'utente chiede di Ruby o di Rust, delle loro standard library, di gem, di crate o dei loro strumenti (Bundler, RubyGems, RSpec, RuboCop, YARD, Cargo). Non usarla per C o per altre librerie che non sono Ruby o Rust. Per l'API della gem ratatui_ruby (widget, layout, eventi, terminale e test helper di RatatuiRuby) usa invece la skill ratatuiRuby, che legge la versione installata.
---

Quando l'utente chiede di Ruby, di Rust, di una gem, di una crate o dei loro strumenti, usa Context7 per ottenere la documentazione attuale, invece di affidarti ai dati di addestramento. Non usare Context7 per C o per altre librerie che non sono Ruby o Rust.

## Quando usare questa skill

Usa questa skill quando l'utente:

- Fa domande di installazione o di configurazione sugli strumenti di Ruby o di Rust ("Come configuro le feature di Cargo per...?")
- Chiede codice che usa gem o crate ("Scrivi un layout `ratatui` con...")
- Cerca riferimenti all'API di Ruby o di Rust ("Cosa fa `Paragraph::wrap` di `ratatui` in Rust?")
- Nomina gem, crate o strumenti precisi (`ratatui_ruby`, `charming`, `ratatui`, `magnus`, `rb-sys`, RSpec, Cargo, ecc.)

## ratatui_ruby

Per l'API di `ratatui_ruby` usa prima la skill `ratatuiRuby`: la skill legge la gem installata, quindi corrisponde a `Gemfile.lock`. Usa Context7 solo per ciò a cui la skill non risponde.

Per il sito della documentazione ratatui-ruby.dev, chiama `query-docs` direttamente con il library ID `/websites/ratatui-ruby_dev`: `resolve-library-id` non lo restituisce. Questo ID indicizza la documentazione della v1.3, quindi controlla il risultato sulla versione della gem installata.

## Come ottenere la documentazione

### Passo 1: trova il library ID

Chiama `resolve-library-id` con:

- `libraryName`: il nome della libreria preso dalla domanda dell'utente
- `query`: ciò che cerchi nella documentazione della libreria (migliora l'ordine per pertinenza)

### Passo 2: scegli il risultato migliore

Tra i risultati, scegli in base a:

- La corrispondenza esatta, o la più vicina, con il nome che l'utente ha chiesto
- Il benchmark score: un punteggio più alto indica una documentazione di qualità migliore
- La versione: se l'utente ha nominato una versione (per esempio "React 19"), preferisci gli ID di quella versione

### Passo 3: ottieni la documentazione

Chiama `query-docs` con:

- `libraryId`: il library ID di Context7 scelto (per esempio `/vercel/next.js`)
- `query`: ciò che cerchi nella documentazione della libreria, limitato a un solo concetto

Se la domanda dell'utente tocca più concetti distinti (per esempio routing, autenticazione e caching), fai una chiamata `query-docs` separata per ogni concetto con lo stesso library ID. Fa eccezione la domanda su come i concetti interagiscono. Le query combinate peggiorano l'ordine per pertinenza e danno risultati superficiali su ogni argomento.

### Passo 4: usa la documentazione

Metti la documentazione ottenuta nella risposta:

- Rispondi alla domanda dell'utente con informazioni attuali e corrette
- Includi gli esempi di codice pertinenti della documentazione
- Cita la versione della libreria quando è rilevante

## Linee guida

- **Sii preciso**: descrivi ciò che cerchi nella documentazione della libreria, ma limita ogni query a un solo concetto
- **Un argomento per query**: dividi le domande su più argomenti in chiamate `query-docs` separate. Trova il library ID una sola volta, poi fai una query per ogni concetto, a meno che la domanda non riguardi come i concetti interagiscono
- **Attenzione alla versione**: quando l'utente nomina una versione ("Next.js 16", "React 19"), usa gli ID di quella versione, se il passo di ricerca li restituisce
- **Preferisci le fonti ufficiali**: quando ci sono più risultati, preferisci i pacchetti ufficiali o principali ai fork della comunità
