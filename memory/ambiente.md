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
- Nei worktree in `.claude/worktrees/<nome>` il `Gemfile` cerca il fork di charming dalla
  root del checkout principale: toglie `/.claude/worktrees/<nome>` da `__dir__` (2026-12-07).
  Prima `../../Fork/...` puntava dentro `.claude` e Bundler usava in silenzio charming 0.4.0
  di rubygems. In un worktree senza `Gemfile.lock` esegui `bundle install --local`: nessun
  hook lo fa (su questo clone Linux `.git/hooks/post-checkout` non esiste, 2026-12-07). Il
  `Gemfile` esterno con `BUNDLE_GEMFILE` non serve più.

## Harness: worktree, reviewer e hook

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
  `review+<base-name>` allo SHA di `origin/<branch>` e passa il path assoluto come ultimo
  argomento di `review.md` (`<issue> <path>`). Nel prompt non scrivere «sei in sola
  lettura» senza dire che vale solo per il worktree di implementazione (PR #33, 2026-12-03).
- Sul clone Linux l'hook Blast Radius può mettere in coda un comando con un `rm -rf` fuori da
  `~/.claude/tmp`: lo esegue l'utente con Yes, e la risposta arriva al prompt dopo. Un
  `rm -rf "$d/.review-tmp"` in un ciclo va in coda (l'hook non risolve le variabili: «delete
  nothing»); lo stesso `rm -rf` con i percorsi assoluti scritti per intero passa subito
  (2026-12-06). Scrivi quindi i percorsi assoluti per intero e guarda l'esito del comando prima
  di aspettare l'utente. `git worktree remove` da solo passa (2026-12-02).
- Un comando che un reviewer lascia in coda a Blast Radius resta in coda dopo la fine del
  reviewer. Se l'utente lo approva dopo la rimozione del worktree di review, il comando gira
  lo stesso: un `mkdir -p` al suo interno ricrea `.claude/worktrees/review+<base-name>` come
  cartella orfana. Dopo una review controlla `ls .claude/worktrees/` e togli le cartelle
  vuote con `rmdir` (PR #44, 2026-12-09). Se il comando entra nel worktree con
  `( cd <rev-path> && … ; … )`, il `cd` fallisce e le righe dopo girano nel checkout
  principale: una `.review-tmp/` con una copia di `lib/` è finita nella sua radice (PR #48,
  2026-12-11). Controlla anche `ls -d .review-tmp` nella radice; il suo `rm -rf` va in coda a
  Blast Radius.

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
