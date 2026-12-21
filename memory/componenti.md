# Componenti

## Regole comuni (valgono per ogni componente)

1. **File e classe.** `lib/ratacharm/components/<snake>.rb`, classe
   `Ratacharm::Components::<Camel> < Ratacharm::Component` (o sottoclasse di un altro
   componente). `# frozen_string_literal: true`. Commento di classe in inglese: cosa fa,
   tasti, mouse, Result, come collegarlo nel controller (`slot`, `on_select` /
   `on_submit` / `on_cancel`, dimensione del pane), con un esempio breve.
2. **Nomi.** Un widget ratatui ha un componente con lo stesso nome (`Gauge`, `Chart`,
   `Calendar`). Un componente Charming senza widget ratatui tiene il nome Charming
   (`Spinner`, `Toast`, `MultiSelectList`). Mai un costante `Charming` dentro
   `Ratacharm::Components`: oscurerebbe il modulo `Charming`.
3. **Costruttore.** Solo keyword: prima i dati (`items:`, `value:`), poi le opzioni.
   I `**assigns` restanti vanno a `super` (così `theme:` funziona). Etichette richiamabili
   (`-> { ... }`) dove un valore vivo serve.
4. **Stato.** Variabili d'istanza. I dati si aggiornano con un setter (`items=`,
   `value=`) che fa il clamp dello stato. Il controller dichiara il componente in
   `slot(:nome) { ... }`, così lo stato sopravvive agli eventi.
5. **Dispatch.** `handle_key(event)` restituisce un `Result` o `nil`. `nil` significa
   "non gestito": i binding e il focus ring possono agire. Usa `Charming.key_of(event)`
   (`:enter`, `:escape`, `:space`, `:up`, `:j`). Il testo digitato passa da
   `character_event?(event)` della base, che esclude ctrl/alt. `handle_mouse(event)`
   riceve coordinate locali al pane: usa `event.click?`, `event.scroll?` +
   `event.button_name`, ignora motion e release. `handle_paste` e `captures_text?`
   (vero) solo per i componenti che accettano testo libero.
6. **Result.** `Result.selected(v)` per una scelta, `Result.submitted(v)` per una
   conferma, `Result.cancelled` per escape/chiusura, `Result.handled` per un tasto
   consumato, `Result.changed(v)` per uno stato cambiato senza handler (Charming
   ridisegna con l'azione di default). Nessun Result per i tasti che il componente non usa.
7. **Disegno.** `draw(frame, area)` non deve mai sollevare eccezioni per nessuna area,
   0×0 compreso. Non chiamare `clamp(a, b)` con `a > b`. Il componente può ricordare la
   geometria dell'ultimo draw quando serve al mouse (area, offset).
8. **Geometria del mouse.** Il hit-testing usa le stesse costanti del disegno. Le
   larghezze si misurano in colonne di display (`RatatuiRuby::Text.width`), non con
   `String#length`.
9. **Stile e tema.** `theme_style(:token, fallback)`: `:text` testo base, `:muted`
   testo secondario/placeholder (fallback `{fg: :dark_gray}`), `:title` titoli,
   `:border` bordi, `:selected` selezione senza focus, `:info` (fallback `{fg: :cyan}`),
   `:warn` (fallback `{fg: :yellow}`). Il focus usa `focus_style` / `focus_kwargs`
   (token `:title`, senza tema `FOCUS_STYLE`). Senza tema l'aspetto resta quello di
   default di ratatui.
10. **Tempo e animazione.** Il componente non avvia timer. Espone `tick` e documenta il
    collegamento: `timer :spin, every: 0.1, action: :spin` + `def spin = spinner.tick && show`.
11. **Altezza del pane.** Se l'altezza utile dipende dallo stato (lista aperta,
    suggerimenti), il componente espone `height` e la view dimensiona il pane con quella.
