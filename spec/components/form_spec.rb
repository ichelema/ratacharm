# frozen_string_literal: true

require "spec_helper"

module FormSpec
  Rect = RatatuiRuby::Layout::Rect
  RC = Ratacharm::Components

  # examples/form plus a Button in the ring and an "x" content binding.
  class ShowView < Ratacharm::View
    def panes(_area)
      {profile: Rect.new(x: 0, y: 1, width: 40, height: profile.height), ok: Rect.new(x: 0, y: 1 + profile.height, width: 6, height: 1)}
    end

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      profile.draw(frame, panes(area)[:profile])
      ok.draw(frame, panes(area)[:ok])
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    focus_ring :profile, :ok
    key "x", :mark
    on_submit :profile, :save
    on_cancel :profile, :cancelled

    slot(:profile) do
      RC::Form.new(fields: [
        {name: :name, required: true, input: RC::TextInput.new},
        {name: :color, input: RC::Select.new(options: %w[red green blue])},
        {name: :notes, rows: 2, input: RC::TextArea.new}
      ])
    end
    slot(:ok) { RC::Button.new(label: "[ok]") }

    def show
      @log ||= []
      draw ShowView.new(profile: profile, ok: ok, log: "#{@log.join(",")} active=#{profile.active_index} focus=#{focus.current}")
    end

    def mark = (@log << "x") && show

    def save(values) = (@log << "saved=#{values.values.join("/")}") && show

    def cancelled = (@log << "cancel") && show
  end

  # A 20-option Select in a form whose pane runs past a short terminal.
  class LongView < Ratacharm::View
    def panes(_area) = {profile: Rect.new(x: 0, y: 0, width: 30, height: profile.height)}

    def draw(frame, area) = profile.draw(frame, panes(area)[:profile])
  end

  class LongController < Charming::Controller
    include Ratacharm::ControllerHelpers

    slot(:profile) { RC::Form.new(fields: [{name: :country, input: RC::Select.new(options: (1..20).map { |n| "country #{n}" })}]) }

    def show = draw(LongView.new(profile: profile))
  end

  class Application < Charming::Application
    routes do
      root "home#show"
      screen :long, "long#show"
    end
  end

  class LongApplication < Charming::Application
    routes { root "long#show" }
  end
end

