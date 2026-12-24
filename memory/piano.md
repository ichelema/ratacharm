# Piano di lavoro

Obiettivo del progetto e piano della revisione completa del 2026-11-06 (ICH-314…ICH-417). Lo
stato di ogni issue è in Linear; quelle aperte hanno una riga RC- in [bug.md](bug.md). Il
prossimo passo è in [handoff.md](../handoff.md).

## Obiettivo (richiesta dell'utente, 2026-10-25)

1. Integrazione completa con RatatuiRuby: tutti i widget, con un componente interattivo dove
   l'interazione ha senso.
2. Integrazione perfetta con Charming: un equivalente di ogni componente Charming, runtime,
   temi, generatori.
3. Correggere i bug dei widget esistenti e i bug evidenti incontrati lungo il lavoro, anche
   fuori dai widget. I bug di charming si correggono dentro ratacharm.
4. README aggiornato e suite di test completa.

**Criterio di fine:** tutti i widget integrati e funzionanti, suite di test completa e verde.

## Avanzamento

- Fondamenta, generatori, 44 componenti, audit e fix fino al 2026-11-06: storia, cause ed esiti
  in `git log`.
- Revisione completa (2026-11-06): 104 finding, issue ICH-314…ICH-417. Report e analisi in
  [REPORT_REVIEW.md](../REPORT_REVIEW.md).
- F1 chiusa: ICH-314…ICH-324, PR #4…#11.
- F2 chiusa: ICH-325…ICH-332, PR #12…#16. La PR #14 ha chiuso anche ICH-383 e ICH-384 della F7.
- F3 chiusa: ICH-333…ICH-343, PR #17…#22, #25 e #26. Le PR #23 e #24 hanno chiuso ICH-209 e
  ICH-589, fuori dalla revisione. La review della PR #26 ha aperto ICH-629, chiusa con la
  PR #27.
- F4 chiusa: ICH-344…ICH-355, PR #28…#37. La PR #37 ha corretto anche, fuori dall'issue, il
  grafema che un SGR taglia in `Ansi.line`.
- F5 chiusa: ICH-356…ICH-371, PR #38…#47, #49 e #51. Le PR #48 e #50 hanno chiuso ICH-687 e
  ICH-202, fuori dalla revisione.
- F6 chiusa: ICH-372…ICH-379, PR #52…#57 e #61. Le PR #58 e #59 hanno chiuso ICH-211 e ICH-813,
  fuori dalla revisione. La PR #61 ha chiuso anche ICH-403 della F8 e ICH-768.
- F7 chiusa: ICH-380…ICH-387, PR #14, #62 e #63. La PR #63 ha chiuso anche ICH-210, fuori dalla
  revisione.

## Le issue in Linear

Ogni finding della revisione completa ha una issue nel progetto Linear Ratacharm.

- La gravità è la priorità: critical = Urgent, high = High, medium = Medium, low = Low.
- L'effort è la stima in taglie (XS…XL).
- L'ordine della revisione è il numero nel titolo (`[001]`…`[104]`), la fase è la milestone
  (F1…F9). Dal 2026-12-22 l'ordine di lavoro è quello di «Gruppi di lavoro».
- I numeri ICH seguono l'ordine: ICH-314 è la prima issue, ICH-417 l'ultima.
- Le relazioni "blocks" di Linear indicano le dipendenze tra gruppi diversi. Dentro un gruppo non
  se ne creano: `2_work-issue` si ferma se il bloccante non è chiuso.
- La sezione «Collegamenti» della descrizione può avere la riga «Nella stessa PR». È superata da
  «Gruppi di lavoro»: per esempio ICH-390 citava ICH-391, ma era nel gruppo delle sole spec.
- Ogni issue rimanda alla sua sezione di [REPORT_REVIEW.md](../REPORT_REVIEW.md), con scenario,
  prova e correzione proposta. La riga RC- in [bug.md](bug.md) c'è solo finché l'issue è aperta.

