# Integrazione con il runtime Charming

## Punti di aggancio

| Pezzo ratacharm | Contratto Charming |
|---|---|
| `Ratacharm::Backend` | duck type di `Charming::Internal::Terminal::Adapter`: `read_event(timeout:)`, `input_pending?`, `size`, alt screen, cursore, `write_escape`, `suspend` / `resume` / `notify_resize` |
| `Ratacharm::Renderer` | `render(body)` riceve il body della `RenderResponse` |
| `Ratacharm::View` | body richiamabile: `call(frame)` → `draw(frame, area)` |
| `Ratacharm::Component` | risponde a `handle_key` / `handle_mouse` / `handle_paste` con `Charming::Components::Result` o `nil` |
| `Ratacharm::ControllerHelpers#draw` | crea la response con `assign_response` e registra i `panes` in `dispatch_render_artifacts` |
| `Ratacharm::Layout` | classe del DSL `layout`: riceve gli assign di `layout_assigns` (voce 26) |

## Flusso degli eventi

`RatatuiRuby.poll_event` → `Backend#translate` → `Charming::Events::*` → `Runtime#dispatch_event`
→ `Controller#dispatch_key` (`KeyDispatch`) o `dispatch_mouse` (`ComponentDispatch`).

Ordine di `KeyDispatch`: palette aperta → testo stampabile al componente che
`captures_text?` → binding `:global` → overlay (`focus.push_scope`) → sidebar → binding
`:content` → componente con il focus / Tab sul ring.

## Contratto dei tasti (TTY di Charming = riferimento)

- I tasti con nome sono simboli: `:enter`, `:escape`, `:tab`, `:space`, `:backspace`,
  `:up`, `:f1`, `:page_up`.
- I caratteri: `key: :a, char: "a"`. Le maiuscole NON hanno `shift` (`key: :A, char: "A"`).
- `ctrl+lettera`: `key: :a, ctrl: true, char: nil`.
- `printable_text_event?` esclude ctrl e alt, ma un componente riceve comunque il tasto più
  avanti nella catena: il componente deve ignorare i chord.
- `Charming.key_signature` aggiunge i modificatori: `shift` su un carattere rompe i binding.

## Insidie note

1. `Controller#render` converte ogni body in String: le view ratacharm passano da `draw`.
2. `Runtime#initialize` legge `backend.size` prima di `setup_terminal`: `Ratacharm.run`
   avvia il terminale prima di creare il Runtime.
3. Rilascio mouse: `"up"` → `button: 3, release: true`, altrimenti diventa un click.
4. Il mouse arriva a un componente solo tramite `panes(area)`: nome del pane = nome dello
   slot, coordinate locali al pane.
5. Su charming `main`, `ComponentDispatch#local_mouse_event` crea l'evento locale senza
   `motion` e `release`: un drag dentro un pane diventa un click. **Compensato** da
   `Ratacharm::Patches::LocalMouseEvent` (prepend, innocuo dove charming ha già il fix).
6. Il focus ring di default tiene solo gli slot `is_a?(Charming::Component)`.
   **Compensato** da `ControllerHelpers#resolved_focus_ring`, che ammette anche
   `Ratacharm::Component`.
7. Schermata di errore e Welcome di Charming sono stringhe ANSI. **Compensato**: il
   Renderer converte le stringhe con `Ratacharm::Ansi.text`.
8. `ListState#select_next` è ottimista: i componenti fanno il clamp degli indici da soli.
9. **Panic di `Clear`.** `Widgets::Clear` su celle fuori dal buffer manda ratatui in
   panic: in Ruby arriva un `fatal` che il runtime non intercetta e l'app muore. Gli altri
   widget si ritagliano da soli. **Compensato** da `Ratacharm::ClippedFrame`: il Renderer
   passa alle view un frame che ritaglia ogni rettangolo sull'area del buffer.
10. **Lo stato del focus vive nella sessione** per classe di controller
    (`Controller::Focus.for(session, self.class)`): uno scope aperto con `push_scope` e mai
    chiuso sopravvive alla navigazione e cattura i tasti al ritorno sulla schermata.