RSpec.describe Ratacharm::Components::Form do
  let(:result) { Charming::Components::Result }
  let(:color) { FormSpec::RC::Select.new(options: %w[red green blue]) }
  let(:terms) { described_class::Confirm.new }
  let(:form) do
    described_class.new(fields: [
      {name: :name, required: true, input: FormSpec::RC::TextInput.new},
      {note: "-- extras --"},
      {name: :color, input: color},
      {name: :terms, label: "I accept", input: terms}
    ])
  end

  def press(component, *keys) = keys.map { |key| component.handle_key(key_event(key)) }.last

  def pane_click(x, y, button: 0) = Charming::Events::MouseEvent.new(button: button, x: x, y: y)

  def rows(text) = text.lines.map(&:rstrip)

  describe "keys" do
    it "captures text, like Charming's Form, and types into the active field" do
      expect(form.captures_text?).to be true
      press(form, "b", "o")
      press(form, "tab")
      expect(form.captures_text?).to be true # on a closed Select too
      expect(press(form, "q")).to be_nil # unused printable keys still reach bindings

      expect(form.values).to eq(name: "bo", color: "red", terms: false)
    end

    it "is open while the active field's Select is, and only then" do
      expect(form).not_to be_open # a TextInput
      press(form, "tab", "enter")
      expect(form).to be_open
      press(form, "escape")
      expect(form).not_to be_open
    end

    it "starts on the first field after the leading notes, and types into it" do
      noted = described_class.new(fields: [
        {note: "intro"},
        {note: "more"},
        {name: :a, input: FormSpec::RC::TextInput.new},
        {name: :b, input: FormSpec::RC::TextInput.new}
      ])

      press(noted, "x")
      expect([noted.active_index, noted.values]).to eq([2, {a: "x", b: ""}])
    end

    it "pastes into the active field, and answers handled on one that takes no paste, like a Select or a Confirm" do
      name = FormSpec::RC::TextInput.new
      def name.handle_paste(event) = super && Charming::Components::Result.submitted("x") # the form answers handled, whatever the input does
      pasted = described_class.new(fields: [
        {name: :name, input: name},
        {name: :notes, input: FormSpec::RC::TextArea.new},
        {name: :city, input: FormSpec::RC::Autocomplete.new(suggestions: %w[rome])},
        {name: :color, input: color},
        {name: :terms, input: terms},
        {name: :tags, input: described_class::Multiselect.new(options: %w[a])}
      ])
      paste = Charming::Events::PasteEvent.new(text: "hi")

      6.times do
        expect(pasted.handle_paste(paste)).to eq(result.handled)
        press(pasted, "tab")
      end
      expect(pasted.values).to eq(name: "hi", notes: "hi", city: "hi", color: "red", terms: false, tags: [])
    end

    it "pastes by what a field answers to, not by its class: any component with a value is a field" do
      pasting = Class.new(Ratacharm::Component) do
        attr_accessor :value

        def handle_paste(event) = self.value = event.text
      end
      plain = Class.new(Ratacharm::Component) { attr_accessor :value }
      custom = described_class.new(fields: [{name: :mask, input: pasting.new}, {name: :level, input: plain.new}])

      2.times do
        expect(custom.handle_paste(Charming::Events::PasteEvent.new(text: "hi"))).to eq(result.handled)
        press(custom, "tab")
      end
      expect(custom.values).to eq(mask: "hi", level: nil)
    end

    # The Select answered handled without opening: enter never left its field.
    it "goes on with enter from a Select without options, submitting after the last field, as Charming's Form" do
      name = {name: :name, input: FormSpec::RC::TextInput.new(value: "Ada")}
      last = described_class.new(fields: [name, {name: :tag, input: FormSpec::RC::Select.new(options: [])}])
      expect(press(last, "enter", "enter")).to eq(result.submitted({name: "Ada", tag: nil}))

      first = described_class.new(fields: [{name: :tag, input: FormSpec::RC::Select.new(options: [])}, name])
      expect(press(first, "space")).to be_nil # like the other printable keys a field does not use
      expect(first.active_index).to eq(0)
      expect(press(first, "enter")).to eq(result.handled)
      expect(first.active_index).to eq(1)
    end

    it "submits nothing for a required Select whose options went away under the open list" do
      form = described_class.new(fields: [{name: :color, required: true, input: color}])
      press(form, "enter")
      color.options = []

      expect(press(form, "enter")).to eq(result.handled)
      expect(form.errors).to eq(color: "required")
    end

    it "tabs through every kind of field, skipping notes, wrapping, and closing an open Select" do
      press(form, "tab")
      expect(form.active_index).to eq(2)

      press(form, "enter") # opens the Select
      expect(press(form, "tab")).to eq(result.handled)
      expect([form.active_index, color.open?]).to eq([3, false])

      press(form, "tab")
      expect(form.active_index).to eq(0)
      press(form, "shift+tab")
      expect(form.active_index).to eq(3)
    end

    it "moves with up/down when the field doesn't use them" do
      press(form, "down")
      expect(form.active_index).to eq(2)

      press(form, "enter", "down") # the open Select keeps down for its highlight
      expect(form.active_index).to eq(2)

      press(form, "escape", "up")
      expect(form.active_index).to eq(0)
    end

    it "advances with enter past fields that answer it or ignore it, and submits on the last" do
      press(form, "b", "o", "left", "enter")
      expect([form.active_index, form.fields[0][:input].cursor]).to eq([2, 1]) # the TextInput keeps its cursor

      press(form, "enter", "down", "enter") # open, highlight green, pick → advance
      expect(form.active_index).to eq(3)

      press(form, "space")
      expect(press(form, "enter")).to eq(result.submitted(name: "bo", color: "green", terms: true))
    end

    it "closes an open Select when ctrl+s submits" do
      press(form, "b", "tab", "enter")
      expect(color).to be_open

      expect(press(form, "ctrl+s")).to eq(result.submitted(name: "b", color: "red", terms: false))
      expect(color).not_to be_open
    end

    it "takes the suggestion picked in an Autocomplete field, by keyboard or click, and cancels on its escape" do
      lang = FormSpec::RC::Autocomplete.new(suggestions: %w[ruby rust go])
      picked = described_class.new(fields: [{name: :lang, input: lang}, {name: :terms, input: terms}])

      press(picked, "r", "u", "down", "enter")
      expect([picked.active_index, lang.value]).to eq([1, "rust"])
      expect(press(picked, "ctrl+s")).to eq(result.submitted(lang: "rust", terms: false))

      clicked = described_class.new(fields: [{name: :lang, input: FormSpec::RC::Autocomplete.new(suggestions: %w[ruby rust go])}])
      clicked.handle_mouse(pane_click(4, 3)) # label 0, input 1, then ruby, rust, go
      expect(clicked.values).to eq(lang: "rust")

      expect(press(clicked, "escape")).to eq(result.cancelled)
    end

    # The field took the UTF-8 copy ("caf\u{FFFD}.txt"); holding the name itself,
    # a required field must not raise Encoding::CompatibilityError on submit.
    it "submits the suggestion picked in an Autocomplete field as given, by keyboard or click, required or not" do
      latin = String.new("caf\xE9.txt", encoding: Encoding::UTF_8) # Dir.children of a Latin-1 name
      iso = "café.txt".encode(Encoding::ISO_8859_1)

      [[latin, "caf\u{FFFD}.txt"], [iso, "café.txt"]].each do |name, drawn|
        [true, false].each do |required|
          keyed = described_class.new(fields: [{name: :file, required: required, input: FormSpec::RC::Autocomplete.new(suggestions: ["tea", name])}])

          expect(press(keyed, "c", "a", "enter")).to have_attributes(kind: :submitted, value: match(file: equal(name)))
          expect(rows(screen_text(keyed, width: 16, height: 3))[1..]).to eq(["  #{drawn}", "  > #{drawn}"])
          press(keyed, "x")
          expect(keyed.values).to eq(file: "#{drawn}x")

          clicked = described_class.new(fields: [{name: :file, required: required, input: FormSpec::RC::Autocomplete.new(suggestions: [name])}])
          clicked.handle_mouse(pane_click(4, 2)) # label 0, input 1, then the name
          expect(press(clicked, "ctrl+s")).to have_attributes(kind: :submitted, value: match(file: equal(name)))
        end
      end
    end

    # suggestions= dropped the pick it left out: ctrl+s sent the UTF-8 copy.
    it "submits the picked name after suggestions= leaves it out, until the text changes" do
      name = "caf\xE9.txt".b
      files = FormSpec::RC::Autocomplete.new(suggestions: [name, "tea"])
      form = described_class.new(fields: [{name: :file, input: files}])
      form.handle_mouse(pane_click(4, 2)) # label 0, input 1, then the name

      files.suggestions = ["tea"]
      expect(press(form, "ctrl+s")).to have_attributes(kind: :submitted, value: match(file: equal(name)))
      press(form, "x")
      expect(form.values).to eq(file: "caf\u{FFFD}.txtx")
    end

    # The Form skips value= when the typed text spells out the suggestion picked:
    # the field held no pick, and after a reorder enter sent the other name.
    it "keeps a pick the typed text spells out highlighted across suggestions=" do
      files = FormSpec::RC::Autocomplete.new(suggestions: %w[caf cafeteria])
      form = described_class.new(fields: [{name: :file, input: files}])
      press(form, "c", "a", "f")
      form.handle_mouse(pane_click(4, 2)) # label 0, input 1, then caf and cafeteria

      files.suggestions = %w[cafeteria caf].map(&:dup) # the list built anew
      expect(press(form, "enter")).to eq(result.submitted(file: "caf"))
    end

    # == took the US-ASCII name for the same typed UTF-8 text, so the field kept its copy.
    it "submits a suggestion read in a C locale as given when the typed text spells it out" do
      name = String.new("tea.txt", encoding: Encoding::US_ASCII) # Dir.children in a C locale
      form = described_class.new(fields: [{name: :file, input: FormSpec::RC::Autocomplete.new(suggestions: [name, "toast"])}])

      expect(press(form, *"tea.txt".chars, "enter")).to have_attributes(kind: :submitted, value: match(file: equal(name)))
    end

    # The matches narrowed to the picked text and the highlight kept its row: it
    # moved to the other name drawn alike, and enter sent that one.
    it "keeps the picked suggestion highlighted among names drawn alike" do
      first = "caf\xE9.txt".b
      files = FormSpec::RC::Autocomplete.new(suggestions: ["xyz", first, "caf\xE8.txt".b])
      form = described_class.new(fields: [{name: :file, input: files}])
      form.handle_mouse(pane_click(4, 3)) # label 0, input 1, then xyz and the two names

      expect(press(form, "enter")).to have_attributes(kind: :submitted, value: match(file: equal(first)))
    end

    # The field turned the tab into a space: the filter dropped the picked name
    # for the other one, highlighted, and enter sent that one.
    it "keeps a picked name whose tab the field shows as a space" do
      tabbed = "caf\tMenu".b
      files = FormSpec::RC::Autocomplete.new(suggestions: [tabbed, "caf Menu"])
      form = described_class.new(fields: [{name: :file, input: files}])
      form.handle_mouse(pane_click(4, 2)) # label 0, input 1, then the two names

      expect(files.filtered_suggestions).to eq([tabbed, "caf Menu"])
      expect(press(form, "enter")).to have_attributes(kind: :submitted, value: match(file: equal(tabbed)))
    end

    # The encoding check asked the field's value for an encoding it does not have: NoMethodError.
    it "keeps a custom field's value that compares equal to the String it submits" do
      code = Struct.new(:code) { def ==(other) = code == other }
      field = Class.new(Ratacharm::Component) do
        attr_accessor :value

        def handle_key(_event) = Charming::Components::Result.submitted("ok")
      end.new
      kept = field.value = code.new("ok")
      form = described_class.new(fields: [{name: :pick, input: field}])

      expect(press(form, "enter")).to have_attributes(kind: :submitted, value: match(pick: equal(kept)))
      expect(field.value).to equal(kept)
    end
  end

  describe "validation" do
    def submit(input, validate: nil, required: false)
      form = described_class.new(fields: [{name: :field, input: input, validate: validate, required: required}])
      [press(form, "ctrl+s"), form.errors]
    end

    def text(value) = FormSpec::RC::TextInput.new(value: value)

    it "follows Charming's validator contract: nil/true valid, false invalid, an Array of messages, else to_s" do
      digits = ->(value) { value.match?(/\A\d+\z/) }

      expect(submit(text("42"), validate: digits)).to eq([result.submitted(field: "42"), {}])
      expect(submit(text("abc"), validate: digits)).to eq([result.handled, {field: "invalid"}])
      expect(submit(text("a"), validate: ->(_) {})).to eq([result.submitted(field: "a"), {}])
      expect(submit(text("a"), validate: ->(_) { [] })).to eq([result.submitted(field: "a"), {}])
      expect(submit(text("a"), validate: ->(_) { ["too short", "no digit"] }).last).to eq(field: "too short, no digit")
      expect(submit(text("a"), validate: ->(_) { :taken }).last).to eq(field: "taken")
    end

    it "treats nil, whitespace, empty collections and false as blank when required, skipping the validator" do
      never = ->(_) { raise "the validator must not run on a blank required field" }

      expect(submit(text("  "), required: true, validate: never).last).to eq(field: "required")
      expect(submit(FormSpec::RC::Select.new(options: []), required: true).last).to eq(field: "required")
      expect(submit(described_class::Multiselect.new(options: %w[a]), required: true).last).to eq(field: "required")
      expect(submit(described_class::Confirm.new, required: true).last).to eq(field: "required")
      expect(submit(described_class::Confirm.new(value: true), required: true)).to eq([result.submitted(field: true), {}])
    end

    # strip raised Encoding::CompatibilityError on the option: the form went to the ErrorScreen.
    it "submits a required value that is not valid UTF-8 as given" do
      latin = String.new("caf\xE9.txt", encoding: Encoding::UTF_8) # Dir.children of a Latin-1 name

      expect(submit(FormSpec::RC::Select.new(options: [latin]), required: true))
        .to match([have_attributes(kind: :submitted, value: match(field: equal(latin))), {}])
    end
  end

  describe "mouse" do
    # Rows: name 0-2, note 3-4, color 5-7, terms 8-10 (label, input, spacer each).
    it "activates the clicked field and forwards the click input-local" do
      expect(form.handle_mouse(pane_click(0, 6))).to eq(result.handled)
      expect([form.active_index, color.open?]).to eq([2, true])

      form.handle_mouse(pane_click(4, 8)) # the open list grew the field: row 8 is "green"
      expect([color.selected_option, color.open?]).to eq(["green", false])

      form.handle_mouse(pane_click(0, 9)) # terms' input row toggles it
      expect([form.active_index, terms.value]).to eq([3, true])
    end

    it "keeps a Select field's value, and its list open, on a right or middle click on an option" do
      form.handle_mouse(pane_click(0, 6)) # opens color
      [2, 1].each do |button| # right, middle
        expect(form.handle_mouse(pane_click(4, 8, button: button))).to eq(result.handled) # row 8 is "green"
      end

      expect([form.values[:color], color.open?]).to eq(["red", true])
    end

    it "keeps an Autocomplete field's value on a right or middle click on a suggestion" do
      lang = FormSpec::RC::Autocomplete.new(suggestions: %w[ruby rust go])
      clicked = described_class.new(fields: [{name: :lang, input: lang}])
      [2, 1].each { |button| clicked.handle_mouse(pane_click(4, 3, button: button)) } # label 0, input 1, then ruby, rust, go

      expect([clicked.values, lang.selected_index]).to eq([{lang: ""}, 0])
      clicked.handle_mouse(pane_click(4, 3))
      expect(clicked.values).to eq(lang: "rust")
    end

    it "closes the open Select of the field it leaves" do
      form.handle_mouse(pane_click(0, 6))
      form.handle_mouse(pane_click(5, 0)) # name's label row

      expect([form.active_index, color.open?]).to eq([0, false])
    end

    it "ignores notes, spacers, rows past the end, and non-click events" do
      [3, 4, 2, 11].each { |y| expect(form.handle_mouse(pane_click(0, y))).to be_nil }
      expect(form.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 6, motion: true))).to be_nil
      expect([form.active_index, color.open?]).to eq([0, false])
    end

    it "ignores a click on the blank rows of a Multiselect field taller than its options" do
      tags = described_class::Multiselect.new(options: %w[a b])
      tall = described_class.new(fields: [{name: :tags, rows: 4, input: tags}]) # label 0, a 1, b 2, blank 3-4

      expect(tags.handle_mouse(pane_click(0, 2))).to be_nil
      [3, 4].each { |y| tall.handle_mouse(pane_click(4, y)) } # the first row past the options, and the last
      expect(tall.values).to eq(tags: [])
      expect(rows(screen_text(tags, width: 10, height: 4))).to eq(["> [ ] a", "  [ ] b", "", ""])

      tall.handle_mouse(pane_click(4, 2)) # the last option still toggles
      expect(tall.values).to eq(tags: %w[b])
    end

    it "moves a Multiselect field's highlight with the wheel, scrolling its rows, without moving the focus" do
      tags = described_class::Multiselect.new(options: %w[alpha beta gamma delta epsilon])
      scrolling = described_class.new(fields: [{name: :name, input: FormSpec::RC::TextInput.new}, {name: :tags, rows: 2, input: tags}])
      wheel = ->(button) { Charming::Events::MouseEvent.new(button: button, x: 4, y: 4) } # tags: label 3, rows 4-5

      3.times { expect(scrolling.handle_mouse(wheel.call(65))).to eq(result.handled) }
      expect(rows(screen_text(scrolling, width: 20, height: 7))[4, 2]).to eq(["    [ ] gamma", "  > [ ] delta"])
      scrolling.handle_mouse(wheel.call(64))
      expect(rows(screen_text(scrolling, width: 20, height: 7))[4, 2]).to eq(["  > [ ] gamma", "    [ ] delta"])
      expect(scrolling.active_index).to eq(0)
    end

    {right: 2, middle: 1}.each do |name, button|
      it "activates a Confirm or a Multiselect on a #{name} click without changing its value" do
        terms = described_class::Confirm.new
        tags = described_class::Multiselect.new(options: %w[a b])
        picking = described_class.new(fields: [
          {name: :name, input: FormSpec::RC::TextInput.new},
          {name: :terms, input: terms}, # label 3, box 4
          {name: :tags, input: tags} # label 6, a 7, b 8
        ])

        [[4, 1], [8, 2]].each do |y, index|
          expect(picking.handle_mouse(pane_click(4, y, button: button))).to eq(result.handled)
          expect(picking.active_index).to eq(index)
        end
        expect(picking.values).to eq(name: "", terms: false, tags: [])
        expect(rows(screen_text(tags, width: 10, height: 2))).to eq(["> [ ] a", "  [ ] b"])
        expect([terms, tags].map { |input| input.handle_mouse(pane_click(0, 0, button: button)) }).to eq([nil, nil])
      end
    end

    it "activates on the help row without forwarding" do
      input = FormSpec::RC::TextInput.new(value: "abc")
      form = described_class.new(fields: [{name: :a, input: FormSpec::RC::TextInput.new}, {name: :b, input: input, help: "hint"}])

      form.handle_mouse(pane_click(4, 5)) # b: label 3, input 4, help 5
      expect([form.active_index, input.cursor]).to eq([1, 3])
      form.handle_mouse(pane_click(3, 4))
      expect(input.cursor).to eq(1)
    end
  end

  describe "drawing" do
    let(:form) do
      described_class.new(fields: [
        {name: :first_name, required: true, input: FormSpec::RC::TextInput.new, help: "as on your ID"},
        {note: "Extras"},
        {name: :terms, label: "I accept", required: true, input: described_class::Confirm.new}
      ])
    end

    # The label drew nothing, ratatui raised TypeError on the note and help line, and the error message raised Encoding::CompatibilityError.
    it "draws notes, labels, help lines and error messages read in a C locale or as bytes as UTF-8" do
      read = String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII) # File.read in a C locale
      bytes = "\xC3\xA9t\xC3\xA9".b # ENV, File.binread

      [[read, bytes, "café", "été"], [bytes, read, "été", "café"]].each do |first, second, first_text, second_text|
        [second, [second]].each do |message|
          input = FormSpec::RC::TextInput.new
          form = described_class.new(fields: [{note: first}, {name: :a, label: second, help: first, input: input, validate: ->(_) { message }}])
          press(form, "ctrl+s")

          expect(rows(screen_text(form, width: 24, height: 7))).to eq([first_text, "", "#{second_text}  ✗ #{second_text}", "", "  #{first_text}", "", ""])
        end
      end
    end

    # Charming's humanize ran its regexps on the raw name: a US-ASCII name raised ArgumentError.
    it "humanizes a field name read in a C locale or as bytes as UTF-8 and keeps the name as the key" do
      [String.new("caf\xC3\xA9_x", encoding: Encoding::US_ASCII), "caf\xC3\xA9_x".b].each do |name|
        form = described_class.new(fields: [{name: name, input: FormSpec::RC::TextInput.new, validate: ->(_) { "bad" }}])
        press(form, "ctrl+s")

        expect(rows(screen_text(form, width: 20, height: 3)).first).to eq("Café x  ✗ bad")
        expect(form.values.keys).to eq([name])
        expect(form.errors.keys).to eq([name])
      end
    end

    # ratatui raised TypeError on such a help, at every draw.
    it "draws a help of any type via to_s" do
      {:hint => "hint", 42 => "42"}.each do |help, text|
        form = described_class.new(fields: [{name: :a, input: FormSpec::RC::TextInput.new, help: help}])

        expect(rows(screen_text(form, width: 12, height: 4))).to eq(["A", "", "  #{text}", ""])
      end
    end

    it "draws no help line for false, as for nil" do
      [false, nil].each do |help|
        form = described_class.new(fields: [{name: :a, input: FormSpec::RC::TextInput.new, help: help}])

        expect(form.height).to eq(3) # label, input, spacer
        expect(rows(screen_text(form, width: 12, height: 4))).to eq(["A", "", "", ""])
      end
    end

    it "draws a help made of ratatui text as it is, arrays included" do
      red = RatatuiRuby::Text::Span.new(content: "red", style: {fg: :red})

      [red, RatatuiRuby::Text::Line.new(spans: [red]), [red, "cut"]].each do |help|
        headless(12, 4) do
          Ratacharm::Renderer.new.render(described_class.new(fields: [{name: :a, input: FormSpec::RC::TextInput.new, help: help}]))
          expect(rows(RatatuiRuby.get_buffer_content)).to eq(["A", "", "  red", ""])
          expect(RatatuiRuby.get_cell_at(2, 2).fg).to eq(:red)
        end
      end
    end

    # Every field kept a cell for the cursor: an inactive one showed "BCDEFGH".
    it "shows the whole value of an inactive field as wide as its input" do
      codes = described_class.new(fields: %i[a b].map { |name| {name: name, input: FormSpec::RC::TextInput.new(value: "ABCDEFGH")} })
      codes.focused = true

      expect(rows(screen_text(codes, width: 10, height: 6))).to eq(["A", "  BCDEFGH", "", "B", "  ABCDEFGH", ""])
    end

    it "humanizes missing labels, marks required fields, and draws notes, help lines and errors" do
      press(form, "ctrl+s")

      expect(form.height).to eq(9)
      expect(rows(screen_text(form, width: 30, height: 9))).to eq([
        "First name *  ✗ required", "", "  as on your ID", "", "Extras", "", "I accept *  ✗ required", "  [ ]", ""
      ])
    end

    it "clips to its area, also narrower than the input indent, and never raises on tiny areas" do
      two = described_class.new(fields: [
        {name: :a, input: FormSpec::RC::TextInput.new(value: "aaa")}, {name: :b, input: FormSpec::RC::TextInput.new(value: "bbb")}
      ])

      text = draw_text(width: 20, height: 6) { |frame, _| two.draw(frame, FormSpec::Rect.new(x: 0, y: 0, width: 20, height: 3)) }
      expect(rows(text)).to eq(["A", "  aaa", "", "", "", ""])

      text = draw_text(width: 20, height: 6) { |frame, _| two.draw(frame, FormSpec::Rect.new(x: 0, y: 0, width: 1, height: 6)) }
      expect(rows(text)).to eq(["A", "", "", "B", "", ""])

      [[0, 0], [1, 1], [2, 2], [3, 0]].each do |width, height|
        expect { draw_text(width: 4, height: 4) { |frame, _| form.draw(frame, FormSpec::Rect.new(x: 0, y: 0, width: width, height: height)) } }.not_to raise_error
      end
    end

    it "clips an open Select's list at the bottom of its area" do
      long = described_class.new(fields: [{name: :n, input: FormSpec::RC::Select.new(options: (1..9).map { |n| "o#{n}" })}])
      press(long, "enter", "end")

      text = draw_text(width: 10, height: 6) { |frame, _| long.draw(frame, FormSpec::Rect.new(x: 0, y: 0, width: 10, height: 4)) }
      expect(rows(text)).to eq(["N", "  o1 ▴", "    o8", "  > o9", "", ""])
    end

    it "styles the active label with the focus style, errors with :warn and help with :muted" do
      press(form, "ctrl+s")
      form.focused = true
      headless(30, 4) do
        Ratacharm::Renderer.new.render(form)
        expect([RatatuiRuby.get_cell_at(0, 0).fg, RatatuiRuby.get_cell_at(0, 0).modifiers]).to eq([:yellow, [:bold]])
        expect([RatatuiRuby.get_cell_at(14, 0).fg, RatatuiRuby.get_cell_at(14, 0).modifiers]).to eq([:yellow, []])
        expect(RatatuiRuby.get_cell_at(2, 2).fg).to eq(:dark_gray)
      end

      nord = Charming::UI::Theme.load_builtin("nord")
      form.app_theme = nord
      headless(30, 4) do
        Ratacharm::Renderer.new.render(form)
        expect(RatatuiRuby.get_cell_at(0, 0).fg).to eq(Ratacharm::Theme.style(nord, :title).fg)
        expect(RatatuiRuby.get_cell_at(14, 0).fg).to eq(Ratacharm::Theme.style(nord, :warn).fg)
        expect(RatatuiRuby.get_cell_at(2, 2).fg).to eq(Ratacharm::Theme.style(nord, :muted).fg)
      end
    end

    it "hands its theme to the inputs, as it hands them the focus" do
      nord = Charming::UI::Theme.load_builtin("nord")
      themed = described_class.new(fields: [{name: :a, input: FormSpec::RC::TextInput.new(placeholder: "hint")}, {name: :b, input: color}])
      themed.app_theme = nord
      themed.focused = true
      press(themed, "tab", "enter") # open the Select: field row 4, options 5-7

      headless(20, 9) do
        Ratacharm::Renderer.new.render(themed)
        expect(RatatuiRuby.get_cell_at(2, 1).fg).to eq(Ratacharm::Theme.style(nord, :muted).fg) # placeholder
        expect(RatatuiRuby.get_cell_at(2, 4).fg).to eq(Ratacharm::Theme.style(nord, :title).fg) # the focused Select
        expect(RatatuiRuby.get_cell_at(4, 6).bg).to eq(Ratacharm::Theme.style(nord, :text).bg) # an option row
      end
    end

    # Open, the form grows over the panes below it and takes the mouse on its
    # whole pane: it paints all of it, the indent and the spacer rows too.
    it "covers its whole pane over the text behind while a Select is open, and only then" do
      picker = described_class.new(fields: [{name: :color, input: FormSpec::RC::Select.new(options: %w[a b])}])
      over_text = lambda do
        headless(10, 6) do
          RatatuiRuby.draw do |frame|
            frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: (["X" * 10] * 6).join("\n")), frame.area)
            picker.draw(Ratacharm::ClippedFrame.new(frame), frame.area)
          end
          [rows(RatatuiRuby.get_buffer_content), RatatuiRuby.get_cell_at(9, 5).bg]
        end
      end
      expect(over_text.call.first).to eq(["ColorXXXXX", "XXa ▾XXXXX", *["X" * 10] * 4])

      press(picker, "enter")
      expect(over_text.call.first).to eq(["Color", "  a ▴", "  > a", "    b", "", ""])

      nord = Charming::UI::Theme.load_builtin("nord")
      picker.app_theme = nord
      expect(over_text.call.last).to eq(Ratacharm::Theme.style(nord, :text).bg) # no hole in the theme
    end
  end

  describe "at the bottom of the screen" do
    def at(y, width: 24) = FormSpec::Rect.new(x: 0, y: y, width: width, height: 1)

    # The pane rect gives a form on row *y* of a screen of *height* rows.
    def placed(form, y, height, width: 24)
      form.screen_area = FormSpec::Rect.new(x: 0, y: 0, width: 24, height: height)
      form.rect(at(y, width: width))
    end

    def above(y, height) = Ratacharm::Component::DropdownAbove.new(x: 0, y: y, width: 24, height: height)

    def opened(form, index)
      press(form, *Array.new(index, "tab"), "enter")
      form
    end

    def text_field(name, value) = {name: name, input: FormSpec::RC::TextInput.new(value: value)}

    def color_field(options = %w[red green blue], **field) = {name: :color, input: FormSpec::RC::Select.new(options: options), **field}

    def form_of(*fields) = described_class.new(fields: fields)

    # The Select in the last field, on the form's row 7.
    def city_form(options = %w[red green blue], *after)
      form_of(text_field(:name, "Ada"), text_field(:city, "Rome"), color_field(options), *after)
    end

    def drawn(component, pane, height, background: nil)
      rows(draw_text(width: 24, height: height) do |frame, area|
        frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: Array.new(height, background * 24).join("\n")), area) if background
        component.draw(frame, pane)
      end)
    end

    # An open Select between two fields. Placed on row 1 of 8: Name on row 1, the
    # options on rows 2 to 4, the Select on 5, Notes on 7.
    def color_form = opened(form_of(text_field(:name, "Ada"), color_field, text_field(:notes, "later")), 1)

    # color_form, there, after a click on a screen row.
    def clicked(row, x: 4)
      form = color_form
      pane = placed(form, 1, 8)
      drawn(form, pane, 8)
      expect(form.handle_mouse(pane_click(x, row - pane.y))).to eq(result.handled)
      form
    end

    it "opens the list of a Select in its last field above the field, with the highlight visible" do
      form = opened(city_form, 2)
      pane = placed(form, 1, 10)

      expect(drawn(form, pane, 10)).to eq(["", "Name", "  Ada", "", "City", "  > red", "    green", "    blue", "  red ▴", ""])
      expect(pane).to eq(above(1, 9))
      expect(pane.field_y).to eq(8)

      form.handle_key(key_event("down"))
      expect(drawn(form, pane, 10)).to eq(["", "Name", "  Ada", "", "City", "    red", "  > green", "    blue", "  red ▴", ""])
    end

    it "keeps the fields where the closed form draws them, the Select's help line and the field after it included" do
      form = form_of(text_field(:name, "Ada"), text_field(:city, "Rome"), color_field(%w[red green blue gold black], help: "pick one"), text_field(:notes, "later"))
      closed = drawn(form, placed(form, 0, 12), 12)
      opened(form, 2)
      open = drawn(form, placed(form, 0, 12), 12)

      expect(open[2, 6]).to eq(["  > red", "    green", "    blue", "    gold", "    black", "  red ▴"])
      expect(open[0, 2]).to eq(closed[0, 2]) # Name above the list, fixed
      expect(open[8..]).to eq(closed[8..]).and eq(["  pick one", "", "Notes", "  later"])
    end

    it "grows the pane above the top of the form over the text behind when the list is taller than the form" do
      form = opened(city_form(("a".."i").to_a), 2)
      pane = placed(form, 4, 13)

      expect(drawn(form, pane, 13, background: "X")).to eq([
        "XXXXXXXXXXXXXXXXXXXXXXXX", "XXXXXXXXXXXXXXXXXXXXXXXX",
        "  > a", "    b", "    c", "    d", "    e", "    f", "    g", "    h", "    i",
        "  a ▴", ""
      ])
      expect(pane).to eq(above(2, 11))
      expect(pane.field_y).to eq(11)
    end

    it "cuts a list taller than the screen at its top, keeps the highlight visible at end, and clicks follow the scroll" do
      form = opened(form_of(text_field(:name, "Ada"), color_field(("a".."i").to_a)), 1)
      form.handle_key(key_event("end"))
      pane = placed(form, 2, 8)

      expect(drawn(form, pane, 8, background: "X")).to eq(["    d", "    e", "    f", "    g", "    h", "  > i", "  a ▴", ""])
      expect(pane).to eq(above(0, 8))
      expect(pane.field_y).to eq(6)

      expect(form.handle_mouse(pane_click(4, 0))).to eq(result.handled)
      expect(form.values[:color]).to eq("d")
    end

    it "follows the grown pane on a click on a field after the Select" do
      form = opened(city_form(("a".."i").to_a, text_field(:notes, "later")), 2)
      pane = placed(form, 4, 15)
      drawn(form, pane, 15, background: "X")

      expect(pane).to eq(above(2, 14))
      expect(form.handle_mouse(pane_click(4, 14 - pane.y))).to eq(result.handled) # Notes' input row
      expect([form.active_index, form.open?]).to eq([3, false])
    end

    it "keeps the list below when the options fit exactly in the rows under the field, the pane of height" do
      form = opened(form_of(color_field(%w[o0 o1 o2])), 0)
      pane = placed(form, 0, 5)

      expect(pane).to eq(at(0).with(height: form.height))
      expect(drawn(form, pane, 5)).to eq(["Color", "  o0 ▴", "  > o0", "    o1", "    o2"])
    end

    it "opens the list above once a row is missing under the field and more rows are free above" do
      form = opened(form_of(color_field(%w[o0 o1 o2])), 0)
      pane = placed(form, 2, 6)

      expect(drawn(form, pane, 6)).to eq(["  > o0", "    o1", "    o2", "  o0 ▴", "", ""])
      expect(pane).to eq(above(0, 5))
      expect(pane.field_y).to eq(3)
    end

    it "keeps the list below when as many rows are free above as below" do
      form = opened(form_of(color_field(%w[o0 o1 o2 o3 o4])), 0)
      pane = placed(form, 2, 7)

      expect(pane).to eq(at(2).with(height: form.height))
      expect(drawn(form, pane, 7)).to eq(["", "", "Color", "  o0 ▴", "  > o0", "    o1", "    o2"])
    end

    it "gives the pane of height below even with a negative y" do
      form = opened(form_of(color_field), 0)

      expect(placed(form, -2, 12)).to eq(at(-2).with(height: form.height))
    end

    it "draws a form with the list above from row 0 with a negative y" do
      form = opened(city_form, 2)
      pane = placed(form, -2, 9)

      expect(drawn(form, pane, 9)).to eq(["Name", "  Ada", "", "City", "  > red", "    green", "    blue", "  red ▴", ""])
      expect(pane).to eq(above(0, 8)) # to the field's row: the closed pane ends above it
      expect(pane.field_y).to eq(7)
    end

    it "ends the pane where the closed one ends, with a negative y too" do
      [-2, 0].each do |y|
        form = city_form(%w[red green blue gold black], text_field(:notes, "later"))
        closed = placed(form, y, 11)
        opened(form, 2)

        expect(placed(form, y, 11)).to eq(above(0, closed.bottom))
      end
    end

    it "picks the option clicked on each row of the list above, indent and covered label included, and closes on the field row" do
      [["red", 2, 4], ["green", 3, 0], ["blue", 4, 0], ["red", 5, 4]].each do |option, row, x|
        form = clicked(row, x: x)
        expect([form.values[:color], form.active_index, form.open?]).to eq([option, 1, false])
      end
    end

    it "activates the field clicked on a free row above the list or after it, and submits the picked value with ctrl+s" do
      name, notes = clicked(1), clicked(7) # their labels
      expect([name.active_index, name.open?]).to eq([0, false])
      expect([notes.active_index, notes.open?]).to eq([2, false])

      expect(press(clicked(3), "ctrl+s")).to eq(result.submitted(name: "Ada", color: "green", notes: "later"))
    end

    it "does not pick an option on a click on the blank rows of a rows: 2 Select field" do
      form = opened(form_of(text_field(:name, "Ada"), color_field(%w[opt0 opt1 opt2], rows: 2)), 1)
      pane = placed(form, 1, 8)

      expect(drawn(form, pane, 8)).to eq(["", "Name", "  > opt0", "    opt1", "    opt2", "  opt0 ▴", "", ""])
      expect(form.handle_mouse(pane_click(4, 6 - pane.y))).to eq(result.handled)
      expect([form.values[:color], form.open?]).to eq(["opt0", true])
    end

    it "moves the highlight of the list above with the wheel, and selects the new option" do
      form = color_form
      pane = placed(form, 1, 8)
      drawn(form, pane, 8)

      expect(form.handle_mouse(pane_click(4, 3 - pane.y, button: 65))).to eq(result.handled)
      expect(drawn(form, pane, 8)).to eq(["", "Name", "    red", "  > green", "    blue", "  red ▴", "", "Notes"])
      press(form, "enter")
      expect(form.values[:color]).to eq("green")
    end

    it "hides the labels beside the list, painting the indent with the theme background" do
      nord = Charming::UI::Theme.load_builtin("nord")
      form = color_form
      form.app_theme = nord
      pane = placed(form, 1, 8)

      cells = headless(24, 8) do
        RatatuiRuby.draw { |frame| form.draw(Ratacharm::ClippedFrame.new(frame), pane) }
        (2..4).flat_map { |y| (0..1).map { |x| RatatuiRuby.get_cell_at(x, y) } }
      end

      expect(cells.map(&:symbol)).to eq([" "] * 6)
      expect(cells.map(&:bg)).to eq([Ratacharm::Theme.style(nord, :text).bg] * 6)
    end

    it "draws the form from the top of a pane computed before the list closed" do
      form = opened(city_form, 2)
      pane = placed(form, 1, 10)
      press(form, "tab")

      expect(drawn(form, pane, 10)).to eq(["", "Name", "  Ada", "", "City", "  Rome", "", "Color", "  red ▾", ""])
    end

    it "keeps the list visible and cuts the field off when the screen is shorter than the one rect saw" do
      form = opened(city_form, 2)
      pane = placed(form, 1, 10)

      expect(drawn(form, pane, 7, background: "X")).to eq([
        "XXXXXXXXXXXXXXXXXXXXXXXX", "Name", "  Ada", "", "City", "  > red", "    green"
      ])
    end

    it "keeps height unchanged across a draw with the list above" do
      form = opened(city_form, 2)

      expect { drawn(form, placed(form, 1, 10), 10) }.not_to change(form, :height)
    end

    it "gives the pane of height without a screen area, closed, or with an Autocomplete in its last field" do
      form = opened(city_form, 2)
      expect(form.rect(at(1))).to eq(at(1).with(height: form.height))

      closed = city_form
      expect(placed(closed, 1, 10)).to eq(at(1).with(height: closed.height))

      auto = form_of(text_field(:name, "Ada"), {name: :lang, input: FormSpec::RC::Autocomplete.new(suggestions: %w[ruby rust go])})
      press(auto, "tab") # the active field, as an open Select
      pane = placed(auto, 1, 7)
      expect(pane).to eq(at(1).with(height: auto.height))
      expect(drawn(auto, pane, 7)).to eq(["", "Name", "  Ada", "", "Lang", "", "  > ruby"])
    end

    it "never raises on tiny panes and screens with the list above" do
      (1..4).each do |height|
        (-1..height + 1).each do |y|
          (0..3).each do |width|
            form = color_form
            expect { drawn(form, placed(form, y, height, width: width), height) }.not_to raise_error
          end
        end
      end
    end
  end

  it "rejects an input without a value, which could only fail on submit" do
    [FormSpec::RC::Calendar.new, FormSpec::RC::MultiSelectList.new(items: %w[a]), FormSpec::RC::Filepicker.new(root: __dir__),
      FormSpec::RC::Button.new(label: "ok")].each do |input|
      expect { described_class.new(fields: [{name: :x, input: input}]) }
        .to raise_error(ArgumentError, /form field :x: #{input.class} has no value/)
    end
  end

  it "is safe without fields, or with notes only" do
    [described_class.new(fields: []), described_class.new(fields: [{note: "only text"}])].each do |empty|
      expect(empty.captures_text?).to be true
      expect(empty.active_index).to eq(0)
      %w[a tab shift+tab enter down escape].each { |key| expect { press(empty, key) }.not_to raise_error }
      expect(press(empty, "a")).to be_nil
      expect(press(empty, "tab")).to be_nil
      expect(press(empty, "ctrl+s")).to eq(result.submitted({}))
      expect(empty.handle_mouse(pane_click(0, 0))).to be_nil
      expect(empty.handle_paste(Charming::Events::PasteEvent.new(text: "x"))).to eq(result.handled)
      expect { screen_text(empty, width: 10, height: 2) }.not_to raise_error
    end
  end

  describe described_class::Confirm do
    let(:confirm) { described_class.new }

    it "toggles with space and a click, checks with y/right, unchecks with n/left" do
      expect(press(confirm, "space")).to eq(Charming::Components::Result.handled)
      expect(confirm.value).to be true
      press(confirm, "n")
      expect(confirm.value).to be false
      press(confirm, "right")
      expect(confirm.value).to be true
      press(confirm, "left")
      confirm.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0))
      expect(confirm.value).to be true

      expect(press(confirm, "q")).to be_nil
      expect(press(confirm, "enter")).to be_nil # left to the Form
    end

    it "draws a checkbox" do
      expect(screen_text(confirm, width: 4, height: 1)).to eq("[ ] \n")
      confirm.value = true
      expect(screen_text(confirm, width: 4, height: 1)).to eq("[x] \n")
    end
  end

  describe described_class::Multiselect do
    let(:multi) { described_class.new(options: %w[a b c d], selected_indices: [3, 9, 3]) }

    it "toggles the highlighted option with space, in option order, capped by max_selections" do
      expect(multi.value).to eq(%w[d])
      press(multi, "space", "j", "down", "space")
      expect(multi.value).to eq(%w[a c d])
      press(multi, "home", "space", "end", "space", "k")
      expect(multi.value).to eq(%w[c])

      capped = described_class.new(options: %w[a b c], max_selections: 1)
      press(capped, "space", "down", "space")
      expect(capped.value).to eq(%w[a])
      expect(press(capped, "enter")).to be_nil # left to the Form
    end

    it "draws checkbox rows and toggles the clicked one, following the scroll" do
      expect(multi.height).to eq(4)
      expect(rows(screen_text(multi, width: 10, height: 4))).to eq(["> [ ] a", "  [ ] b", "  [ ] c", "  [x] d"])

      press(multi, "end")
      screen_text(multi, width: 10, height: 2) # rows c, d visible
      multi.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0))
      expect(multi.value).to eq(%w[c d])
    end

    # ratatui kept the offset of the last draw: a Form that grew back showed
    # e and f over blank rows, the first options hidden.
    describe "scroll offset" do
      let(:six) { described_class.new(options: %w[a b c d e f]) }

      before do
        press(six, "end")
        expect(rows(screen_text(six, width: 10, height: 2))).to eq(["  [ ] e", "> [ ] f"])
      end

      it "scrolls back as its rows grow, one row, then to every option" do
        expect(rows(screen_text(six, width: 10, height: 3))).to eq(["  [ ] d", "  [ ] e", "> [ ] f"])
        expect(rows(screen_text(six, width: 10, height: 6))).to eq(["  [ ] a", "  [ ] b", "  [ ] c", "  [ ] d", "  [ ] e", "> [ ] f"])
      end

      it "scrolls back by the one row it grew, the highlight not on the last option, clicks following" do
        screen_text(six, width: 10, height: 4) # scrolled to c-f
        press(six, "up")
        press(six, "up")

        expect(rows(screen_text(six, width: 10, height: 5))).to eq(["  [ ] b", "  [ ] c", "> [ ] d", "  [ ] e", "  [ ] f"])
        six.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0))
        expect(six.value).to eq(%w[b])
      end

      it "draws nothing once the app empties its options in place" do
        six.options.clear

        expect(screen_text(six, width: 10, height: 2).strip).to be_empty
      end

      it "keeps the window while the options fill its rows: end, then up" do
        press(six, "k")

        expect(rows(screen_text(six, width: 10, height: 2))).to eq(["> [ ] e", "  [ ] f"])
      end
    end

    # ratatui raised TypeError on the row of such an option.
    it "draws options read in a C locale or as bytes as UTF-8, the value staying the options" do
      read = String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII) # File.read in a C locale
      bytes = "\xC3\xA9t\xC3\xA9".b # ENV, File.binread
      options = described_class.new(options: [read, bytes], selected_indices: [1])

      expect(rows(screen_text(options, width: 10, height: 2))).to eq(["> [ ] café", "  [x] été"])
      expect(options.value.first).to equal(bytes)
      press(options, "space")
      expect(options.value[0]).to equal(read)
      expect(options.value[1]).to equal(bytes)
    end

    it "is safe without options" do
      empty = described_class.new(options: [])

      %w[space j k home end].each { |key| expect(press(empty, key)).to eq(Charming::Components::Result.handled) }
      expect(empty.value).to eq([])
      [empty, multi].each do |component|
        expect { draw_text(width: 4, height: 2) { |frame, _| component.draw(frame, FormSpec::Rect.new(x: 0, y: 0, width: 0, height: 0)) } }.not_to raise_error
        expect { screen_text(component, width: 1, height: 1) }.not_to raise_error
      end
    end
  end

  describe "end to end" do
    let(:app) { FormSpec::Application.new }

    it "keeps tab inside the form, moving between fields of every kind" do
      expect(run_app(app, *type("a"), keystroke("tab"), keystroke("tab"), width: 50, height: 16).last).to include("active=2 focus=profile")
      expect(run_app(app, keystroke("tab"), keystroke("shift+tab"), width: 50, height: 16).last).to include("active=0 focus=profile")
    end

    it "swallows typed keys under an open Select; a closed one lets them reach the bindings" do
      frames = run_app(app, keystroke("tab"), keystroke("enter"), keystroke("x"), width: 50, height: 16)
      expect(frames.last.lines.first).to start_with("log:  active=1")
      expect(frames.last).to include("red ▴")

      expect(run_app(app, keystroke("tab"), keystroke("x"), width: 50, height: 16).last).to include("log: x active=1")
    end

    it "closes the open Select when the focus moves to another field, by keyboard or mouse" do
      frames = run_app(app, keystroke("tab"), keystroke("enter"), keystroke("tab"), width: 50, height: 16)
      expect(frames.last).to include("active=2").and include("red ▾")

      frames = run_app(app, click(3, 5), release(3, 5), click(3, 2), release(3, 2), width: 50, height: 16)
      expect(frames.map { |frame| frame.include?("red ▴") }).to eq([false, true, false]) # releases don't repaint
      expect(frames.last).to include("active=0")
    end

    it "submits with ctrl+s (validated) and cancels with escape" do
      frames = run_app(app, keystroke("ctrl+s"), *type("bo"), keystroke("ctrl+s"), keystroke("escape"), width: 50, height: 16)

      expect(frames.map { |frame| frame.lines.first.strip }).to include(start_with("log:  active=0"), start_with("log: saved=bo/red/ "))
      expect(frames.any? { |frame| frame.include?("Name *  ✗ required") }).to be true
      expect(frames.last).to include("log: saved=bo/red/,cancel")
    end

    it "opens a long Select in a form running past a short terminal" do
      frames = run_app(FormSpec::LongApplication.new, keystroke("enter"), keystroke("end"), width: 30, height: 6)

      expect(rows(frames.last)).to eq(["Country", "  country 1 ▴", "    country 17", "    country 18", "    country 19", "  > country 20"])
    end
  end