12. **Test.** `spec/components/<snake>_spec.rb`: tasti, mouse con eventi locali, paste
    se c'è, Result, refresh dei dati con clamp, dati vuoti, aree minuscole (0×0, 1×1)
    senza eccezioni, rendering con `screen_text(component, width:, height:)`, stile di
    tema e focus su una cella (`RatatuiRuby.get_cell_at` dentro `headless`). Se il
    componente emette selected/submitted/cancelled: un test end-to-end con una mini app
    e `run_app`.
13. **Fermata di Tab.** `focusable?` (base: `true`) decide se il componente entra nel
    focus ring implicito e negli slot di focus dei pane. Restituisci `false` in due casi:
    - componenti che non gestiscono tasti (Paragraph, Gauge, Spinner, Badge, Image…);
    - overlay aperti con `focus.push_scope` (Modal, Palette, HelpOverlay): nel ring
      prenderebbero i tasti mentre sono nascosti.
    Il mouse sui loro pane arriva comunque. `Block` ed `Embed` seguono il figlio. Toast è
    una fermata (escape lo chiude). Gli overlay hanno `captures_text?` vero: i tasti
    stampabili (il `q` dell'app generata) arrivano a loro prima dei binding globali.
    `spec/components/contract_spec.rb` ("covers every component") classifica ogni
    componente e fallisce se un componente nuovo manca dalla classificazione.
14. **Pane calcolato dal componente.** Un componente che calcola il proprio pane usa
    `@screen_area`. `Toast#rect` taglia l'area con `Component.visible_area(area, @screen_area)`,
    come il prepend `VisibleArea` fa nel draw con `frame.area`. `Select#rect(field)` e
    `Autocomplete#rect(field)` danno il pane da `Component.dropdown(field, rows, screen)`: la
    lista va sopra il campo quando il campo è visibile, sotto ci sono meno righe della lista e
    sopra più righe che sotto. Con la lista sopra il pane è un `Component::DropdownAbove`,
    sottoclasse di `Rect`: il clipping (`Data#with`) conserva la classe, e il draw legge il lato
    dalla classe del pane (`@above`), non da uno stato di `rect`. Il pane porta anche la riga del
    campo sullo schermo (`field_y`, conservata da `with`): con uno schermo più corto il draw non
    disegna un campo tagliato invece di spostarlo. Il draw ricorda la riga del campo
    (`@field_row`) e `handle_mouse` usa lato e riga dell'ultimo draw. Ogni altro pane (da
    `height`, del Form, anche uguale per valore) è un `Rect` e disegna il campo in cima. Un
    `DropdownAbove` non è `==` a un `Rect` con gli stessi valori (`Data#==` guarda la classe). Form e Block non chiamano `rect`: la tendina di un loro campo resta
    sotto (ICH-712) (PR #49). `@screen_area` arriva dal controller:
    `ControllerHelpers#ratacharm_sync_view` lo dà a ogni componente tra gli assign, e il probe di
    `ratacharm_layout_slots` lo dà agli slot che il Layout legge in `panes`. Il draw non usa
    `@screen_area`: usa solo l'area che riceve (PR #27).
15. **Protocollo `open?`.** `ControllerHelpers#ratacharm_open_slot?` legge `open?` (senza
    argomenti) sul componente di ogni pane, dal memo `@slots`: i pane dei componenti aperti
    hanno il bersaglio del mouse dopo gli altri, tra loro nell'ordine dei pane; i focus slot
    no. Contano solo gli slot dichiarati con `slot` (uno slot risolto da un metodo resta
    nell'ordine dei pane), e un `open?` che vuole argomenti vale chiuso. Rispondono Select (tendina aperta), Form (campo attivo aperto), Block (il figlio) e
    Toast (sempre: per contratto è registrato e disegnato per ultimo). Un Form o un Block
    aperto copre tutto il pane con `Component.cover`, perché il bersaglio è tutto il pane
    (PR #47).

## Catalogo

Stato: `esiste` (c'era prima del lavoro del 2026-10-25), `fatto` (aggiunto o completato in
quel lavoro).

### Widget RatatuiRuby

| Componente | Widget | Interazione prevista | Stato |
|---|---|---|---|
| `List` | List + ListState | tasti (pagine per altezza, home/end), click, rotella; `filter:`, `keymap:`, `selected_index:`, righe stilizzate | fatto (nav) |
| `Table` | Table + TableState | come List; ordinamento (`sort_by!`, `toggle_sort`, click sull'header); righe Hash/String | fatto (nav) |
| `Tabs` | Tabs | frecce, h/l, home/end, click; invio → selected(indice); barra che scorre | fatto (nav) |
| `Block` | Block | contenitore: bordo/titolo, bordo di focus, inoltra eventi al figlio con coordinate interne | fatto |
| `Paragraph` | Paragraph | testo statico o vivo, wrap, allineamento, stringhe ANSI | fatto |
| `Gauge` | Gauge | `value`/`total`, `advance`, `progress(event)` da `on_task_progress` | fatto |
| `LineGauge` | LineGauge | come Gauge, una riga | fatto |
| `Sparkline` | Sparkline | `push` con finestra mobile (`capacity`) | fatto |
| `BarChart` | BarChart | barra evidenziata con frecce/click, enter → selected | fatto |
| `Chart` | Chart | dataset/assi o `series:`; cursore con frecce, enter → selected(punto) | fatto |
| `Canvas` | Canvas + forme | click → selected(coordinate del canvas) | fatto |
| `Calendar` | Calendar | date picker: frecce giorno/settimana, pagine mese, click, enter → selected(Date) | fatto |
| `Scrollbar` | Scrollbar | click sulla traccia, drag, rotella → changed(posizione) | fatto |
| `RatatuiLogo`, `RatatuiMascot` | omonimi | solo disegno | fatto |
| (helper) | Clear, Center, Overlay, Cursor | usati dentro i componenti, non componenti | — |

### Parità con Charming

| Componente | Equivalente Charming | Stato |
|---|---|---|
| `TextInput`, `TextArea`, `Form`, `Select`, `Modal`, `Image` | omonimi | esiste |
| `Button` | Button | esiste |
| `Tree` | Tree (`cursor_index:`, `keymap:`, `expanded:`, chiave `id:`) | fatto (nav) |
| `Viewport` | Viewport (`wrap:`, `follow:`, `offset:`, `column:`, `keymap:`, `at_bottom?`, scroll orizzontale) | fatto (nav) |
| `Palette` | CommandPalette | esiste |
| `Sidebar` | Shell::Sidebar | esiste |
| `Tabs` | TabBar | esiste |
| `Progressbar` | Progressbar (sottoclasse di LineGauge con le keyword Charming) | fatto |
| `Spinner` | Spinner (riusa `Charming::Components::Spinner::STYLES`) | fatto |
| `ActivityIndicator` | ActivityIndicator | fatto |
| `Stopwatch`, `Timer` | Stopwatch, Timer (testo di Charming: ora, poi etichetta) | fatto |
| `Badge`, `Breadcrumbs`, `StatusBar`, `EmptyState`, `Toast`, `Paginator` | omonimi | fatto |
| `MultiSelectList`, `Filepicker`, `Autocomplete` | omonimi | fatto |
| `HelpOverlay`, `Markdown`, `Audio` | omonimi | fatto |
| `Embed` | qualsiasi componente Charming: render ANSI → span, eventi inoltrati | fatto |
| `Form::Confirm`, `Form::Multiselect`, campi `note:` e `help:` | `Form::Confirm`, `Form::Multiselect`, `Form::Note` | fatto (fix input) |
| (builder) | `controller.form(name) { input …; confirm … }` | via `Embed` del Form Charming |

Le parti di presentazione di Charming senza componente (`ui/`, `layout/`, `templates/`) sono
il toolkit a stringhe che ratacharm sostituisce con `RatatuiRuby::Layout`, i widget ratatui e
`Ratacharm::Layout` (DSL `layout`, decisione 8). `Spring` e
`Projectile` (fisica delle animazioni) funzionano senza cambi.
