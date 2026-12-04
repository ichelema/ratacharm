# Ambiente

## Macchine e path

| Macchina | Progetto | charming | RatatuiRuby |
|---|---|---|---|
| Linux (Arch) | `/Dati/Sviluppo/Progetti/Personali/20260827_ratacharm` | `/Dati/Sviluppo/Progetti/Fork/20261023_charming` | `/Dati/Sviluppo/Progetti/Vendor/20261023_RatatuiRuby` |
| Windows 11 (MSYS2 UCRT64) | `D:\Sviluppo\Progetti\ratacharm` | `D:\Sviluppo\Vendor\charming` | — |

Il `Gemfile` usa il primo checkout che esiste tra `../../Vendor/charming` (Windows) e
`../../Fork/20261023_charming` (Linux, dal 2026-11-17). Senza checkout usa la gem di rubygems.
Il vecchio path assoluto `D:/...` rompeva `bundle install` su Linux.
Su Linux `/Dati` è un link a `/mnt/data` (2026-11-17). Il 2026-11-17 `/Dati/Sviluppo/Vendor`
non esisteva più: i checkout stanno in `/Dati/Sviluppo/Progetti/Fork` (charming) e
`/Dati/Sviluppo/Progetti/Vendor` (RatatuiRuby).

## Dipendenze

- Ruby 4.0.7 gestito da mise (`required_ruby_version >= 4.0`).
- charming su Linux: `main` del fork `ichelema/charming`, uguale a `main` upstream
  (`lbpdevcodes/charming`), versione 0.4.0, commit `08b97c8` (2026-08-20). Non contiene la PR #26 del fork `ichelema/charming`
  (branch `fix/windows-support`). Su Windows il checkout dovrebbe essere su quel branch.
- ratatui_ruby 1.5.2 da rubygems: esiste precompilata per `x86_64-linux` e
  `x64-mingw-ucrt`, quindi non serve Rust. Il checkout locale RatatuiRuby (`setdef/RatatuiRuby`) è il
  tag `v1.5.2` pulito: serve solo come riferimento (sorgenti Rust in `ext/ratatui_ruby/src`).
- `Gemfile.lock` è ignorato da git (gem, non app).
- Nei worktree in `.claude/worktrees/<nome>` il `Gemfile` non trova il fork di charming
  (`../../Fork/...` punta dentro `.claude`) e usa charming 0.4.0 di rubygems: serve
  `bundle install` nel worktree. La gem differisce dal fork (`08b97c8`) solo in
  `lib/charming/welcome/show_view.rb` (2026-11-17). Per la suite con il fork da un worktree
  usa un `Gemfile` temporaneo fuori dal repo, con `gemspec path: "<worktree>"` e
  `gem "charming", path: "<fork>"`, passato con `BUNDLE_GEMFILE` (ICH-325, 2026-11-20).
- Senza `Gemfile.lock` il plugin `ruby-lsp` di Claude Code non parte: `ruby-lsp` 0.26.11 esce
  con codice 78 ("Project contains a Gemfile, but no Gemfile.lock"), e un worktree nuovo non
  ha il lock. Sul clone Linux l'hook locale `.git/hooks/post-checkout`, non versionato, esegue
  `bundle install --local` quando il lock manca; git lo esegue anche dopo `git worktree add`.
  Su Windows l'hook non c'è (2026-12-01).
- Una sessione entrata in un worktree con `EnterWorktree` è isolata lì: rifiuta
  `git worktree add` verso un altro path di `.claude/worktrees/`, i comandi git composti e le
  funzioni di shell, e i subagenti che lancia ereditano l'isolamento (ogni loro Bash in un
  worktree di review viene rifiutato). Nel loop di review crea i worktree di review e lancia i
  reviewer con la sessione fuori dal worktree di implementazione (`ExitWorktree` con `keep`);
  rientra solo per i fix (PR #26, 2026-12-01).
- In `3_independent-review` il reviewer `litellm-bridge:reviewer` (fino al 2026-12-04
  `gpt-bridge:reviewer`) può rifiutare `git worktree add`:
  considera il comando fuori dal suo ruolo di sola lettura, anche se `review.md` lo prevede, e
  restituisce «BLOCCATO» senza leggere il codice. Crea tu il worktree detached
  `review+<base-name>` allo SHA di `origin/<branch>` e passa il path assoluto come terzo
  argomento di `review.md` (`<issue> <modello> <path>`). Nel prompt non scrivere «sei in sola
  lettura» senza dire che vale solo per il worktree di implementazione (PR #33, 2026-12-03).
- Prima di `git worktree remove` ferma il `ruby-lsp` figlio della sessione che ha il worktree
  come directory corrente (`/proc/*/cwd`): `ExitWorktree` non lo chiude (2026-12-01).
- Sul clone Linux l'hook Blast Radius mette in coda ogni comando con un `rm -rf` fuori da
  `~/.claude/tmp`: lo esegue l'utente con Yes, e la risposta arriva al prompt dopo. La pulizia
  di `.review-tmp` nel worktree di review resta quindi in attesa; `git worktree remove` da solo
  passa (2026-12-02). Il 2026-12-03 il `rm -rf` di `.review-tmp` è passato senza coda: guarda
  l'esito del comando prima di aspettare l'utente.

## Comandi

```sh
bundle install
bundle exec rspec                 # suite completa
bundle exec ruby examples/widgets/app.rb
```

Windows + bundler: `bundle exec exe/app` fallisce ("not executable"), usa
`bundle exec ruby exe/app`.

## Git

- Remote `origin`: https://github.com/ichelema/ratacharm, privato, creato il 2026-10-26.
  Branch di default `master`: il workflow `1_create-worktree` parte da `origin/master`.
- `core.filemode=false`: i bit di esecuzione sul disco non contano. Il modo nell'indice
  si cambia con `git update-index --chmod=+x <file>`.
