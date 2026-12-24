# RatatuiRuby 1.5.2: comportamenti da conoscere

Fatti controllati con test o script headless. Le insidie del contratto con Charming stanno in
[integrazione-charming.md](integrazione-charming.md).

## Panic (Ruby `fatal`, non intercettabile: l'app muore)

| Caso | Protezione in ratacharm |
|---|---|
| `Widgets::Clear` su celle fuori dal buffer | `ClippedFrame` ritaglia ogni rettangolo |
| `Gauge` / `LineGauge` con `ratio` fuori da 0..1 o NaN (ratatui fa `assert`) | `ClippedFrame#safe` porta il ratio in 0..1 (NaN → 0), anche nei figli di Block, Layout, Overlay e Center (ICH-334) |
| `BarChart` con migliaia di barre, in tutte e due le direzioni: ratatui somma la larghezza delle barre in u16, la somma va in overflow (16_390 barre con i default, 1873 con `bar_width: 30` e `bar_gap: 5`, 32_770 orizzontali con `bar_width: 1`), sembra entrare nel pane e ratatui disegna fuori dal buffer. Il panic dipende dal resto della somma: 16_374 barre non vanno in panic | `Components::BarChart` passa a ratatui solo le barre che entrano (`first(fitting)`, ICH-316) |

Una view che disegna sul frame del Renderer passa sempre da `ClippedFrame`. Chi chiama
`RatatuiRuby.draw` da solo non ha queste protezioni.

Blocco (peggio di un panic: 100% CPU, nessun segnale arriva a Ruby, serve SIGKILL):
`Widgets::Canvas` e `Widgets::Chart` con un limite finito enorme (`[0, 5e306]` in un Canvas,
`[0, 5e307]` in un Chart; la soglia dipende dal pane): `Painter#get_point` dà `usize::MAX` e il
ciclo della Line non finisce. Bloccano anche i limiti in ordine inverso (`[100, 0]`) con una
coordinata NaN: ogni punto è fuori, e `cohen_sutherland::clip_line` non esce dal ciclo. Con limiti
normali, uguali compresi, una forma o un campione enorme, infinito o NaN non blocca, ma si può
disegnare nel posto sbagliato. NaN e Infinity nei limiti non bloccano. Con un limite che non ha
`abs < 1e300` (falso anche per NaN e infiniti):

- `ClippedFrame#safe` toglie le forme al Canvas grezzo e i dataset al Chart grezzo, anche dentro
  Block, Layout, Overlay e Center (ICH-584); fa lo stesso con i limiti in ordine inverso;
- `Components::Canvas` disegna solo lo sfondo e ignora il mouse (ICH-335, ICH-585);
- `Components::Chart` usa su quel lato il limite predefinito (ICH-201), e scarta i campioni fuori
  soglia (CD-04). Se il limite predefinito non supera quello rimasto (`[5, Infinity]` con dati da
  1 a 3), allarga quello rimasto come un valore solo: asse da 5 a 6. Il predefinito di una serie
  costante è già allargato: `[5, 5]` con `[5.5, Infinity]` dà un asse da 5.5 a 6.

Il confronto va fatto sul Float: `10**300 < 1e300` è vero, `(10**300).to_f < 1e300` no.

## Errori Ruby e limiti

- `Widgets::Sparkline`: i valori sono `u64`. Un valore negativo solleva `RangeError` al draw,
  i float vengono troncati con `Integer()` (una serie in 0..1 disegna barre vuote).
- `Widgets::BarChart` / `Sparkline`: valori e `max:` sono `u64`; oltre `2**64 - 1` (e con
  `max:` negativo) RatatuiRuby solleva `RangeError` al draw. I componenti fanno il clamp a
  `0..2**64 - 1` (CD-03), e un `max:` NaN torna alla scala automatica. Vicino a u64::MAX la
  scala di ratatui va in overflow e la barra resta vuota.
- `Widgets::Paragraph`: `wrap: true` vuol dire sempre `Wrap { trim: true }`, quindi il testo
  a capo perde l'indentazione iniziale. Non c'è un'opzione per cambiarlo.
- Il contenuto delle celle perde i `\t` (`"a\tb"` diventa `"ab"`). `Ansi.text` li espande
  fino al tab stop successivo (ogni 8 colonne di display); chi passa stringhe proprie ai
  widget deve espanderli da sé.
- Testo non UTF-8: `Widgets::List` e `Widgets::Paragraph` disegnano giusta una String che Ruby sa
  convertire in UTF-8 (ISO-8859-1, Windows-1252, Shift_JIS, UTF-16). Non leggono una String con
  byte non ASCII in BINARY o US-ASCII, con UTF-8 non valido (`"a\xFFb"`), con un carattere senza
  mapping Unicode (`\x81\xAD` in Windows-31J) o in una codifica senza convertitore in Ruby
  (Windows-1258): da sola solleva `TypeError`, come tra gli `items:` di una List; in un Array, un
  Paragraph la salta in silenzio. ratacharm passa il testo da `Ansi.utf8`, che dà sempre UTF-8
  valido (ICH-353, 2026-12-04; ogni caso riprovato il 2026-12-23).
