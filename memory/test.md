# Test

## Suite

La suite è verde anche con `NO_COLOR=1` e con `LANG=C LC_ALL=C`. Il conteggio dell'ultima
suite è in [handoff.md](../handoff.md). Struttura:

- `spec/<file>_spec.rb`: unità delle fondamenta (backend, ansi, theme, renderer, view,
  layout, shell, patches, controller_helpers, test_helper). `spec/ratacharm_spec.rb`
  esegue `Ratacharm.run`, l'entry point degli esempi e delle app generate.
- `spec/components/<snake>_spec.rb`: un file per componente (regola 12 di
  [componenti.md](componenti.md)). `spec/components/contract_spec.rb`: regole comuni a
  tutti i componenti (fermate di Tab, disegno su aree vuote o fuori schermo).
- `spec/integration/runtime_spec.rb`: mini app end-to-end sul runtime reale.
  `spec/integration/examples_spec.rb`: avvia ogni esempio di `examples/`.
  `spec/integration/gallery_spec.rb`: la galleria con tutti i componenti.
  `spec/integration/terminal_start_spec.rb`: l'avvio del terminale su un PTY vero, con
  stdout non scrivibile e SIGCONT (ICH-373); `spec/support/tty_modes.rb` legge i modi del tty.
- Ogni fix ha una spec che fallisce sul codice vecchio; le review hanno controllato le spec
  con mutazioni (togliere il fix deve far fallire almeno un esempio).
- `bin/mutate <file>.yml` esegue i mutanti (formato nel commento in testa allo script): per
  ognuno copia `lib/`, sostituisce `from` (deve comparire una volta sola) e lancia le `specs`
  indicate con `-I <copia>/lib`; un sopravvissuto riprova sulla suite intera. Esiti:
  `KILLED`, `SURVIVED`, `ERROR` (`from` assente o ripetuto, copia non caricata); un errore di
  sintassi nella copia conta come `KILLED (load error)`. Esce con 1 se un mutante non è
  fermato. Non valuta i file che Ruby non carica con `require`, come i template dei generatori
  (`ERROR … did not load`, ICH-380): provali a mano su una copia di `lib/`, con il comando in
  fondo a questa voce, e prova anche la copia senza mutazioni: con `-I <copia>/lib` un processo
  figlio stampa avvisi su stderr, e una spec che li confronta fallisce sempre. Con un file
  `.rb` lo stesso `ERROR` può voler dire che il kernel ha ucciso rspec per memoria: un mutante
  che non esce da un ciclo vuole `Timeout` in ogni spec che lo percorre. Gira un mutante per
  volta: in parallelo `spec/integration/hangup_spec.rb` può fallire da sola. Esclude l'esempio
  `:e2e` di `spec/generators_spec.rb`, che fa
  `bundle install --local` di un'app generata con la gem presa dalla copia, senza gemspec, e
  fallisce sempre. A mano: `bundle exec rspec -I <copia>/lib --tag '~e2e'` (in zsh `~e2e`
  senza virgolette diventa una cartella con nome). Rifiuta i file di `examples/`: per quelli copia
  `examples/` e `spec/` in una cartella e lancia le spec della copia, che caricano gli esempi
  accanto a loro (ICH-386).
- `spec/generators_spec.rb` e `spec/cli_spec.rb`: generatori e CLI. Un test genera un'app,
  esegue `bundle install --local` e le spec dell'app (circa 1 s, senza rete). Le app
  `--database` non si installano in suite (activerecord non è nel bundle né installato):
  le spec di GEN-10 definiscono per un esempio un metodo su `Object`, come fa
  ActiveSupport, e lo tolgono in `ensure`.
- `COVERAGE=1 bundle exec rspec`: copertura di righe e branch di `lib/` con SimpleCov
  (`spec/support/coverage.rb`). Esce con 2 sotto il 98 % delle righe o sotto il 90 % in un
  file. Dopo la suite elenca i file sotto il 100 % con le righe scoperte; un file di `lib/`
  che nessuna spec carica conta 0 %. Report HTML in `coverage/index.html`.

`Ratacharm::TestHelper` (`lib/ratacharm/test_helper.rb`) incapsula l'harness qui sotto:
`run_app`, `screen_text`, `draw_text`, eventi `keystroke`/`type`/`click`/`drag`/`scroll`.
`key_event(nome)` (quindi `press`, `press_sequence`, `memory_backend`) costruisce un
`RatatuiRuby::Event::Key` dai dati di `keystroke(nome)` e lo passa a `Backend#key_event`:
i test unitari vedono gli stessi KeyEvent dell'app (ICH-322). `type` manda Invio per
`"\n"` e `"\r"` e Tab per `"\t"` (ICH-323).

