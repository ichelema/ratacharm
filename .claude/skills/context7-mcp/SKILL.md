---
name: context7-mcp
description: This skill should be used only when the user asks about Ruby or Rust, their standard libraries, gems, crates, or their tooling (Bundler, RubyGems, RSpec, RuboCop, YARD, Cargo). Do not use it for C or other libraries that are not Ruby or Rust. For the API of the ratatui_ruby gem (RatatuiRuby widgets, layout, events, terminal and test helpers) use the ratatuiRuby skill instead, which reads the installed version.
---

When the user asks about Ruby, Rust, a gem, a crate or their tooling, use Context7 to fetch current documentation instead of relying on training data. Do not use Context7 for C or other libraries that are not Ruby or Rust.

## When to Use This Skill

Activate this skill when the user:

- Asks setup or configuration questions about Ruby or Rust tooling ("How do I configure Cargo features for...?")
- Requests code involving gems or crates ("Write a `ratatui` layout with...")
- Needs Ruby or Rust API references ("What does `ratatui`'s `Paragraph::wrap` do in Rust?")
- Mentions specific gems, crates or tools (`ratatui_ruby`, `charming`, `ratatui`, `magnus`, `rb-sys`, RSpec, Cargo, etc.)

## ratatui_ruby

Use the `ratatuiRuby` skill first for the `ratatui_ruby` API: it reads the installed gem, so it matches `Gemfile.lock`. Use Context7 only for what the skill does not answer.

For the documentation site ratatui-ruby.dev, call `query-docs` with the library ID `/websites/ratatui-ruby_dev` directly: `resolve-library-id` does not return it. This ID indexes the v1.3 docs, so check the result against the installed gem version.

## How to Fetch Documentation

### Step 1: Resolve the Library ID

Call `resolve-library-id` with:

- `libraryName`: The library name extracted from the user's question
- `query`: What to look up in the library's documentation (improves relevance ranking)

### Step 2: Select the Best Match

From the resolution results, choose based on:

- Exact or closest name match to what the user asked for
- Higher benchmark scores indicate better documentation quality
- If the user mentioned a version (e.g., "React 19"), prefer version-specific IDs

### Step 3: Fetch the Documentation

Call `query-docs` with:

- `libraryId`: The selected Context7 library ID (e.g., `/vercel/next.js`)
- `query`: What to look up in the library's documentation, scoped to a single concept

If the user's question spans multiple distinct concepts (e.g. routing and auth and caching), make a separate `query-docs` call per concept with the same library ID, unless the question is about how the concepts interact — combined queries dilute ranking and return shallow results for each topic.

### Step 4: Use the Documentation

Incorporate the fetched documentation into your response:

- Answer the user's question using current, accurate information
- Include relevant code examples from the docs
- Cite the library version when relevant

## Guidelines

- **Be specific**: Describe what to look up in the library's documentation, but keep each query to a single concept
- **One topic per query**: Split multi-topic questions into separate `query-docs` calls — resolve the library ID once, then query per concept, unless the question is about how the concepts interact
- **Version awareness**: When users mention versions ("Next.js 16", "React 19"), use version-specific library IDs if available from the resolution step
- **Prefer official sources**: When multiple matches exist, prefer official/primary packages over community forks