## Fasi

| Fase | Issue | Obiettivo |
|---|---|---|
| F1 — Critical, high e harness di test | ICH-314…ICH-324 (11) | L'app esce e salva la sessione quando il terminale si chiude, i quattro high sono chiusi, e `run_app`, `key_event` e `type` si comportano come il terminale vero: ogni correzione successiva parte da una spec rossa affidabile. |
| F2 — Generatori, CLI e gemspec | ICH-325…ICH-332 (8) | I generatori rifiutano ACTION e nomi che scrivono fuori dall'app o producono codice che non carica; il gemspec accetta solo charming 0.4.x finché ratacharm usa interni privati di Charming. |
| F3 — Panic e aree visibili | ICH-333…ICH-343 (11) | Niente panic, RangeError o draw senza fine con valori estremi. Componenti e bersagli del mouse usano l'area davvero disegnata, anche dopo un resize durante l'ErrorScreen. |
| F4 — Testo ANSI e UTF-8 | ICH-344…ICH-355 (12) | Ansi riconosce gli SGR truecolor incompleti, il colore della sottolineatura e gli escape non CSI; `Ansi.utf8` converte anche ISO-8859-1, Windows-1252 e Shift_JIS. |
| F5 — Controller, focus e input | ICH-356…ICH-371 (16) | Slot e assign con qualsiasi nome non rompono draw, View e palette di Shell. Select, Autocomplete, TextInput e Toast scelgono, scorrono e restituiscono il focus come documentato. |
| F6 — Terminale reale e runtime | ICH-372…ICH-379 (8) | Sul terminale vero la shell torna normale se l'avvio fallisce, il mouse riporta solo i movimenti richiesti e lo schermo si ridisegna dopo resize e SIGCONT. |
| F7 — Generatori ed esempi: difetti low | ICH-380…ICH-387 (8) | L'app generata parte anche installata come gem, i generatori scrivono solo nella radice di un'app, ed esempi e layout generato fanno ciò che promette il README. |
| F8 — Componenti: difetti low | ICH-388…ICH-409 (22) | I componenti non sollevano su testo che non è una String o su `nodes: nil`, e trattano stili, tab, escape e numeri come dicono la loro documentazione e Charming. |
| F9 — Spec mancanti e rischi futuri | ICH-410…ICH-417 (8) | Le spec fermano le mutazioni che oggi passano in Table, Tabs, MultiSelectList, Calendar, Image e Scrollbar; `Result.changed` resta sicuro con un futuro `on_change` di Charming. |

## Vincoli sull'ordine

- ICH-325 limita il gemspec a charming 0.4.x. Il vincolo si alza solo dopo la suite sulla
  nuova minor e dopo ICH-417. Il checkout Windows della PR #26 di Charming resta 0.4.x.