- `Widgets::Paragraph` solleva `TypeError` al draw anche se `text:` è un Symbol, un numero o un
  altro oggetto; accetta `nil` (vuoto), `Text::Line`, `Text::Span`, una String che sa leggere e un
  Array di Line, Span e String: nell'Array salta in silenzio ogni altro elemento, `nil` compreso.
  `Ansi.paragraph_text` converte il testo di un'app, elementi di un Array compresi (decisione 27);
  `Components::Paragraph` non lo usa e lascia passare gli Array come sono (ICH-829). Il titolo di
  `Widgets::Block` prende invece il `to_s` di ogni oggetto, anche di una Line, che mostra il suo
  `inspect` (ICH-388, 2026-12-23).
- `Widgets::Block#inner(area)` (il metodo Ruby) differisce dal renderer Rust:
  - solleva `NoMethodError` se `borders:` è un Symbol (`:all`), che il renderer accetta;
  - ignora la riga del titolo quando manca il bordo superiore.
  `Components::Block` compensa entrambi i casi.
- `Widgets::Block` ha `borders: [:all]` come default: un Block usato solo come sfondo deve
  passare `borders: []` (bug THEME-1).
- `ListState#select_next` è ottimista: i componenti fanno il clamp degli indici.
- `inject_test_event` accetta solo caratteri ASCII: un carattere non ASCII arriva come `:null`.
  La coda è globale e `restore_terminal` non la svuota: serve `RatatuiRuby.clear_events`.
- `resize_terminal` ridimensiona solo il terminale di test (crossterm si ridimensiona da solo).
- `render_widget` salta in silenzio gli oggetti che non conosce: la scelta del renderer Rust
  usa il nome esatto della classe, quindi anche una sottoclasse di `Paragraph` non disegna
  nulla. `ClippedFrame#render_widget` disegna i componenti e le view ratacharm con
  `draw(frame, rect)`. Dentro i contenitori ratatui (`Block children:`, `Overlay`, `Center`,
  `Layout`) un componente ratacharm resta invisibile.
- `Rect#to_ary` esiste: `Array#flatten` trasforma i Rect annidati di `Layout.split` in interi.
  Usa `flatten(1)`.
- `Canvas` ignora `Shape::Point`: per un punto usa una `Shape::Line` di lunghezza zero.
- `poll_event(timeout: 0.0)` non blocca: è la base di `Backend#input_pending?`.
- Terminale chiuso (finestra, SSH, pane tmux): `poll_event` entra in crossterm 0.29
  (`src/event/source/unix/mio.rs:95`), dove il loop di `read()` non esce né con `Ok(0)` né
  con un errore diverso da `WouldBlock`. Gira in `rb_thread_call_without_gvl` senza funzione
  di sblocco (`ext/ratatui_ruby/src/events.rs:391`): CPU al 100%, nessun trap Ruby, serve
  SIGKILL. Protezione (ICH-314): `Backend#poll` aspetta in Ruby sul tty (fd 0 se è un tty,
  altrimenti `/dev/tty`, come crossterm) e chiama `poll_event(timeout: 0.0)` solo se il tty
  ha byte o se l'ultima chiamata ha dato un evento. Un tty leggibile con 0 byte, o `EIO`
  dall'ioctl `FIONREAD`, è un hangup: `EOFError`. Resta la race tra il controllo e
  `poll_event`, solo durante l'input. `IO#nread` non esiste più in Ruby 4.0.
- Resize e primo tasto (ICH-589). Dal primo `poll_event` crossterm riceve SIGWINCH e mette
  il resize in coda. Se la stessa attesa di crossterm vede il segnale e un tasto, il ramo del
  segnale restituisce il resize senza leggere il tty (`src/event/source/unix/mio.rs:122`). mio
  è edge-triggered, quindi il tasto resta nel kernel finché non arriva un altro byte, e
  `Backend#poll_now` dorme con il tty leggibile. Mentre è inattivo crossterm non vede
  SIGWINCH: `Backend#poll` confronta la struct `winsize` intera (`ioctl` `TIOCGWINSZ`, pixel
  compresi: il kernel manda SIGWINCH anche per i soli pixel, e `IO#winsize` ha solo righe e
  colonne) con quella presa alla prima attesa. Se è cambiata, chiama subito `poll_now(0.0)`:
  crossterm consuma il suo resize mentre nessun tasto aspetta, e il resize arriva una volta
  sola. Restano due casi: un tasto che arriva entro circa 50 ms dal SIGWINCH, prima del
  controllo da inattivo, e un resize che torna alla dimensione di prima entro 50 ms. In
  entrambi il tasto resta non letto fino al byte successivo.
