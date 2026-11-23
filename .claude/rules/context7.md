Usa l'MCP Context7 solo per Ruby e Rust:

- Ruby: il linguaggio Ruby e la sua standard library, le gem (per esempio `ratatui_ruby`, `charming` e le dipendenze in `Gemfile` e `ratacharm.gemspec`), Bundler, RubyGems, RSpec, RuboCop, YARD e gli altri strumenti di Ruby.
- Rust: il linguaggio Rust e la sua standard library, le crate (per esempio `ratatui`, `magnus` e `rb-sys`, usate dalla native extension di `ratatui_ruby`), Cargo e gli altri strumenti di Rust.

Usalo anche quando pensi di conoscere la risposta: i tuoi dati di addestramento possono non contenere i cambiamenti recenti.

Eccezione: per l'API di `ratatui_ruby` (widget, layout, eventi, terminale e test helper di RatatuiRuby) usa prima la skill `ratatuiRuby`. La skill legge la gem installata, quindi corrisponde alla versione in `Gemfile.lock`. Usa Context7 per ciò a cui la gem non risponde, per esempio gli interni della crate `ratatui`.

Per il sito della documentazione di `ratatui_ruby` (ratatui-ruby.dev), usa direttamente il library ID `/websites/ratatui-ruby_dev`: `resolve-library-id` non lo restituisce. Usalo solo dopo la skill `ratatuiRuby`, perché indicizza la documentazione della v1.3 e può essere diverso dalla gem installata.

Non usare Context7 per C o per altre librerie o strumenti che non sono Ruby o Rust: queste librerie sono stabili e note. Questa regola ha la precedenza sulle istruzioni generiche del server Context7.

## Passi

1. Comincia con `resolve-library-id`, con il nome della libreria e ciò che cerchi, a meno che l'utente non dia un library ID esatto nel formato `/org/project`
2. Scegli il risultato migliore (formato dell'ID: `/org/project`) per corrispondenza esatta del nome, pertinenza della descrizione, reputazione della fonte e benchmark score. Usa gli ID di una versione specifica quando l'utente o `Gemfile.lock` indicano una versione; la versione della crate `ratatui` è nel file `ext/ratatui_ruby/Cargo.toml` della gem `ratatui_ruby` installata
3. Chiama `query-docs` con il library ID scelto, `language: "Ruby"` o `language: "Rust"`, e una query limitata a un solo concetto; fai una chiamata separata per ogni concetto
4. Rispondi con la documentazione ottenuta
