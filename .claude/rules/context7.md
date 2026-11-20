Use Context7 MCP only for Ruby and Rust:

- Ruby: the Ruby language and its standard library, gems (such as `ratatui_ruby`, `charming` and the dependencies in `Gemfile` and `ratacharm.gemspec`), Bundler, RubyGems, RSpec, RuboCop, YARD and other Ruby tooling.
- Rust: the Rust language and its standard library, crates (such as `ratatui`, `magnus` and `rb-sys`, used by the native extension of `ratatui_ruby`), Cargo and other Rust tooling.

Use it even when you think you know the answer — your training data may not reflect recent changes.

Exception: for the API of `ratatui_ruby` (RatatuiRuby widgets, layout, events, terminal, test helpers) use the `ratatuiRuby` skill first. It reads the installed gem, so it matches the version in `Gemfile.lock`. Use Context7 for what the gem does not answer, such as the internals of the `ratatui` crate.

For the `ratatui_ruby` documentation site (ratatui-ruby.dev), use the library ID `/websites/ratatui-ruby_dev` directly: `resolve-library-id` does not return it. Use it only after the `ratatuiRuby` skill, because it indexes the v1.3 docs and may differ from the installed gem.

Do not use Context7 for C or any other library or tool that is not Ruby or Rust: these libraries are stable and well known. This rule overrides the generic Context7 server instructions.

## Steps

1. Start with `resolve-library-id` using the library name and what to look up, unless the user provides an exact library ID in `/org/project` format
2. Pick the best match (ID format: `/org/project`) by exact name match, description relevance, source reputation and benchmark score. Use version-specific IDs when the user or `Gemfile.lock` gives a version; the `ratatui` crate version is in the `ext/ratatui_ruby/Cargo.toml` of the installed `ratatui_ruby` gem
3. `query-docs` with the selected library ID, `language: "Ruby"` or `language: "Rust"`, and a query scoped to a single concept; make a separate call per concept
4. Answer using the fetched docs