- ridisegno completo (ICH-376): RatatuiRuby non espone `Terminal::clear`, quindi
  `Renderer#invalidate` fa disegnare al `render` seguente due frame di soli spazi, uno con lo
  stile `hidden` e uno senza. Uno solo non basta: ratatui-core 0.1.0 confronta anche la cella di
  coda di un'emoji VS16 (`❤️`) e, se è diversa, la scrive senza riposizionare il cursore; dove
  l'emoji è larga 2 (tmux, Ghostty) la riga si sposta di una colonna. Dal frame vuoto il diff
  parte come al primo frame. I due frame servono anche quando la dimensione cambia, dove ratatui
  pulisce già da solo: il suo `\e[2J` prende lo sfondo che un altro programma ha lasciato
  acceso, e gli spazi restano colorati fino al resize seguente (tmux, 2026-12-22). Anche il primo
  frame esce con quello sfondo: ratatui lo azzera solo a fine draw, quindi è il secondo a scrivere
  gli spazi puliti. Il costo accettato è di circa due schermate di byte per resize: 25 KB a
  201x60. ICH-804 segue la richiesta del binding a ratatui_ruby, ma `Terminal::clear` usa lo
  stesso `\e[2J`: prima di metterlo al posto dei due frame prova lo sfondo lasciato acceso.
- crossterm legge al massimo 1 KB per `read()` e il resto solo quando arrivano byte nuovi
  (epoll edge-triggered): oltre 1 KB arretrato, `poll_event` dà `None` con il tty ancora
  leggibile. `Backend#poll_now` allora aspetta il timeout invece di girare al 100% (review
  di ICH-314, F1). L'input rimasto arriva con il byte successivo, come prima di ICH-314.
- Il percorso con l'attesa sul tty vale solo se crossterm tiene il tty in raw mode (`echo?`
  falso). Senza tty (`ENXIO` su `/dev/tty`) o con un tty con echo, cioè sul terminale di
  test di RatatuiRuby, `Backend#poll` chiama `poll_event(timeout:)` come prima.
- crossterm 0.29 non scrive nessun colore se `NO_COLOR` non è vuoto. L'`Image` di Kitty
  codifica l'id nel colore, quindi con `NO_COLOR` mostra il testo di `fallback:`: quella di
  ratacharm lo fa da sola, quella di Charming con `Patches::NoColorImage` (ICH-768). crossterm
  legge `NO_COLOR` una volta sola, al primo colore. `RatatuiRuby::Terminal.force_color_output(false)`
  toglie i colori senza `NO_COLOR`: lì le due `Image` lasciano ancora celle vuote.
- Uno span che comincia con un grafema a larghezza zero (U+0301, U+FE0F, U+FF9E) lo perde: il
  grafema non ha una cella. `Ansi.line` rimette quindi intero, nello span dove comincia, ogni
  grafema che un SGR taglia, e usa i grafemi di Ruby (`each_grapheme_cluster`). Ruby 4.0.7
  (Unicode 17) e ratatui dividono allo stesso modo 16 casi di confine: segni combinanti,
  U+102B (cella sua), dakuten a mezza larghezza, congiunti devanagari, bandiere, sequenze ZWJ,
  toni della pelle, jamo, U+0600 (PR #37, 2026-12-05). ratatui_ruby 1.5.2 usa la crate
  `unicode-segmentation` 1.12.0 (`Cargo.lock` della gem): se la sua versione Unicode e quella
  di Ruby dividono un caso in modo diverso, un grafema può finire nello span sbagliato. Fa
  danno solo il caso in cui ratatui unisce ciò che Ruby separa: lo span dopo l'SGR comincia
  con un'estensione, e ratatui la perde. La larghezza non è additiva sui pezzi di un
  grafema (`✈` 1, U+FE0F 0, insieme 2): i tab si misurano dopo.
- ratatui non disegna i caratteri di controllo (`char::is_control`, lo stesso insieme di
  `[[:cntrl:]]` in Ruby), ma `RatatuiRuby::Text.width` conta una colonna per ognuno: toglili prima
  di misurare (ICH-401).
- `RatatuiRuby::Text.width` di una stringa intera può dare meno colonne di quelle disegnate: «لا» e
  «ក្ក» misurano 1 e ratatui ne disegna 2. La somma sui grafemi di Ruby è giusta per l'arabo, non per
  il khmer, che Ruby tiene in un grafema solo e ratatui divide in due celle (ICH-834, 2026-12-24).
- `Widgets::Paragraph` ignora la parte orizzontale di `scroll:` per una Line con allineamento
  diverso da Left, e la passa come u16. Il Viewport taglia quindi le righe in Ruby e non usa
  `scroll:` (ICH-208).

## Colori

I colori del tema arrivano dal rendering ANSI di Charming (`Ratacharm::Theme`), quindi seguono
`Charming::UI::ColorSupport.level`: truecolor (`"#rrggbb"`), 256 colori indicizzati, 16 colori
o nessuno (`NO_COLOR`). La suite fissa `level = :truecolor` in `spec/spec_helper.rb`: una spec che
lo cambia lo rimette a `:truecolor`, non a nil, che con `NO_COLOR=1` vale `:none`.

I colori convertiti dipendono anche dallo sfondo (`UI::Background.dark?`): chi li tiene in cache
mette `Theme.terminal_colors` nella chiave, come `Theme` e `Markdown` (ICH-379). A `:none` un token
con il solo colore dà nil, e `theme_style(token, fallback)` usa il ripiego. È voluto: nei temi
integrati `:footer` ha solo colori, e il ripiego in negativo tiene visibile la StatusBar.