## Harness headless

Il runtime reale gira senza TTY sul terminale di test di RatatuiRuby:

1. `RatatuiRuby.init_test_terminal(width, height)` crea un buffer in memoria.
2. `RatatuiRuby.inject_test_event("key", {code: "a", modifiers: ["ctrl"]})` mette
   l'evento nella coda di crossterm. Tipi: `key`, `mouse` (`kind`, `button`, `x`, `y`),
   `paste` (`content`), `resize`.
3. `Charming::Runtime.new(app, backend: Ratacharm::Backend.new, renderer: renderer).run`
   consuma gli eventi. Un `ctrl+c` non associato chiude il runtime
   (`Runtime#unbound_interrupt?`). Sull'ErrorScreen il `ctrl+c` chiude solo l'errore:
   in `run_app` la `HeadlessRuntime` esce anche lì con ogni `ctrl+c` non associato
   (il `ctrl+c` finale di `run_app` o uno della spec). Poi `run_app` solleva l'errore
   dell'app con l'ultimo frame nel messaggio; un `q` sull'ErrorScreen esce ancora con
   i frame. Un'app che associa `ctrl+c` finisce con `Timeout::Error`.
4. `RatatuiRuby.get_buffer_content` restituisce il testo del frame.
5. `RatatuiRuby.restore_terminal` chiude la sessione di test.

Un renderer che registra `get_buffer_content` dopo ogni `render` cattura ogni frame.
`run_app` usa `TestHelper::HeadlessBackend`, che chiama `poll_event(timeout:)` come prima
di ICH-314: il terminale di test non ha un tty su cui aspettare. Anche `Backend` sceglie
quel percorso da solo, senza tty o con un tty non in raw mode, quindi `Ratacharm.run` gira
sul terminale di test senza stub. Una spec del Backend vero deve stubbare il metodo
privato `tty` (vedi `spec/backend_spec.rb`).

`spec/integration/hangup_spec.rb` avvia app vere su un PTY (`PTY.spawn`, `stty rows 24 cols
80`) e chiude il master o manda segnali. Sul codice vecchio la spec uccide il gruppo di
processi con SIGKILL nell'`ensure`. Le app caricano la `lib` che rspec ha caricato (costante
`LIB`), quindi `bin/mutate` ferma mutanti anche con queste spec.

Un comportamento che dipende dalla dimensione letta dentro il draw si prova solo su PTY: sul
terminale di test `resize_terminal` ridimensiona il buffer prima del draw, e la spec headless
passa anche con il mutante (ICH-376). Per provare in tmux un ridisegno completo usa un'azione
lenta partita da un tasto, oppure SIGSTOP e SIGCONT: un resize andata e ritorno lento da
inattivo esce pulito anche sul codice vecchio.

La verifica a mano su un terminale vero (`/trinity:workflow:2_work-verify`) usa la skill
`.claude/skills/verify/`: `rcvt` avvia l'app su un PTY con libghostty-vt 1.0.1 come
terminale, la guida con tasti, mouse, paste, resize e segnali, e stampa schermo, modi e stato
del tty. La libreria e `rcvt` compilati stanno in `~/.claude/tmp/libghostty-vt/`; se mancano,
la ricetta della skill li ricostruisce.

Il test helper di RatatuiRuby dipende da minitest (`stub`): con RSpec si chiamano
direttamente le funzioni sopra.

## Spec per un panic o un draw senza fine

- Un panic di ratatui è un `fatal` che ferma tutto rspec. Se sul codice vecchio la spec manda
  ratatui in panic, disegna in un processo figlio con timeout, come `renderer_spec` e
  `bar_chart_spec`: `Open3.popen2e(RbConfig.ruby, "-I", <lib>, "-e", script)` e
  `Process.kill(:KILL, child.pid) unless child.join(30)`.
- Se il draw non torna (ICH-335), controlla prima il widget su un frame finto e solo dopo
  `screen_text`.
- Un frame finto passato al draw di un componente deve rispondere ad `area`: il prepend
  `Component::VisibleArea` chiama `frame.area` (PR #26). Per uno spy usa
  `instance_spy(Ratacharm::ClippedFrame, area: <Rect dello schermo>)`; per un `Object.new`
  definisci `def frame.area`.
