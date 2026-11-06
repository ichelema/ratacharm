# Ambiente

## Macchine e path

| Macchina | Progetto | charming | RatatuiRuby |
|---|---|---|---|
| Linux (Arch) | `/Dati/Sviluppo/Progetti/Personali/20260827_ratacharm` | `/Dati/Sviluppo/Vendor/charming` | — |
| Windows 11 (MSYS2 UCRT64) | `D:\Sviluppo\Progetti\ratacharm` | `D:\Sviluppo\Vendor\charming` | — |

Il `Gemfile` usa il primo checkout che esiste tra `../../Vendor/charming` (Windows) e
`../../../Vendor/charming` (Linux, dal 2026-11-06). Senza checkout usa la gem di rubygems.
Il vecchio path assoluto `D:/...` rompeva `bundle install` su Linux.
Il 2026-11-06 il progetto su Linux si è spostato da `/mnt/data/Sviluppo/Progetti/ratacharm`
a `/Dati/...` (dataset ZFS `zpdati/dati`); `/mnt/data` non esiste più, e con lui i checkout
locali di charming e RatatuiRuby. charming è stato clonato di nuovo; RatatuiRuby no.

## Dipendenze

- Ruby 4.0.7 gestito da mise (`required_ruby_version >= 4.0`).
- charming su Linux: `main` upstream (`lbpdevcodes/charming`), versione 0.4.0, commit
  `08b97c8` (2026-08-20). Non contiene la PR #26 del fork `ichelema/charming`
  (branch `fix/windows-support`). Su Windows il checkout dovrebbe essere su quel branch.
- ratatui_ruby 1.5.2 da rubygems: esiste precompilata per `x86_64-linux` e
  `x64-mingw-ucrt`, quindi non serve Rust. Il checkout locale RatatuiRuby è il tag `v1.5.2`
  pulito: serve solo come riferimento (sorgenti Rust in `ext/ratatui_ruby/src`).
- `Gemfile.lock` è ignorato da git (gem, non app).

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