end

RSpec.describe Ratacharm::Components::Form, "basics" do
  let(:result) { Charming::Components::Result }
  let(:form) do
    described_class.new(fields: [
      {name: :title, label: "Title", required: true, input: Ratacharm::Components::TextInput.new},
      {name: :color, label: "Color", input: Ratacharm::Components::Select.new(options: %w[red blue])}
    ])
  end

  def key(name) = Charming::Events::KeyEvent.new(key: name)

  def char(c) = Charming::Events::KeyEvent.new(key: c.to_sym, char: c)

  it "routes typing to the active field and tabs between fields" do
    form.handle_key(char("h"))
    form.handle_key(char("i"))
    expect(form.values[:title]).to eq("hi")

    form.handle_key(key(:tab))
    expect(form.active_index).to eq(1)
    form.handle_key(Charming::Events::KeyEvent.new(key: :tab, shift: true))
    expect(form.active_index).to eq(0)
  end

  it "validates on submit, activates the first invalid field, then submits clean values" do
    form.handle_key(key(:enter)) # empty TextInput submits: advance
    form.handle_key(key(:enter)) # opens the Select
    form.handle_key(key(:down))
    expect(form.handle_key(key(:enter))).to eq(result.handled) # picks blue, last field: the submit fails
    expect(form.errors).to eq(title: "required")
    expect(form.active_index).to eq(0)

    form.handle_key(char("x"))
    ctrl_s = Charming::Events::KeyEvent.new(key: :s, char: "s", ctrl: true)
    expect(form.handle_key(ctrl_s)).to eq(result.submitted(title: "x", color: "blue"))
    expect(form.errors).to be_empty
  end

  it "cancels on escape unless the active field consumes it" do
    expect(form.handle_key(key(:escape))).to eq(result.cancelled)

    form.handle_key(key(:tab))
    form.handle_key(key(:enter)) # open the Select
    expect(form.handle_key(key(:escape))).to eq(result.handled) # the Select closes
    expect(form.handle_key(key(:escape))).to eq(result.cancelled)
  end

  it "scrolls the field under the wheel without moving the focus" do
    notes = Ratacharm::Components::TextArea.new(value: (1..10).map { |n| "line #{n}" }.join("\n"), cursor: 0)
    scrolling = described_class.new(fields: [
      {name: :title, input: Ratacharm::Components::TextInput.new},
      {name: :notes, input: notes, rows: 3}
    ])
    y = screen_text(scrolling, width: 30, height: 12).lines.index { |line| line.include?("line 1") }
    wheel = ->(button, at) { Charming::Events::MouseEvent.new(button: button, x: 4, y: at) }

    expect(scrolling.handle_mouse(wheel.call(65, y))).to eq(result.handled)
    expect(notes.offset).to eq(3)
    expect(scrolling.active_index).to eq(0)
    expect(scrolling.handle_mouse(wheel.call(65, 1))).to be_nil # a TextInput ignores the wheel
  end
end