- Una spec che copre codice già corretto viene prima della correzione che tocca quel codice. Le
  sole spec della revisione sono chiuse (gruppo 1, PR #60).
- Su `ansi.rb`, `select.rb` e `text_input.rb` lavora una PR alla volta.

## Gruppi di lavoro

Un gruppo è un ciclo: un worktree, un branch, una PR (decisione 25 di
[decisioni.md](decisioni.md)). I gruppi coprono le issue aperte.
Il prossimo gruppo è il primo della tabella con issue aperte. Le issue sono nell'ordine in cui
lavorarle e in cui passarle ai comandi. Con la chiusura l'issue esce dalla tabella, e la riga esce
quando il gruppo è vuoto.

| # | Gruppo | Issue | Motivo e vincoli |
|---|---|---|---|
| 8 | Numeri estremi | ICH-405, ICH-406, ICH-201, ICH-584 | `chart.rb`; ICH-584 usa la stessa soglia 1e300 in `ClippedFrame#safe` |
| 9 | Tab nel testo | ICH-409, ICH-203 | `Ansi.expand_tabs` |
| 10 | Codici ANSI | ICH-714, ICH-407, ICH-204 | `Ansi.text`; ICH-204 usa la scelta di ICH-407 e il Toast di ICH-409 |
| 11 | Focus | ICH-408, ICH-205, ICH-767 | Block con una View e fermate di Tab |
| 12 | Table | ICH-200, ICH-206 | Stessa `table.rb`; ICH-200 comprende anche il click sull'header con larghezze di default su 6, 7 e 9 celle; ICH-206 tocca anche il filtro di List |
| 13 | Patch di Charming | ICH-641, ICH-807, ICH-417, ICH-828 | Stesso `patches.rb`; codice delicato, tranne ICH-828 (il player audio) |
| 14 | Controlli dei generatori | ICH-574, ICH-575, ICH-563, ICH-824 | `ModuleNameCheck` e `ActionNameCheck`; ICH-824 controlla file e route prima di scrivere, come ICH-575 per le classi |
| 15 | Nomi che collidono | ICH-667, ICH-721, ICH-718 | La scelta di ICH-667 decide se `theme` entra tra i nomi riservati di ICH-721 |
| 16 | Palette e `render` | ICH-715, ICH-716 | Stesso ripiego `render("")` di Shell; riproduci prima ICH-715 |
| 17 | Backend | ICH-553, ICH-583, ICH-799 | ICH-583 e ICH-799 stanno in `Backend#poll`; ICH-799 può restare senza soluzione |
| 18 | Upstream | ICH-534, ICH-535, ICH-804, ICH-770, ICH-632 | Ricerca e segnalazioni, poco codice; una issue su un repository esterno si apre solo con l'ok dell'utente |
| 19 | Tendina in Form e Block | ICH-712 | Da sola: cambia il pane del Form verso l'alto |
| 20 | Solo tasto sinistro | ICH-722 | Da sola: tocca circa 12 componenti |
| 21 | Offset delle liste | ICH-672 | Da sola: `ListState` non ha un setter dell'offset |
| 22 | Modificatori con `NO_COLOR` | ICH-818 | Da sola: la causa è in crossterm, va scelto dove correggere |
| 23 | Cartella dell'app | ICH-825, ICH-826 | Generatori ed eseguibile che dipendono dal percorso o dalla cartella corrente |
| 24 | Slot senza pane | ICH-827 | Da sola: cambia il focus in `controller_helpers.rb`; la regola è la decisione 28 |
| 25 | Testo dei componenti | ICH-829, ICH-830, ICH-831 | ICH-830 comprende il caso corretto da ICH-829; ICH-830 e ICH-831 toccano `contract_spec.rb` |
| 26 | Larghezza del testo | ICH-834, ICH-835 | Stesso `viewport.rb`; ICH-834 tocca anche Toast, Badge, Tabs, Breadcrumbs, Progressbar, HelpOverlay, TextInput ed `Ansi.expand_tabs` |

- Un'issue che si blocca (non si riproduce, o chiede una scelta lunga) esce dal gruppo e le altre
  proseguono.
- Un'issue nuova entra nel gruppo aperto che tocca lo stesso punto del codice; se non c'è, è un
  gruppo nuovo in fondo. Non mettere due issue delicate con cause diverse nello stesso gruppo.
- Dipendenze tra gruppi, in Linear come "blocks": ICH-409 → ICH-204.

## Issue fuori dalla revisione, dentro l'ordine

Issue aperte prima della revisione completa, con le issue da fare prima e il motivo. Il gruppo di
ognuna è in «Gruppi di lavoro», che prevale sulla fase indicata qui.

- ICH-201: in F8, dopo ICH-406: stessa `chart.rb`; la soglia dei limiti estremi c'è già da
  ICH-335.
- ICH-205: in F8, dopo ICH-408: stesso Block con figlio View.
- ICH-204: in F8, in fondo alla fase: usa l'`Ansi.text` di ICH-345 e ICH-347, la scelta di
  ICH-407 sugli SGR e il Toast di ICH-409.
- ICH-200 e poi ICH-206: in F9, dopo ICH-410 e ICH-411, le cui spec fissano colonne e
  ordinamento della Table.
- ICH-203: in F9, dopo ICH-409, che tocca i tab.

## Issue nate durante il lavoro

- ICH-818 (dal piano di ICH-768, medium): con `NO_COLOR` crossterm scrive un reset (`\e[;m`) dopo i
  modificatori di ogni cella che cambia colore: spariscono grassetto e negativo, e con loro il
  segno del focus. Si vede solo sui byte di un PTY, non con `get_cell_at`.
- ICH-553 (da ICH-324, low): lo spazio indivisibile scritto con AltGr su Windows resta un chord.
- ICH-563 (dalla review di ICH-326, low): `generate controller` accetta un'ACTION con il nome
  di un metodo del controller, come `initialize`.
- ICH-574 e ICH-575 (dalla PR #15, medium, classe "Validazione dei generatori", con ICH-381):
  un namespace esplicito è rifiutato da screen, view e controller; screen e controller non
  confrontano `NOMEState` e `NOMEController` con i file dell'app.
- ICH-583 (dal verify di ICH-335, low): un resize subito dopo il primo frame non ridisegna fino
  al primo input, e quel click usa la geometria vecchia. La causa non è quella di ICH-589.
- ICH-799 (dal piano di ICH-376, low): un resize che torna alla dimensione di prima durante
  un'azione lenta di un timer o di un task non arriva all'app, che non ridisegna tutto lo
  schermo. Stesso punto di ICH-583, `Backend#poll`.
- ICH-584 (dal verify di ICH-335, medium, classe "Numeri fuori dal dominio di ratatui"): un
  `Widgets::Canvas` grezzo con limiti enormi blocca ancora l'app. Il punto è
  `ClippedFrame#safe`, lo stesso del BarChart grezzo (punto 11 di
  [punti-aperti.md](punti-aperti.md)).
- ICH-632 (dal verify di ICH-629, low): dopo l'inizio di un report del mouse senza la fine
  (`\e[<0;`) l'app ignora ctrl+c e `q` inviati subito dopo. La causa non è ancora controllata:
  parser di crossterm oppure `Backend`.
- ICH-641 (dal piano di ICH-352, medium, classe "Modalità errore di Charming"): il log di
  `error_response` solleva quando la cartella dell'app non è ASCII e il messaggio non ASCII
  ha un'altra codifica, e l'app esce prima dell'ErrorScreen. Il log deve ricevere il
  messaggio originale, quindi la patch di ICH-352 sull'ErrorScreen non lo copre.
- ICH-667 (dalla review della PR #40, priorità media, classe "Nomi che collidono con i
  metodi"): uno slot con un pane del layout chiamato `theme` arriva al layout come assign
  `theme:`, e `View#theme` lo usa come tema dell'app (`NoMethodError` su `style`). Il piano
  sceglie tra nome riservato e tema separato dagli assign. Collegata a ICH-363.
- ICH-672 (dalla review della PR #42, low, label Improvement, classe "Offset di scroll delle
  liste"): `List.rewind` e `Tree#rewind` riportano l'evidenziazione in fondo alla finestra, e
  un pane che cresce di una riga fa saltare la finestra di più righe. Lo spostamento minimo
  (offset `count - height`) chiede un'altra via, perché `ListState` di RatatuiRuby 1.5.2 non ha
  un setter dell'offset.
- ICH-712 (dalla PR #49 di ICH-370, low, classe "Area disegnata ≠ area del mouse"): la
  lista di un Select o di un Autocomplete dentro un Form o un Block resta sotto il campo
  anche quando sotto non c'è spazio: il pane non viene da `rect`. Limite nel README, «Known
  limits».
- ICH-714 (dalla review della PR #29, low, classe "Escape ANSI"): `Ansi` toglie interi gli
  SGR con i sotto-parametri separati dai due punti (`\e[58:5:31m`, `\e[4:3m`), e con loro gli
  altri codici della stessa sequenza.
- ICH-715 (dalla seconda review della PR #44, low): con la palette di Shell aperta o appena
  chiusa, una schermata disegnata solo da un timer mostra il corpo vuoto di `render("")` fino
  al tick dopo. Tocca la decisione 23 di [decisioni.md](decisioni.md); da riprodurre prima.
- ICH-716 (dalla seconda review della PR #44, low, classe "Area disegnata ≠ area del
  mouse"): dopo un `draw` con pane, un `render` di una String tiene bersagli e focus slot del
  `draw`, e click e tasti arrivano al componente nascosto. Stesso ripiego di ICH-715.
- ICH-718 (dalla review della PR #40, low, classe "Nomi che collidono con i metodi"): una
  sottoclasse di View che ridichiara solo la visibilità (`private :presence`) perde l'assign;
  `warn(uplevel:)` dietro un lettore indica un frame della gem; due spec fragili.
- ICH-721 (dalla PR #39, low, label Improvement, classe "Nomi che collidono con i metodi"):
  uno slot con il nome di un metodo di ControllerHelpers o Shell, o con il prefisso
  `ratacharm_`, rompe l'app lontano dalla causa; serve un errore alla dichiarazione.
- ICH-722 (dal piano di ICH-202, low, label Bug): `Form::Confirm`, `Form::Multiselect`, List
  (con MultiSelectList e Filepicker), Table, Tree, Tabs, Calendar, BarChart, Chart, Canvas,
  Breadcrumbs e Paginator scelgono o cambiano valore anche con il click destro o centrale.
  TextInput, TextArea, Toast, HelpOverlay e Modal restano a ogni tasto per scelta dell'utente.
- ICH-767 (low, aperta il 2026-12-17): un Toast chiuso che lascia subito il posto a un'altra
  notifica sullo stesso slot tiene il focus (limite di RC-OVL-2, ICH-371).
- ICH-770 (low, aperta il 2026-12-18): dopo un `init_terminal` fallito nello stesso processo
  crossterm crede ancora attivo il raw mode e un nuovo `init_terminal` non lo riaccende
  (limite di RC-ENV-2, ICH-373).
- ICH-534 e ICH-535 (da ICH-314): segnalazioni upstream. ICH-534 è il loop di `read()` di
  crossterm 0.29 su un tty chiuso; ICH-535 è la funzione di sblocco mancante in `poll_event` di
  ratatui_ruby. Finché mancano, resta la race tra il controllo dell'hangup e `poll_event` mentre
  arriva input.
- ICH-804 (dalla review di ICH-376, low): segnalazione upstream, il binding di
  `Terminal::clear` in ratatui_ruby. Da solo non sostituisce i due frame di `Renderer#wipe`: vedi
  [ratatui-ruby.md](ratatui-ruby.md).
- ICH-807 (dal verify di ICH-377, low, classe "Modalità errore di Charming"): dopo SIGTSTP e
  SIGCONT l'ErrorScreen resta vuota fino al tasto successivo. `ErrorModeResize` aggiorna le
  misure sul `ResizeEvent` di `notify_resize`, ma nessuno ridisegna.
- ICH-824…ICH-831 (low, aperte il 2026-12-23 dai punti aperti 18–25; ogni issue dice quali
  parti sono riprodotte e quali solo lette nel codice):
  - ICH-824: `generate screen` e `generate model` che si fermano a metà lasciano file nell'app.
  - ICH-825: in un percorso con `[1]` i generatori, `console` e i comandi del database non
    trovano l'app, perché Charming mette il percorso dentro il glob.
  - ICH-826: l'app installata come gem non parte sotto il `Gemfile` di un altro progetto.
  - ICH-827: uno slot del `focus_ring` il cui pane è sparito riceve ancora i tasti.
  - ICH-828: `Charming::Audio::Player#stop` manda un segnale a un pid già raccolto.
  - ICH-829 (classe "Testo non UTF-8, o che non è una String"): `Components::Paragraph` salta
    gli elementi di un Array che ratatui non sa leggere.
  - ICH-830 (label Improvement): la spec di contratto sul testo. Sette mutanti su 73 rompono
    List, Table, Tree o Form e oggi passano la suite.
  - ICH-831 (label Documentation): gli esempi non di slot nei commenti usano nomi senza prefisso.
- ICH-834 (dal gruppo 7, medium): `Text.width` dà al testo arabo e khmer meno colonne di quelle
  disegnate. Viewport, Toast, Badge e HelpOverlay perdono dei glifi, Tabs e Breadcrumbs sbagliano
  il click. La somma dei grafemi di Ruby basta per l'arabo, non per il khmer.
- ICH-835 (dal gruppo 7, low, label Performance): con `wrap: true` il Viewport ricalcola gli a capo
  due volte a ogni draw quando le righe superano il pane solo dopo l'a capo.

## Classi con un punto comune

Una modifica nel punto comune chiude più issue della classe.

| Classe | Punto comune | Chiude | A parte |
|---|---|---|---|
| Validazione dei generatori | un validatore unico da `ModuleNameCheck` (`lib/ratacharm/generators.rb`), per ogni comando e argomento | ICH-326, ICH-327, ICH-328, ICH-329, ICH-330, ICH-332 | ICH-381 (chiusa, PR #62: `CLI#require_app_root`, perché `ModuleNameCheck` non copre `component`, `layout` e `migration`); ICH-380, ICH-382 (pacchetto e messaggi della CLI) |
| `run_app` diverso dal percorso reale | Backend e Runtime di test in `lib/ratacharm/test_helper.rb:86` | ICH-317, ICH-318, ICH-319, ICH-320 | ICH-322, ICH-323 (riuso di `Backend#key_event`); ICH-321 (spec) |
| Nomi che collidono con i metodi | `read_over_object` (`lib/ratacharm/view.rb:97`) | ICH-359, ICH-360, ICH-361, ICH-362 | ICH-357, ICH-358 (prefisso sui metodi del mixin e sullo slot della palette) |
| Testo non UTF-8, o che non è una String | `Ansi.utf8` e, per il testo di un Paragraph, `Ansi.paragraph_text` (`lib/ratacharm/ansi.rb`) | ICH-353, ICH-388, ICH-389 | ICH-348, ICH-349, ICH-350, ICH-351, ICH-354 (un punto per componente); ICH-352 (percorso d'errore) |
| Escape ANSI | parser SGR e altri escape in `lib/ratacharm/ansi.rb` | ICH-344, ICH-345, ICH-346, ICH-347 | ICH-348, ICH-355, ICH-407 (ogni componente passa da `Ansi.text`) |
| Modalità errore di Charming | percorso d'errore di `Charming::Runtime` in `lib/ratacharm/patches.rb` | ICH-338, ICH-352, ICH-377, ICH-641, ICH-807 | ICH-320 (backend di test); ICH-325 (gemspec); ICH-372, ICH-417 |
| Area disegnata ≠ area del mouse | `Component.visible_area` (`lib/ratacharm/component.rb`), usato dal prepend `Component::VisibleArea` (ex `NonNegativeArea`), da `ControllerHelpers#ratacharm_mouse_target` e da `Layout` (PR #26), e da `Toast#rect` con lo schermo dato dal controller (PR #27) | ICH-341, ICH-342, ICH-343, ICH-629 | ICH-369 (chiusa, PR #47: protocollo `open?`), ICH-370 (chiusa, PR #49: `Select#rect` e `Autocomplete#rect` da `Component.dropdown`), ICH-712 (lista dentro un Form o un Block), ICH-687 (chiusa, PR #48: `ControllerHelpers#mouse_response`) |
| Numeri fuori dal dominio di ratatui | `ClippedFrame#safe` (`lib/ratacharm/renderer.rb`), già esteso ai figli dei contenitori (ICH-334); da estendere ad altri campi | ICH-316, ICH-334, ICH-335, ICH-337, ICH-584 | ICH-405 (Chart) |
| Offset di scroll delle liste | `List.rewind(state, count, height)` (`lib/ratacharm/components/list.rb:33`), usato da List, Select e `Form::Multiselect` (PR #42); Tree ha ancora la sua copia in `Tree#rewind` | ICH-340, ICH-364, ICH-672 | ICH-399 (chiusa, PR #66: `Viewport#settle`); ICH-339 e ICH-398 (spec) |

Una spec di contratto prova una classe su tutti i componenti, come
`spec/components/contract_spec.rb` per le aree vuote e, dalla PR #26, per i pane oltre lo
schermo. Finora è l'unico mezzo che ha fermato una classe intera.

Le issue della revisione di «Nomi che collidono con i metodi» sono chiuse dalla PR #40
(2026-12-06); resta ICH-667, nata dalla sua review. La spec di contratto è
stata valutata e non aggiunta: la regola è una sola, `View.reads_over_object?`, e le spec
puntuali su View, layout di prova e layout finale fermano tutti i 23 mutanti provati.

Le cinque issue della revisione sul terminale reale (ICH-314, ICH-324, ICH-373, ICH-375,
ICH-376) sono chiuse dalla PR #56 (2026-12-22). La spec di contratto contro il TTYBackend di
Charming è stata valutata e non aggiunta. I metodi che `Charming::Runtime` chiama e
`Ratacharm::Backend` non ha sono coperti da `init_terminal` (paste, focus, raw mode) oppure
sono limiti già seguiti: `install_resize_handler` (ICH-583, ICH-799) e la query OSC 11 (voce 27
di [integrazione-charming.md](integrazione-charming.md)). Gli altri invarianti hanno già una spec
in `hangup_spec`, `terminal_start_spec`, `backend_spec` o `renderer_spec`. Il reflect del
2026-12-22 consigliava invece una spec parametrica su PTY per i due backend.

Le issue della revisione di «Testo non UTF-8, o che non è una String» sono tutte chiuse, le
ultime (ICH-388, ICH-389) dalla PR #64 (2026-12-23). La spec di contratto è stata valutata, anche
con un reflect: conviene, ma non c'è ancora. In questa classe il punto comune non protegge tutti:
ogni componente deve ricordarsi di chiamare `Ansi.utf8`, `Ansi.text` o `Ansi.paragraph_text`,
quindi un componente nuovo può riaprirla. La issue è ICH-830; ICH-829 correggerà un caso rimasto.

## Perché 104 finding (sintesi)

L'analisi completa è in [REPORT_REVIEW.md](../REPORT_REVIEW.md), sezione "Perché 104 finding".

- 104 conta i sintomi, non i problemi gravi. Nell'uso normale solo 3 finding fanno uscire o
  bloccare l'app: ICH-314 (terminale chiuso), ICH-315 (uscita da Shell) e ICH-334 (Gauge
  annidato). 16 finding toccano l'utente nell'uso normale.
- 31 finding non sono difetti visibili oggi: 27 spec mancanti, 2 codici morti e 2 rischi
  futuri. Unendo i quasi duplicati, i difetti distinti sono 84. 87 finding hanno effort XS o
  S.
- 14 classi di causa coprono 95 finding. ratacharm traduce a mano lo stesso confine tra
  Charming e RatatuiRuby in 44 componenti. Le correzioni precedenti hanno chiuso casi, non
  classi: il testo non UTF-8 ha avuto tre ondate (ICH-199, ICH-212, ICH-228), e qui tornano
  altri 9 casi.
- La suite esegue il 99,84% delle righe, ma 27 mutazioni realistiche la passano: la spec che
  fallisce sul codice vecchio fissa il caso del bug, non il confine accanto.