11. **Il ciclo del focus segue i pane.** Dopo un draw con pane, lo scope in cima è quello
    di layout (`define_layout`): Tab cicla solo sugli slot che hanno un pane. Uno slot senza
    pane non riceve il focus con Tab. In Charming ogni pane sceglie con `focus: true`; in
    ratacharm ogni pane di un componente `focusable?` è una fermata, e un `focus_ring`
    esplicito decide ordine e membri (ring ∩ pane). `define_layout` arriva dopo l'azione e
    può spostare il focus: `ControllerHelpers` rifà il sync in `commit_render_artifacts`.
    - Quando il pane a fuoco sparisce, `define_layout` va al primo pane
      (`Focus#current_layout_slot`). `ControllerHelpers#ratacharm_return_layout_focus` (PR
      #51, ICH-371) riporta il focus al pane di prima se nello stesso draw non compare una
      fermata nuova (un componente `open?` non conta) e se quel pane era nel ring uscente e
      in quello nuovo. Legge lo scope `:layout` privato con `send(:current_layout_scope)`.
    - `focus.focus(:slot)` agisce solo sul ring in cima: dentro un'azione non può scegliere
      un pane che arriva con lo stesso draw.
    - Quando nessuno slot di un `focus_ring` esplicito ha un pane, lo scope di layout sparisce e
      i tasti tornano allo slot corrente del ring, anche se è nascosto. Una voce di `focus_ring`
      senza componente, con un pane suo, tiene il focus al posto dei controlli nascosti (`:notice`
      in `examples/widgets`); in `examples/sidebar_animation` è il componente a rifiutare l'input
      (ICH-210). ICH-827 cambierà la regola per lo slot il cui pane è sparito (decisione 28).
12. **Bersagli del mouse obsoleti.** Charming conserva i bersagli dell'ultimo draw che ne
    ha registrati. `ControllerHelpers` registra sempre gli artifact di un `draw` (anche
    vuoti), così i bersagli di una view precedente spariscono. Un `render` di una String non
    ha artifact: bersagli e focus slot del `draw` precedente restano, e click e tasti
    arrivano al componente nascosto (riprodotto il 2026-12-13, ICH-716).
13. **Mouse degli overlay.** Con uno scope sovrapposto aperto (`focus.overlay?`: modal,
    palette, dropdown) `ControllerHelpers` registra un bersaglio a schermo intero sopra i
    pane della view, e sopra ancora i pane degli slot dello scope. Un click su uno di quei
    pane va a quello slot, in coordinate locali, e sposta il focus (come Charming).
    - Lo slot corrente senza pane (Modal, Palette, HelpOverlay) riceve ogni altro click, in
      coordinate di schermo.
    - Lo slot corrente con un pane (un dialog di Button, scope di più slot): il bersaglio a
      schermo intero è `BACKDROP`, un nome senza componente, quindi Charming scarta il
      click. Prima un click sullo sfondo premeva il Button a fuoco (CORE-01).
    - I pane sotto l'overlay non ricevono click in nessun caso.
14. **Errore a schermo e ctrl+c.** In modalità errore Charming accetta solo tasti: `q`
    esce, ogni altro tasto (anche `ctrl+c`) chiude l'errore e ridisegna.
15. **Resize.** crossterm si ridimensiona da solo al draw; il terminale di test no.
    `Backend` chiama `RatatuiRuby.resize_terminal` a ogni evento resize: nessun effetto su
    crossterm, ridimensiona il buffer di test.
16. **PR #26 (Windows, ancora aperta il 2026-10-25).** Il checkout Linux di charming è il
    tag v0.4.0 più un commit cosmetico. Della PR #26 ratacharm usa solo due fix, entrambi
    compensati: mouse locale (`Patches::LocalMouseEvent`) e audio su Windows
    (`Patches::WindowsAudioSystem`). Il resto della PR (backend TTY, query OSC 11) non tocca
    ratacharm. Quindi ratacharm gira anche con charming 0.4.0 da rubygems.
17. **Form Charming e slot.** La PR #26 esenta i Form costruiti con `form(name) { ... }`
    dall'avviso di deprecazione degli slot risolti da un metodo: un Form memorizzato in uno
    `slot` resta legato a uno stato orfano dopo `reset_form`. Se l'app usa `reset_form`, un
    Form Charming dentro `Embed` va ricostruito a ogni dispatch (metodo, non `slot`). Non
    ancora controllato con un test: nessuna spec usa `reset_form`.
18. **Disegno differito.** Charming disegna le view a stringhe dentro l'azione, sotto il
    `rescue` di `initial_response` e `process`. Le view ratacharm disegnano dopo, in
    `Runtime#render`. **Compensato** da `Patches::SafeRender`: un errore di disegno mostra
    l'ErrorScreen anche al primo frame e dopo la chiusura di un errore. Prende
    `StandardError` e `NotImplementedError` (view senza `draw`, ICH-377); `LoadError` e
    `SyntaxError` nel draw escono dall'app, come `NotImplementedError` fuori dal draw.
19. **`coalesce_input true`.** L'EventLoop chiama `backend.input_pending?` dopo ogni tasto
    (senza `respond_to?`). Il Backend legge un evento in anticipo (`poll_event(timeout: 0.0)`)
    e lo restituisce alla `read_event` successiva. Salta gli eventi che l'app non vede
    (hover senza `:all`, rotella orizzontale): uno solo fermava il drenaggio (ICH-375).
    `init_terminal` accende sempre `?1003h`: senza `mouse_motion :all` il Backend scrive
    `\e[?1003l\e[?1002h` dopo ogni suo `init_terminal`, solo su un tty che crossterm legge:
    mai su Windows né in `run_app`. Scrive in `enable_mouse_tracking` all'avvio e in
    `resume` dopo SIGCONT. `resume` gira nel trap, sul thread principale: con stdout su un
    tty Ruby solleva `ThreadError` se quel thread sta già scrivendo su `$stdout`
    (`Patches::DeferredSuspend` copre solo le scritture dentro `Runtime#render`), e allora
    scrive sul descrittore 1 senza passare da `$stdout`, come crossterm. Non rimandare la
    scrittura alla `read_event`: se un'azione riprende e chiude l'app senza altre letture,
    restano report nell'input della shell.
20. **ctrl+z e sospensione.** Il raw mode di Charming (`IO#raw` senza `intr: true`) e quello
    di crossterm spengono ISIG: ctrl+z arriva come tasto (`key: :z, ctrl: true`) e non
    sospende. La sospensione parte solo da un SIGTSTP esterno (`kill -TSTP <pid>`).
    `Runtime` installa i trap TSTP/CONT solo se il backend risponde a `suspend`. Un SIGTSTP
    durante un draw lasciava la shell in raw mode sullo schermo alternativo (RatatuiRuby
    presta il terminale durante il draw): `Patches::DeferredSuspend` rimanda la
    sospensione alla fine del frame (CORE-05).
21. **Rotella orizzontale.** Il TTY manda i codici SGR 66/67 e Charming li legge come
    `:scroll_up` / `:scroll_down` (`MOUSE_BUTTON_MAP`): uno swipe laterale scorre in
    verticale. Il Backend scarta `scroll_left` / `scroll_right` (scelta voluta, audit INT-25).
    Nessun componente scorre in orizzontale con la rotella.
22. **Coda degli eventi di test.** `inject_test_event` scrive in una coda globale che
    sopravvive a `restore_terminal`. `run_app` la svuota (`RatatuiRuby.clear_events`).
23. **`known_slot?` accetta qualsiasi metodo**, anche quelli di Kernel e di
    `Charming::Controller` (convenzione legacy). `ControllerHelpers#ratacharm_app_slot?` accetta solo
    `slot`, voci del `focus_ring` e metodi delle classi controller dell'app.
24. **`content_focused?`.** `Dispatching#content_key_scope_active?` lo chiama quando il ring
    contiene `:content`, ma solo `Shell::Sidebar` lo definisce. **Compensato** da
    `Patches::ContentFocus` (incluso in `Charming::Controller` solo se manca).
25. **Assign e Kernel.** Le view leggono gli assign con `method_missing`, quindi i metodi
    privati di Kernel (`select`, `test`, `format`) vincevano. Anche `Charming::View` ha lo
    stesso limite. `Ratacharm::View` definisce un lettore per questi nomi e per i metodi
    pubblici che una libreria aggiunge a ogni oggetto quando l'app gira (ActiveSupport:
    `presence`, `try`; GEN-10), anche dentro `Kernel`. Sono vietati `assigns`, `call`,
    `draw`, `panes` e i metodi pubblici di Ruby stesso, cioè con owner `Kernel` o
    `BasicObject` e definiti in C (`hash`, `display`) o in `<internal:kernel>` (`tap`), mai
    nel file di una gem: `View.new` solleva ArgumentError (`View.reserved?` e
    `View.ruby_method?`, la stessa regola di `generate screen`). La View legge sopra ogni
    privato di `Object`, anche un def al top level (ICH-360), ma non sopra gli hook di
    `BasicObject`, i nomi che iniziano con `initialize` e quelli che non sono identificatori
    semplici (`respond_to_missing?`): è `View.object_private?`. Un metodo della classe della
    view o di un modulo che la classe include vince sull'assign (ICH-361). La regola intera è
    `View.reads_over_object?`, usata da `read_over_object` e dal layout di prova di
    `ratacharm_layout_slots`. Il lettore inoltra argomenti, keyword e blocco (ICH-362).
    `generate screen` rifiuta i privati esclusi (`initialize_copy`, `singleton_method_added`) e i
    nomi il cui accessor `<nome>_state` sostituisce un metodo di `Charming::Controller`
    (`with_dispatch`, `component`; ICH-209). Charming lascia vincere i metodi in silenzio.
    Limite accettato (review della PR #23): un metodo pubblico che una gem aggiunge a
    `Kernel` in C, o come alias di un metodo di Ruby (`alias_method :x, :display`), resta
    riservato: `View.new` solleva, e il generatore lo rifiuta se la gem è caricata. Ruby 4.0
    non dice chi ha registrato un metodo, e un alias creato da una gem di `then` è identico a
    `yield_self`. Accettare gli alias senza file è stato scartato: con
    `Kernel.alias_method(:hash, :object_id)` toglieva la riserva a `hash`, e la view
    sollevava `TypeError` come chiave di un `Hash`. La soluzione esatta è un elenco preso da
    un processo Ruby pulito della stessa build.
26. **DSL `layout`.** `render_with_layout` di Charming avvolge solo i body a stringa: `draw`
    lo saltava. `ControllerHelpers#ratacharm_compose` avvolge la view in un `Ratacharm::Layout` con
    gli stessi assign di `layout_assigns` (view + `content`, `screen`, `controller`).
    Il `theme` della view resta fuori: `layout_assigns` di Charming chiude il merge con
    `theme: theme`, quindi il layout dipinge con il tema dell'app (FR-04).
    Non usare il nome `layout_assigns` nei mixin: è un metodo privato di Charming con 2
    argomenti. `component_for` è pubblico in `Charming::Controller`. Con un
    `Ratacharm::Layout`, il `render` di Charming (anche il `render("")` implicito) restava
    avvolto e mostrava `#<AppLayout:0x...>`: `ControllerHelpers` sovrascrive il privato
    `layout_body` e restituisce la stringa senza layout (CORE-03).
27. **Sfondo del terminale (OSC 11).** `Runtime#detect_background` interroga il backend solo
    se ha `query_background_color`. `Ratacharm::Backend` non lo ha (RatatuiRuby non ha la
    query, e leggere STDIN in concorrenza con crossterm è fragile): `UI::AdaptiveColor`
    segue `COLORFGBG`, altrimenti sfondo scuro. Rimedio documentato nel README:
    `Charming::UI::Background.assume = :light`. I temi built-in hanno colori fissi.
28. **Tasto "+".** `Charming.key_binding_name` divide il nome su "+": `key "+"` andava in
    crash al caricamento della classe. `Patches::PlusKey` (prepend sulla singleton class di
    `Charming`) tratta un "+" finale come tasto. Il Backend manda `:+` (ctrl → `:"ctrl++"`),
    come `Charming.key_signature`. Anche `Charming::TestHelper#key_event` divideva su "+":
    `Ratacharm::TestHelper#key_event` non lo usa più e passa da `Backend#key_event`
    (ICH-322).
29. **Palette di Shell sopra `render`** (ICH-366, PR #44). `render`, `render_view`,
    `render_template` e il `render("")` implicito compongono la loro stringa nel privato
    `render_with_layout`; `draw` non ci passa. `Shell::DrawsPalette` sovrascrive lì, e in
    `commit_render_artifacts`, `render_default_action` e `mouse_response`. Quattro fatti di
    Charming lo spiegano:
    - `dispatch` ripiega su `render("")` se l'azione non risponde; `dispatch_key` e
      `dispatch_mouse` no. Una schermata la cui azione non disegna nulla tiene l'ultimo frame
      dopo un tasto.
    - Una risposta `render` senza artifact non fa alcun commit: restano i bersagli del mouse e
      lo scope di layout dell'ultimo frame che ne aveva (voce 12).
    - Un `RenderArtifacts` porta sempre anche i focus slot, e `RenderArtifacts.merge` prende
      quelli dell'ultimo artifact. Un artifact aggiunto solo per un bersaglio del mouse, senza
      altri artifact nel dispatch, porta `[]`, e `define_layout([])` toglie lo scope di layout.
      Per cambiare solo i bersagli usa `register_mouse_targets` dentro
      `commit_render_artifacts`, dopo `super`.
    - `mouse_response` chiede a `Charming::Shell::Sidebar` del click prima dei bersagli, con
      il nome del bersaglio `:sidebar` e senza `rfind`: un overlay disegnato sopra la sidebar
      non ferma il click, se non sovrascrivi `mouse_response`. `ControllerHelpers` lo
      sovrascrive (ICH-687, PR #48): chiede alla sidebar solo quando `:sidebar` è l'ultimo
      bersaglio sotto il click, letto con il privato `ComponentDispatch#mouse_target_for_event`
      di Charming; con la palette di Charming aperta passa a Charming.
30. **Ultimo progresso dei task** (ICH-211). `Runtime#process` trattiene la risposta finché la
    coda dei task non è vuota: il risultato arrivava all'`on_task` prima che l'ultimo progresso
    fosse a schermo. **Compensato** da `Patches::LastProgress`, che disegna la risposta
    trattenuta quando un risultato segue subito un progresso. Si aggancia a `dispatch_event`,
    non a `process`: lì il disegno resta sotto il `rescue` di `process`. Costa un frame per ogni coppia
    progresso-risultato (50 task insieme: 53 frame invece di 3). Se quel disegno solleva,
    l'ErrorScreen è aperta e il risultato va perso, come ogni evento in modalità errore. In una
    spec con `run_app` sostituisci `Charming::Tasks::ThreadedExecutor.new` con un
    `InlineExecutor` sulla stessa coda: con i thread la coda non è sempre la stessa.
31. **Larghezza dei glifi** (ICH-211). `Charming::UI::Width` e ratatui non concordano su alcuni
    glifi: `👍🏽` vale 4 colonne per Charming e 2 per ratatui, U+1F6D8 vale 1 e 2.
    `Patches::DisplayWidthBar` somma `RatatuiRuby::Text.width` di ogni grafema della barra di
    ActivityIndicator: ratatui disegna grafemi, e la larghezza della stringa intera può essere
    diversa (`لا` misura 1 e occupa 2 celle). Due voci di `chars:` possono formare un solo
    grafema (`"👍🏽".chars`). La larghezza dell'etichetta resta quella di Charming, quindi
    un'etichetta con emoji molto recenti può perdere una colonna.
