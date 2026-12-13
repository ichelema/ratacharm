# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/autocomplete"

# A language combobox under a log line, its pane sized by `height`; "q" is a
# bound key, so typing it proves captures_text? wins over bindings.
module AutocompleteSpecApp
  Rect = RatatuiRuby::Layout::Rect

  class ShowView < Ratacharm::View
    def panes(area) = {lang: Rect.new(x: 0, y: 1, width: area.width, height: lang.height)}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      lang.draw(frame, panes(area)[:lang])
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    key "q", :mark_q
    on_submit :lang, :chosen
    on_cancel :lang, :dismissed
    slot(:lang) { Ratacharm::Components::Autocomplete.new(suggestions: %w[ruby rails rspec python squirrel], placeholder: "language") }

    def show = draw(ShowView.new(lang: lang, log: @log))

    def mark_q = (@log = "q bound") && show

    def chosen(value)
      @log = "chose=#{value}"
      lang.value = ""
      show
    end

    def dismissed = (@log = "dismissed") && show
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

# The same combobox on the screen's last row, its pane from rect; a pick
# keeps the text, so the matches keep their rows.
module AutocompleteSpecBottom
  class ShowView < AutocompleteSpecApp::ShowView
    def panes(area) = {lang: lang.rect(AutocompleteSpecApp::Rect.new(x: 0, y: area.bottom - 1, width: area.width, height: 1))}
  end

  class HomeController < AutocompleteSpecApp::HomeController
    def show = draw(ShowView.new(lang: lang, log: @log))

    def chosen(value) = (@log = "chose=#{value}") && show
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::Autocomplete do
  let(:result) { Charming::Components::Result }
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }
  let(:suggestions) { %w[ruby rails rspec python] }
  let(:combo) { described_class.new(suggestions: suggestions) }

  def press_keys(component, *names) = names.map { |name| component.handle_key(key_event(name)) }.last

  def type_into(component, text) = text.each_char { |char| component.handle_key(key_event(char)) }

  def mouse_at(x, y, button: 0, **flags) = Charming::Events::MouseEvent.new(button: button, x: x, y: y, **flags)

  def rows(component, width: 12, height: 5) = screen_text(component, width: width, height: height).lines.map(&:rstrip)

  def cell(component, x, y, width: 12, height: 5)
    headless(width, height) do
      Ratacharm::Renderer.new.render(component)
      RatatuiRuby.get_cell_at(x, y)
    end
  end

  # ratatui raised TypeError on such a suggestion (expected String, Text::Span ..., got "caf\xC3\xA9").
  it "draws suggestions and a placeholder read in a C locale or as bytes as UTF-8, and filters them" do
    read = String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII) # File.read in a C locale
    bytes = "\xC3\xA9t\xC3\xA9".b # ENV, File.binread
    placeholder = String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII) # File.read in a C locale
    drinks = described_class.new(suggestions: [read, bytes, "tea"], placeholder: placeholder)

    expect(rows(drinks, height: 4)).to eq(["café", "> café", "  été", "  tea"])
    type_into(drinks, "é")
    expect(drinks.filtered_suggestions).to match([equal(read), equal(bytes)])
    expect(rows(drinks, height: 4)).to eq(["é", "> café", "  été", ""])
  end

  describe "a suggestion as given" do
    # A Latin-1 name from Dir.children (UTF-8 with a stray byte), the same read
    # as bytes, and text Ansi.utf8 transcodes: [suggestion, drawn as, a query].
    let(:latin) { String.new("caf\xE9.txt", encoding: Encoding::UTF_8) }
    let(:given) do
      [[latin, "caf\u{FFFD}.txt", "caf"], [latin.b, "caf\u{FFFD}.txt", "caf"],
        ["café.txt".encode(Encoding::ISO_8859_1), "café.txt", "café"], ["日本.txt".encode(Encoding::Shift_JIS), "日本.txt", "日本"]]
    end

    def submission(suggestion) = have_attributes(kind: :submitted, value: equal(suggestion))

    # Enter and clicks submitted the UTF-8 copy: opening "caf\u{FFFD}.txt" raised Errno::ENOENT.
    it "is what enter and clicks submit, while its UTF-8 copy draws and filters" do
      given.each do |suggestion, drawn, query|
        files = described_class.new(suggestions: ["tea", suggestion], value: query)

        expect(rows(files, width: 14, height: 2)).to eq([query, "> #{drawn}"])
        expect(files.filtered_suggestions).to match([equal(suggestion)])
        expect(press_keys(files, "enter")).to submission(suggestion)
        expect(files.handle_mouse(mouse_at(3, 1))).to submission(suggestion)
      end
    end

    # The UTF-8 copy was made once: after the app changed the name in place, the
    # row still showed the old name while enter and clicks sent the new one.
    it "draws the name enter and clicks submit after the app changes it in place" do
      name = "caf\xE9.txt".b
      files = described_class.new(suggestions: [name], value: ".")
      expect(rows(files, width: 14, height: 2)).to eq([".", "> caf\u{FFFD}.txt"])

      name.replace("t\xE9a.txt".b)
      expect(rows(files, width: 14, height: 2)).to eq([".", "> t\u{FFFD}a.txt"])
      expect(press_keys(files, "enter")).to submission(name)
      expect(files.handle_mouse(mouse_at(3, 1))).to submission(name)
    end

    # The matches narrowed below the highlight: the last row drew highlighted,
    # but enter read past the matches and sent the typed text.
    it "submits the highlighted row after the app narrows the matches in place" do
      first = "caf\xE9.txt".b
      second = "caf\xE8.txt".b
      files = described_class.new(suggestions: [first, second], value: "caf")
      press_keys(files, "down")

      first.replace("tea\xE9.txt".b)
      expect(rows(files, width: 14, height: 3)).to eq(["caf", "> caf\u{FFFD}.txt", ""])
      expect(press_keys(files, "enter")).to submission(second)
    end

    # value: and value= kept the pick but highlighted row 0 or cut it at
    # max_suggestions: enter sent another name drawn alike.
    it "highlights a pick from value: or value= and keeps it within max_suggestions" do
      first = "caf\xE9.txt".b
      second = "caf\xE8.txt".b

      seeded = described_class.new(suggestions: [first, second], value: second)
      expect(rows(seeded, width: 14, height: 3)).to eq(["caf\u{FFFD}.txt", "  caf\u{FFFD}.txt", "> caf\u{FFFD}.txt"])
      expect(press_keys(seeded, "enter")).to submission(second)
      expect(described_class.new(suggestions: [first, second], value: second, selected_index: 0).selected_index).to eq(0)

      capped = described_class.new(suggestions: [first, second], max_suggestions: 1)
      capped.value = second
      expect(capped.filtered_suggestions).to match([equal(second)])
      expect(press_keys(capped, "enter")).to submission(second)
    end

    # suggestions= kept the highlight's row: reordered, it moved to the other
    # name drawn alike, and enter sent that one while value kept the pick.
    it "keeps the highlight on a pick across suggestions=, and off it once moved" do
      first = "caf\xE9.txt".b
      second = "caf\xE8.txt".b
      files = described_class.new(suggestions: [first, second], value: first)

      files.suggestions = [second, first]
      expect(rows(files, width: 14, height: 3)).to eq(["caf\u{FFFD}.txt", "  caf\u{FFFD}.txt", "> caf\u{FFFD}.txt"])
      expect(press_keys(files, "enter")).to submission(first)

      press_keys(files, "up")
      files.suggestions = [second, first]
      expect(press_keys(files, "enter")).to submission(second)
    end

    # suggestions= dropped a pick it left out: value, and a Form, gave the UTF-8 copy.
    it "keeps a pick suggestions= leaves out until the text changes, while enter sends the highlighted match" do
      first = "caf\xE9.txt".b
      second = "caf\xE8.txt".b
      files = described_class.new(suggestions: [first, second], value: first)

      files.suggestions = [second]
      expect(files.value).to equal(first)
      expect(rows(files, width: 14, height: 3)).to eq(["caf\u{FFFD}.txt", "> caf\u{FFFD}.txt", ""])
      expect(press_keys(files, "enter")).to submission(second)
      type_into(files, "x")
      expect(files.value).to eq("caf\u{FFFD}.txtx")
    end

    # The default value: "" picked an empty suggestion, highlighted, and enter sent "".
    it "takes only a given value: for a pick" do
      blank = ["file", "", String.new("", encoding: Encoding::US_ASCII)] # the last one read in a C locale
      expect(press_keys(described_class.new(suggestions: blank), "enter")).to eq(result.submitted("file"))
      expect(press_keys(described_class.new(suggestions: blank, value: ""), "enter")).to eq(result.submitted(""))
    end

    # The first up moved from the old highlight past the narrowed matches, onto the row already drawn highlighted.
    it "moves from the row drawn highlighted after the app narrows the matches in place" do
      names = %W[cafA\xE9 cafB\xE9 cafC\xE9 cafD\xE9].map(&:b)
      files = described_class.new(suggestions: names, value: "caf")
      press_keys(files, "down", "down", "down")

      names[0].replace("tea\xE9".b)
      names[1].replace("tea\xE9".b)
      expect(rows(files, width: 12, height: 3)).to eq(["caf", "  cafC\u{FFFD}", "> cafD\u{FFFD}"])
      press_keys(files, "up")
      expect(rows(files, width: 12, height: 3)).to eq(["caf", "> cafC\u{FFFD}", "  cafD\u{FFFD}"])
    end

    # The highlight kept its index: once the app changed an earlier match in
    # place, it moved to another name drawn alike, and enter sent that one.
    it "keeps the highlight on its suggestion after the app changes an earlier match in place" do
      names = -> { %W[caf\xE8.txt caf\xE9.txt caf\xEA.txt caf\xEB.txt].map(&:b) }
      picked = names.call
      seeded = described_class.new(suggestions: picked)
      seeded.value = picked[1]
      expect(rows(seeded, width: 14, height: 3)).to eq(["caf\u{FFFD}.txt", "  caf\u{FFFD}.txt", "> caf\u{FFFD}.txt"])

      picked[0].replace("tea.txt")
      expect(rows(seeded, width: 14, height: 3)).to eq(["caf\u{FFFD}.txt", "> caf\u{FFFD}.txt", "  caf\u{FFFD}.txt"])
      expect(press_keys(seeded, "enter")).to submission(picked[1])

      # The user moved the highlight to the third name, then the app changed the first.
      moved = lambda do |*keys|
        list = names.call
        typed = described_class.new(suggestions: list, value: "caf")
        press_keys(typed, "down", "down")
        list[0].replace("tea.txt")
        [press_keys(typed, *keys), list]
      end
      sent, list = moved.call("enter")
      expect(sent).to submission(list[2])
      sent, list = moved.call("up", "enter")
      expect(sent).to submission(list[1])
    end

    # A click read the last draw's row in matches computed anew: once the app
    # changed the name drawn there in place, it sent the name below it, or the
    # new name the row had not shown.
    it "ignores a click on a row whose text changed since the last draw" do
      first = "caf\xE8.txt".b
      second = "caf\xE9.txt".b
      files = described_class.new(suggestions: [first, second], value: "caf")
      rows(files, width: 14, height: 3)

      first.replace("tea.txt")
      expect(files.handle_mouse(mouse_at(3, 1))).to be_nil
      rows(files, width: 14, height: 3)
      expect(files.handle_mouse(mouse_at(3, 1))).to submission(second)

      names = %W[cafA\xE9 cafB\xE9 cafC\xE9 cafD\xE9].map(&:b)
      scrolled = described_class.new(suggestions: names, value: "caf")
      press_keys(scrolled, "down", "down", "down")
      expect(rows(scrolled, width: 12, height: 3)).to eq(["caf", "  cafC\u{FFFD}", "> cafD\u{FFFD}"])
      names[0].replace("tea")
      expect(scrolled.handle_mouse(mouse_at(3, 1))).to be_nil

      renamed = "caf\xE8.txt".b
      single = described_class.new(suggestions: [renamed], value: "caf")
      rows(single, width: 14, height: 2)
      renamed.replace("cafe.txt")
      expect(single.handle_mouse(mouse_at(3, 1))).to be_nil
    end

    # Once the app changed the pick in place, value and enter fell to the UTF-8
    # copy "caf\u{FFFD}.txt", a name no file has; before, they sent the new name
    # the input did not show.
    it "keeps the bytes the input shows once the app changes the pick in place, until the text changes" do
      raw = "caf\xE9.txt".b
      shown = have_attributes(bytes: "caf\xE9.txt".bytes, encoding: Encoding::BINARY)
      files = described_class.new(suggestions: [raw])
      files.value = raw

      raw.replace("tea\xE9.txt".b)
      expect(files.value).to shown
      expect(rows(files, width: 14, height: 2)).to eq(["caf\u{FFFD}.txt", ""])
      expect(press_keys(files, "enter")).to have_attributes(kind: :submitted, value: shown)

      raw.replace("caf\xE9.txt".b)
      expect(files.value).to equal(raw)
      type_into(files, "x")
      expect(files.value).to eq("caf\u{FFFD}.txtx")
    end

    # A Form puts the picked suggestion back with value=: value gave the UTF-8 copy.
    it "is the value after value= or value: until the text changes" do
      given.each do |suggestion, drawn, _query|
        expect(described_class.new(suggestions: [suggestion], value: suggestion).value).to equal(suggestion)

        files = described_class.new(suggestions: ["tea", suggestion])
        files.value = suggestion
        expect([files.value, files.filtered_suggestions]).to match([equal(suggestion), [equal(suggestion)]])
        expect(rows(files, width: 14, height: 2)).to eq([drawn, "> #{drawn}"])

        press_keys(files, "left", "home")
        files.handle_mouse(mouse_at(1, 0))
        files.suggestions = [suggestion.dup, "tea"]
        files.handle_paste(Charming::Events::PasteEvent.new(text: "\n")) # nothing left to insert
        expect(files.value).to equal(suggestion)

        press_keys(files, "end")
        type_into(files, "x")
        expect(files.value).to eq("#{drawn}x")

        files.value = suggestion # equal to the listed dup, not the same object
        expect(files.value).to eq(suggestion)
        files.handle_paste(Charming::Events::PasteEvent.new(text: "!"))
        expect(files.value).to eq("#{drawn}!")

        files.value = suggestion
        press_keys(files, "backspace")
        expect(files.value).to eq(drawn[0...-1])
        files.value = suggestion
        press_keys(files, "home", "delete")
        expect(files.value).to eq(drawn[1..])
      end
    end

    # value: and value= compared the object, not its to_s like the list: no
    # pick, and a Form sent the UTF-8 copy.
    it "takes a suggestion given as another object for a pick by its to_s" do
      named = Data.define(:name) do
        def to_s = name
      end
      file = named.new("caf\xE9.txt".b)
      raw = have_attributes(bytes: "caf\xE9.txt".bytes, encoding: Encoding::BINARY)

      expect(described_class.new(suggestions: [file], value: file).value).to raw
      files = described_class.new(suggestions: ["tea", file])
      files.value = file
      expect(files.value).to raw
    end

    it "leaves any other value= as TextInput's text, also after a pick" do
      files = described_class.new(suggestions: [latin])

      files.value = latin
      files.value = "" # cleared after a submission
      expect(files.value).to eq("")
      files.value = latin
      files.value = "caf\tx"
      expect(files.value).to eq("caf x")
      files.value = "th\xE9".b
      expect(files.value).to eq("th\u{FFFD}")
    end

    # == ignores the encoding of ASCII bytes: the UTF-8 text came back raw, tab and all.
    it "takes no text in another encoding for a suggestion with the same bytes" do
      tabbed = described_class.new(suggestions: ["caf\tMenu".b], value: "caf\tMenu")
      expect(tabbed.value).to eq("caf Menu")
      tabbed.value = "caf\tMenu"
      expect(tabbed.value).to eq("caf Menu")

      menu = described_class.new(suggestions: ["menu.txt"])
      menu.value = "menu.txt".b
      expect(menu.value).to have_attributes(encoding: Encoding::UTF_8)
    end
  end

  describe "filtering" do
    it "shows every suggestion while the value is empty" do
      expect(combo.filtered_suggestions).to eq(suggestions)
      expect(rows(combo)).to eq(["", "> ruby", "  rails", "  rspec", "  python"])
    end

    it "keeps case-insensitive substring matches in their given order" do
      expect(described_class.new(suggestions: suggestions, value: "R").filtered_suggestions).to eq(%w[ruby rails rspec])
      expect(described_class.new(suggestions: %w[Python CPython ruby], value: "pyth").filtered_suggestions).to eq(%w[Python CPython])
      expect(described_class.new(suggestions: suggestions, value: "zig").filtered_suggestions).to eq([])
    end

    it "caps the matches at max_suggestions, six by default" do
      many = (1..9).map { |n| "item #{n}" }

      expect(described_class.new(suggestions: many).filtered_suggestions).to eq(many.first(6))
      expect(described_class.new(suggestions: suggestions, max_suggestions: 2).filtered_suggestions).to eq(%w[ruby rails])
    end

    it "matches suggestions of any type by to_s" do
      expect(described_class.new(suggestions: [:alpha, 42, nil], value: "4").filtered_suggestions).to eq(["42"])
    end
  end

  describe "keys" do
    it "moves the highlight with up/down, clamped at both ends" do
      expect(press_keys(combo, "down")).to eq(result.handled)
      expect(combo.selected_index).to eq(1)

      press_keys(combo, "down", "down", "down", "down")
      expect(combo.selected_index).to eq(3)
      press_keys(combo, "up", "up", "up", "up", "up")
      expect(combo.selected_index).to eq(0)
      expect(rows(combo)[1]).to eq("> ruby")
    end

    it "keeps the highlight on its row among repeats of one suggestion" do
      tea = +"tea"
      teas = described_class.new(suggestions: [tea, tea, "toast"])
      press_keys(teas, "down")

      expect(rows(teas, height: 4)).to eq(["", "  tea", "> tea", "  toast"])
      expect(teas.selected_index).to eq(1)
    end

    it "submits the highlighted suggestion on enter" do
      ranked = described_class.new(suggestions: suggestions, value: "r")
      press_keys(ranked, "down")

      expect(press_keys(ranked, "enter")).to eq(result.submitted("rails"))
      expect(ranked.value).to eq("r")
    end

    it "submits the typed text when nothing matches, and cancels on escape" do
      free = described_class.new(suggestions: suggestions, value: "zig")

      expect(press_keys(free, "down")).to eq(result.handled)
      expect(press_keys(free, "enter")).to eq(result.submitted("zig"))
      expect(press_keys(free, "escape")).to eq(result.cancelled)
    end

    it "types into the input and re-filters, keeping the highlight on its row within the matches" do
      press_keys(combo, "down", "down", "down")
      expect(combo.selected_index).to eq(3)

      type_into(combo, "r")
      expect([combo.value, combo.filtered_suggestions, combo.selected_index]).to eq(["r", %w[ruby rails rspec], 2])

      type_into(combo, "u")
      expect([combo.filtered_suggestions, combo.selected_index]).to eq([%w[ruby], 0])
      expect(press_keys(combo, "backspace", "backspace")).to eq(result.handled)
      expect([combo.value, combo.selected_index]).to eq(["", 0])
    end

    it "edits with TextInput's keys and leaves the rest unhandled" do
      ranked = described_class.new(suggestions: suggestions, value: "rb")

      press_keys(ranked, "left")
      type_into(ranked, "u")
      expect([ranked.value, ranked.cursor, ranked.filtered_suggestions]).to eq(["rub", 2, %w[ruby]])
      expect(press_keys(ranked, "ctrl+a")).to be_nil
      expect(press_keys(ranked, "tab")).to be_nil
      expect(ranked.value).to eq("rub")
    end

    it "captures free text" do
      expect(combo.captures_text?).to be true
    end

    it "pastes into the input and re-filters" do
      ranked = described_class.new(suggestions: suggestions, value: "r", selected_index: 2)

      expect(ranked.handle_paste(Charming::Events::PasteEvent.new(text: "spe\n"))).to eq(result.handled)
      expect([ranked.value, ranked.filtered_suggestions, ranked.selected_index]).to eq(["rspe", %w[rspec], 0])
    end
  end

  describe "data" do
    it "takes Charming's value:, cursor: and selected_index: options, clamping the highlight" do
      seeded = described_class.new(suggestions: suggestions, value: "rs", cursor: 1, selected_index: 5)

      expect([seeded.value, seeded.cursor, seeded.selected_index]).to eq(["rs", 1, 0])
      expect(described_class.new(suggestions: suggestions, selected_index: 2).selected_index).to eq(2)
    end

    it "swaps the suggestions with suggestions=, reclamping the highlight" do
      press_keys(combo, "down", "down")

      combo.suggestions = %w[delta]
      expect([combo.selected_index, rows(combo, height: 3)]).to eq([0, ["", "> delta", ""]])
    end

    it "replaces the text with value=, cursor at the end, reclamping the highlight" do
      press_keys(combo, "down", "down", "down")

      combo.value = "ra"
      expect([combo.value, combo.cursor, combo.selected_index, combo.filtered_suggestions]).to eq(["ra", 2, 0, %w[rails]])
    end

    it "sizes the pane to the input row plus one row per match" do
      expect(combo.height).to eq(5)

      type_into(combo, "py")
      expect(combo.height).to eq(2)
      type_into(combo, "x")
      expect(combo.height).to eq(1)
    end

    it "shows the placeholder and nothing below it without suggestions" do
      empty = described_class.new(suggestions: [], placeholder: "language")

      expect([rows(empty, height: 2), empty.height]).to eq([["language", ""], 1])
      expect(press_keys(empty, "down")).to eq(result.handled)
      expect(empty.handle_mouse(mouse_at(1, 1))).to be_nil
    end
  end

  describe "mouse" do
    it "submits the clicked suggestion like enter" do
      expect(combo.handle_mouse(mouse_at(3, 2))).to eq(result.submitted("rails"))
      expect(combo.selected_index).to eq(1)
      expect(rows(combo)[2]).to eq("> rails")
    end

    # A click was checked against the last draw by identity: once the app
    # listed the same names anew, it did nothing until the next draw.
    it "submits a clicked suggestion the app listed anew since the last draw, equal" do
      rows(combo)
      combo.suggestions = suggestions.map { |name| name.dup.force_encoding(Encoding::US_ASCII) } # read again in a C locale

      expect(combo.handle_mouse(mouse_at(3, 1))).to eq(result.submitted("ruby"))
    end

    it "places the cursor with a click on the input row" do
      typed = described_class.new(suggestions: suggestions, value: "rspec")

      expect(typed.handle_mouse(mouse_at(2, 0))).to eq(result.handled)
      expect(typed.cursor).to eq(2)
    end

    # A right click that moved the highlight would let the next enter submit
    # the suggestion it fell on.
    it "takes no right or middle click on a suggestion, and leaves the highlight where it was" do
      [2, 1].each do |button| # right, middle
        expect(combo.handle_mouse(mouse_at(3, 2, button: button))).to be_nil
        expect([combo.selected_index, combo.value]).to eq([0, ""])
      end
      expect(press_keys(combo, "enter")).to eq(result.submitted("ruby"))
    end

    it "places the cursor with a right click on the input row, like a TextInput" do
      typed = described_class.new(suggestions: suggestions, value: "rspec")

      expect(typed.handle_mouse(mouse_at(2, 0, button: 2))).to eq(result.handled)
      expect(typed.cursor).to eq(2)
    end

    it "maps clicks on wide text by display column" do
      wide = described_class.new(suggestions: %w[日本語 日本], value: "日本")
      expect(rows(wide, height: 3)).to eq(["日本", "  日本語", "> 日本"]) # value: 日本 is a pick

      expect(wide.handle_mouse(mouse_at(2, 0))).to eq(result.handled)
      expect(wide.cursor).to eq(1) # column 2 starts 本
      expect(wide.handle_mouse(mouse_at(5, 2))).to eq(result.submitted("日本"))
    end

    it "submits the suggestion drawn under the pointer when the pane is too short for them all" do
      press_keys(combo, "down", "down", "down")
      drawn = rows(combo, height: 3)

      expect(drawn).to eq(["", "  rspec", "> python"])
      expect(combo.handle_mouse(mouse_at(3, 1))).to eq(result.submitted("rspec"))
    end

    it "scrolls back instead of leaving blank rows once the matches narrow or the pane grows" do
      langs = described_class.new(suggestions: %w[ruby rails rspec rust rack rake])
      press_keys(langs, *Array.new(5, "down"))
      expect(rows(langs, height: 3)).to eq(["", "  rack", "> rake"])
      expect(rows(langs, height: 7)).to eq(["", "  ruby", "  rails", "  rspec", "  rust", "  rack", "> rake"])

      rows(langs, height: 3) # scrolled again
      type_into(langs, "ra") # rails rack rake, the highlight clamped onto rake
      expect(rows(langs, height: 3)).to eq(["ra", "  rack", "> rake"])
      expect(langs.handle_mouse(mouse_at(3, 1))).to eq(result.submitted("rack"))
    end

    it "ignores clicks above the pane, scrolled or not" do
      expect(combo.handle_mouse(mouse_at(3, -1))).to be_nil

      press_keys(combo, "down", "down", "down")
      rows(combo, height: 3) # scrolled by two: y -1 would land on ruby
      expect(combo.handle_mouse(mouse_at(3, -1))).to be_nil
      expect(combo.selected_index).to eq(3)
    end

    it "moves the highlight with the wheel and ignores clicks past the matches, releases and drags" do
      expect(combo.handle_mouse(mouse_at(0, 1, button: 65))).to eq(result.handled)
      expect(combo.handle_mouse(mouse_at(0, 1, button: 64))).to eq(result.handled)
      expect(combo.handle_mouse(mouse_at(0, 1, button: 65))).to eq(result.handled)
      expect(combo.handle_mouse(mouse_at(3, 9))).to be_nil
      expect(combo.handle_mouse(mouse_at(3, 2, button: 3, release: true))).to be_nil
      expect(combo.handle_mouse(mouse_at(3, 2, motion: true))).to be_nil
      expect(combo.selected_index).to eq(1)
    end
  end

  describe "drawing" do
    it "draws the input row, then the matches with the highlight marker" do
      typed = described_class.new(suggestions: suggestions, value: "r")
      press_keys(typed, "down")

      expect(rows(typed)).to eq(["r", "  ruby", "> rails", "  rspec", ""])
    end

    it "places the terminal cursor on the input only while focused" do
      typed = described_class.new(suggestions: suggestions, value: "ru")
      area = RatatuiRuby::Layout::Rect.new(x: 2, y: 1, width: 10, height: 4)
      frame = instance_spy(Ratacharm::ClippedFrame, area: RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 12, height: 5))

      typed.draw(frame, area)
      expect(frame).not_to have_received(:set_cursor_position)

      typed.focused = true
      headless(12, 5) do
        RatatuiRuby.draw { |raw| typed.draw(Ratacharm::ClippedFrame.new(raw), area) }
        expect(RatatuiRuby.get_cursor_position).to eq([4, 1])
      end
    end

    it "draws on tiny areas without raising" do
      combo.focused = true

      expect(screen_text(combo, width: 0, height: 0)).to eq("")
      expect(screen_text(combo, width: 1, height: 1)).to eq(" \n")
      expect(screen_text(combo, width: 3, height: 2)).to eq("   \n> r\n")
    end
  end

  # rect(field) gives the pane: the matches go above the input when the
  # screen has fewer rows below it than matches and more rows above than below.
  describe "at the bottom of the screen" do
    def field(y) = RatatuiRuby::Layout::Rect.new(x: 0, y: y, width: 30, height: 1)

    def pane(y, height) = RatatuiRuby::Layout::Rect.new(x: 0, y: y, width: 30, height: height)

    def above(y, height) = Ratacharm::Component::DropdownAbove.new(x: 0, y: y, width: 30, height: height)

    def drawn(component, y, screen_height)
      draw_text(width: 30, height: screen_height) { |frame, _| component.draw(frame, component.rect(field(y))) }.lines.map(&:rstrip)
    end

    let(:langs) do
      described_class.new(suggestions: %w[ruby rails rspec python squirrel]).tap { |langs| langs.screen_area = pane(0, 4) }
    end

    it "lists the matches above an input on the last row" do
      type_into(langs, "ru")

      expect(langs.rect(field(3))).to eq(above(2, 2))
      expect(drawn(langs, 3, 4)).to eq(["", "", "> ruby", "ru"])
    end

    it "submits a match clicked above the input, and a click on the input places the cursor" do
      type_into(langs, "r")
      expect(drawn(langs, 3, 4)).to eq(["> ruby", "  rails", "  rspec", "r"])

      expect(langs.handle_mouse(mouse_at(3, 3))).to eq(result.handled)
      expect(langs.cursor).to eq(1)
      expect(langs.handle_mouse(mouse_at(3, 0))).to eq(result.submitted("ruby"))
      expect(langs.handle_mouse(mouse_at(3, 2))).to eq(result.submitted("rspec"))
    end

    it "clears the rows of the matches, and only those, over the text behind them" do
      type_into(langs, "ru")
      text = draw_text(width: 30, height: 4) do |frame, area|
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: (["X" * 30] * 4).join("\n")), area)
        langs.draw(frame, langs.rect(field(3)))
      end

      expect(text.lines.map(&:rstrip)[0..2]).to eq(["X" * 30, "X" * 30, "> ruby"])
    end

    it "leaves the text behind the rows below the input as it was" do
      langs.screen_area = pane(0, 6)
      type_into(langs, "ru")
      text = draw_text(width: 30, height: 6) do |frame, area|
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: (["X" * 30] * 6).join("\n")), area)
        langs.draw(frame, pane(0, 4)) # a pane taller than the matches
      end

      expect(text.lines.map(&:rstrip)[1..2]).to eq(["> ruby#{"X" * 24}", "X" * 30])
    end

    it "keeps the matches above when the screen clips the pane's width" do
      type_into(langs, "r")
      text = draw_text(width: 16, height: 4) { |frame, _| langs.draw(frame, langs.rect(field(3))) }

      expect(text.lines.map(&:rstrip)).to eq(["> ruby", "  rails", "  rspec", "r"])
      expect(langs.handle_mouse(mouse_at(3, 1))).to eq(result.submitted("rails"))
    end

    it "draws no input when a screen shorter than the one rect saw cuts it off" do
      type_into(langs, "r") # rect: rows 0 to 3, the input on row 3
      text = draw_text(width: 30, height: 3) do |frame, area|
        langs.draw(frame, Ratacharm::Component.visible_area(langs.rect(field(3)), area))
      end

      expect(text.lines.map(&:rstrip)).to eq(["> ruby", "  rails", "  rspec"])
      expect(langs.handle_mouse(mouse_at(3, 2))).to eq(result.submitted("rspec"))
    end

    it "keeps the theme's background on the rows it clears above the input" do
      theme = Charming::UI::Theme.new({text: {foreground: :white, background: :blue}, muted: {foreground: :yellow}})
      themed = described_class.new(suggestions: %w[ruby rails], theme: theme).tap { |combo| combo.screen_area = pane(0, 4) }
      type_into(themed, "ru") # rect: the match on row 2, the input on row 3
      background = headless(30, 4) do
        RatatuiRuby.draw { |frame| themed.draw(frame, themed.rect(field(3))) }
        [RatatuiRuby.get_cell_at(2, 2).bg, RatatuiRuby.get_cell_at(20, 2).bg]
      end

      expect(background).to eq([Ratacharm::Theme.style(theme, :text).bg] * 2)
    end

    it "keeps the background the view painted above the input when its own theme has none" do
      view_theme = Charming::UI::Theme.new({text: {foreground: :white, background: :blue}})
      pinned = Charming::UI::Theme.new({text: {foreground: :white}, muted: {foreground: :yellow}})
      [nil, pinned].each do |theme|
        combo = described_class.new(suggestions: %w[ruby rails], theme: theme).tap { |c| c.screen_area = pane(0, 4) }
        type_into(combo, "ru") # rect: the match on row 2, the input on row 3
        view = Class.new(Ratacharm::View) { def draw(frame, _area) = combo.draw(frame, combo.rect(RatatuiRuby::Layout::Rect.new(x: 0, y: 3, width: 30, height: 1))) }
        background = headless(30, 4) do
          Ratacharm::Renderer.new.render(view.new(combo: combo, theme: view_theme))
          [[2, 2], [20, 2], [1, 3], [20, 3]].map { |x, y| RatatuiRuby.get_cell_at(x, y).bg }
        end

        expect(background).to eq([Ratacharm::Theme.style(view_theme, :text).bg] * 4)
      end
    end

    it "keeps the background an outer view painted when a view drawn inside it paints none" do
      combo = described_class.new(suggestions: %w[ruby rails]).tap { |c| c.screen_area = pane(0, 4) }
      type_into(combo, "ru")
      inner = Class.new(Ratacharm::View) { def draw(frame, _area) = combo.draw(frame, combo.rect(RatatuiRuby::Layout::Rect.new(x: 0, y: 3, width: 30, height: 1))) }
      outer = Class.new(Ratacharm::View) { def draw(frame, _area) = inner.call(frame) }
      background = headless(30, 4) do
        blue = Charming::UI::Theme.new({text: {background: :blue}})
        Ratacharm::Renderer.new.render(outer.new(inner: inner.new(combo: combo), theme: blue))
        [[2, 2], [20, 2]].map { |x, y| RatatuiRuby.get_cell_at(x, y).bg }
      end

      expect(background).to eq([:blue, :blue])
    end

    it "draws the matches above on a frame double that stubs no background" do
      type_into(langs, "ru")
      frame = instance_spy(Ratacharm::ClippedFrame, area: pane(0, 4))

      expect { langs.draw(frame, langs.rect(field(3))) }.not_to raise_error
    end

    it "keeps its own theme's background above the input over the one the view painted" do
      pinned = Charming::UI::Theme.new({text: {foreground: :white, background: :red}, muted: {foreground: :yellow}})
      combo = described_class.new(suggestions: %w[ruby rails], theme: pinned).tap { |c| c.screen_area = pane(0, 4) }
      type_into(combo, "ru")
      view = Class.new(Ratacharm::View) { def draw(frame, _area) = combo.draw(frame, combo.rect(RatatuiRuby::Layout::Rect.new(x: 0, y: 3, width: 30, height: 1))) }
      background = headless(30, 4) do
        Ratacharm::Renderer.new.render(view.new(combo: combo, theme: Charming::UI::Theme.new({text: {background: :blue}})))
        RatatuiRuby.get_cell_at(20, 2).bg
      end

      expect(background).to eq(Ratacharm::Theme.style(pinned, :text).bg)
    end

    it "takes only the background of :text above the input, so the matches look as below it" do
      theme = Charming::UI::Theme.new({text: {foreground: :white, background: :blue, reverse: true, underline: true}, muted: {foreground: :yellow}})
      look = lambda do |screen_height, field_y, focused|
        combo = described_class.new(suggestions: %w[ruby rails], theme: theme)
        combo.screen_area = pane(0, screen_height)
        combo.focused = focused
        type_into(combo, "r")
        pane = combo.rect(field(field_y))
        headless(30, screen_height) do
          RatatuiRuby.draw { |frame| combo.draw(frame, pane) }
          [pane.y, pane.y + 1].map { |row| RatatuiRuby.get_cell_at(2, row + ((field_y == pane.y) ? 1 : 0)).modifiers }
        end
      end

      [false, true].each do |focused|
        expect(look.call(4, 3, focused)).to eq(look.call(6, 1, focused)) # above, then below
      end
    end

    it "draws the input on top in a pane of the same size that rect did not give" do
      type_into(langs, "r")
      langs.rect(field(3)) # above: rows 0 to 3
      text = draw_text(width: 30, height: 4) { |frame, _| langs.draw(frame, pane(0, 4)) }

      expect(text.lines.map(&:rstrip)).to eq(["r", "> ruby", "  rails", "  rspec"])
    end

    it "draws a pane that is not the one rect gave with the input on top" do
      type_into(langs, "r")
      drawn(langs, 3, 4) # above
      text = draw_text(width: 30, height: 5) { |frame, _| langs.draw(frame, pane(0, langs.height)) }

      expect(text.lines.map(&:rstrip)).to eq(["r", "> ruby", "  rails", "  rspec", "  squirrel"])
    end

    it "keeps the matches below while they fit there, the pane height tall" do
      langs.screen_area = pane(0, 6)
      type_into(langs, "r")

      expect(langs.rect(field(1))).to eq(pane(1, langs.height))
      expect(drawn(langs, 1, 6)).to eq(["", "r", "> ruby", "  rails", "  rspec", "  squirrel"])
    end
  end

  describe "styling" do
    it "paints the matches muted and the highlighted one with the focus style while focused" do
      expect(cell(combo, 2, 1).fg).to eq(:dark_gray)
      expect(cell(combo, 2, 2).fg).to eq(:dark_gray)

      combo.focused = true
      expect(cell(combo, 2, 1)).to have_attributes(fg: :yellow, modifiers: include(:bold))
      expect(cell(combo, 2, 2).fg).to eq(:dark_gray)
    end

    it "takes :muted, :selected and the focus color from the theme" do
      themed = described_class.new(suggestions: suggestions, theme: nord)

      expect(cell(themed, 2, 2).fg).to eq(Ratacharm::Theme.style(nord, :muted).fg)
      expect(cell(themed, 2, 1).bg).to eq(Ratacharm::Theme.style(nord, :selected).bg)
      themed.focused = true
      expect(cell(themed, 2, 1).fg).to eq(Ratacharm::Theme.style(nord, :title).fg)
    end
  end

  describe "in an app" do
    let(:app) { AutocompleteSpecApp::Application.new }

    it "types a prefix, moves the highlight and submits it to on_submit" do
      frames = run_app(app, *type("r"), keystroke("down"), keystroke("enter"), width: 30, height: 7)

      expect(frames[1].lines[1..5].map(&:rstrip)).to eq(["r", "> ruby", "  rails", "  rspec", "  squirrel"])
      expect(frames.last).to include("log: chose=rails")
    end

    it "types bound keys into the input and cancels on escape" do
      frames = run_app(app, *type("q"), keystroke("escape"), width: 30, height: 7)

      expect(frames[1].lines[0..2].map(&:rstrip)).to eq(["log:", "q", "> squirrel"])
      expect(frames.last).to include("log: dismissed")
    end

    it "submits a clicked suggestion" do
      frames = run_app(app, *type("s"), click(4, 4), release(4, 4), width: 30, height: 7)

      expect(frames[1].lines[1..4].map(&:rstrip)).to eq(["s", "> rails", "  rspec", "  squirrel"])
      expect(frames.last).to include("log: chose=squirrel")
    end

    it "shows the matches above an input on the last row before enter or a click submits one" do
      bottom = AutocompleteSpecBottom::Application.new
      frames = run_app(bottom, *type("ru"), keystroke("enter"), width: 30, height: 4)
      expect(frames[2].lines.map(&:rstrip)).to eq(["log:", "", "> ruby", "ru"])
      expect(frames.last.lines.first).to include("log: chose=ruby")

      frames = run_app(bottom, *type("r"), click(4, 3), release(4, 3), width: 30, height: 6)
      expect(frames[1].lines.map(&:rstrip)).to eq(["log:", "> ruby", "  rails", "  rspec", "  squirrel", "r"])
      expect(frames.last.lines.first).to include("log: chose=rspec")
    end
  end
end
