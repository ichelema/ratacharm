# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require "ratacharm/components/filepicker"

# A picker over FilepickerSpecApp.root in a 3-row pane under a log line;
# on_select logs the chosen path relative to the root.
module FilepickerSpecApp
  Rect = RatatuiRuby::Layout::Rect

  class << self
    attr_accessor :root
  end

  class ShowView < Ratacharm::View
    def panes(area) = {picker: Rect.new(x: 0, y: 1, width: area.width, height: 3)}

    def draw(frame, area)
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "log: #{log}"), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      picker.draw(frame, panes(area)[:picker])
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    on_select :picker, :picked
    slot(:picker) { Ratacharm::Components::Filepicker.new(root: FilepickerSpecApp.root) }

    def show = draw(ShowView.new(picker: picker, log: @log))

    def picked(path) = (@log = "picked=#{path.delete_prefix(FilepickerSpecApp.root)}") && show
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::Filepicker do
  let(:result) { Charming::Components::Result }
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }
  let(:picker) { described_class.new(root: @root) }

  # root/
  #   docs/guide.md, docs/api/
  #   lib/
  #   .git/
  #   README.md, .secret, Zeta.txt
  around do |example|
    Dir.mktmpdir do |dir|
      @root = dir
      FileUtils.mkdir_p([File.join(dir, "docs", "api"), File.join(dir, "lib"), File.join(dir, ".git")])
      %w[README.md .secret Zeta.txt docs/guide.md].each { |name| File.write(File.join(dir, name), "x") }
      example.run
    end
  end

  def press_keys(component, *names) = names.map { |name| component.handle_key(key_event(name)) }.last

  def mouse_at(y, button: 0, **flags) = Charming::Events::MouseEvent.new(button: button, x: 1, y: y, **flags)

  def rows(component, width: 14, height: 4) = screen_text(component, width: width, height: height).lines.map(&:rstrip)

  def cells(component, width: 14, height: 4)
    headless(width, height) do
      Ratacharm::Renderer.new.render(component)
      (0...height).flat_map { |y| (0...width).map { |x| RatatuiRuby.get_cell_at(x, y).then { |c| [c.symbol, c.fg, c.bg, c.modifiers] } } }
    end
  end

  describe "entries" do
    it "lists directories first, then files, each sorted, hiding dotfiles" do
      expect(picker.entries).to eq(%w[docs/ lib/ README.md Zeta.txt])
      expect(picker.current_dir).to eq(@root)
      expect(rows(picker)).to eq(["> docs/", "  lib/", "  README.md", "  Zeta.txt"])
    end

    it "shows dotfiles with show_hidden: or toggle_hidden" do
      expect(described_class.new(root: @root, show_hidden: true).entries).to eq(%w[.git/ docs/ lib/ .secret README.md Zeta.txt])

      expect(picker.toggle_hidden).to equal(picker)
      expect(picker.entries).to eq(%w[.git/ docs/ lib/ .secret README.md Zeta.txt])
      expect(picker.toggle_hidden.entries).to eq(%w[docs/ lib/ README.md Zeta.txt])
    end

    it "expands the root it is given" do
      Dir.chdir(@root) do
        expect(described_class.new(root: "docs").current_dir).to eq(File.join(File.expand_path("."), "docs"))
        expect(described_class.new.entries).to eq(%w[docs/ lib/ README.md Zeta.txt])
      end
    end

    it "lists nothing for a root that does not exist or is a file" do
      expect(described_class.new(root: File.join(@root, "gone")).entries).to eq([])
      expect(described_class.new(root: File.join(@root, "README.md")).entries).to eq([])
    end

    it "lists only the parent entry in a directory it cannot read" do
      locked = File.join(@root, "lib")
      skip "root reads every directory" if Process.uid.zero?

      File.chmod(0o000, locked)
      expect(press_keys(picker, "down", "enter")).to eq(result.handled)
      expect([picker.current_dir, picker.entries]).to eq([locked, ["../"]])
      expect(press_keys(picker, "enter")).to eq(result.handled)
      expect(picker.current_dir).to eq(@root)
    ensure
      File.chmod(0o755, locked)
    end

    it "survives a directory that vanished after it was listed" do
      expect(picker.entries.first).to eq("docs/")
      FileUtils.rm_r(File.join(@root, "docs"))

      expect(press_keys(picker, "enter")).to eq(result.handled)
      expect([picker.current_dir, picker.entries]).to eq([File.join(@root, "docs"), ["../"]])
      expect(picker.toggle_hidden.entries).to eq(["../"])
    end

    it "draws a name that is not valid UTF-8 with U+FFFD, selecting its real bytes" do
      File.write(File.join(@root, "lib", "bad\xFF.txt".b), "x")
      press_keys(picker, "down", "enter", "down")

      expect(rows(picker, height: 2)).to eq(["  ../", "> bad\u{FFFD}.txt"])
      expect(File.exist?(press_keys(picker, "enter").value)).to be true
    end

    it "reads non-ASCII names in a C locale, where Ruby tags paths as BINARY" do
      external = Encoding.default_external
      root = File.join(@root, "josé")
      FileUtils.mkdir_p(File.join(root, "dossié"))
      File.write(File.join(root, "café.txt"), "x")
      Encoding.default_external = Encoding::US_ASCII # what LANG=C gives Ruby

      # A UTF-8 root (a literal) and a BINARY one (Dir.pwd in that locale).
      [described_class.new(root: root), Dir.chdir(root) { described_class.new }].each do |browser|
        expect(rows(browser, height: 2)).to eq(["> dossié/", "  café.txt"])
        expect(File.exist?(press_keys(browser, "down", "enter").value)).to be true
      end
    ensure
      Encoding.default_external = external
    end
  end

  # File.join raised Encoding::CompatibilityError (US-ASCII and BINARY) in the constructor: Dir.children returned BINARY names.
  it "draws a non-ASCII root read in a C locale or as bytes as UTF-8, and selects paths with the same bytes" do
    root = File.join(@root, "été")
    FileUtils.mkdir_p(File.join(root, "café"))
    File.write(File.join(root, "tea.txt"), "x")

    [String.new(root, encoding: Encoding::US_ASCII), root.b].each do |read| # File.read in a C locale; ENV, File.binread
      browser = described_class.new(root: read)

      expect(rows(browser, height: 2)).to eq(["> café/", "  tea.txt"])
      expect(press_keys(browser, "down", "enter").value.b).to eq(File.join(root, "tea.txt").b)
    end
  end

  describe "keys" do
    it "enters a directory with enter, right or l, listing the parent entry first" do
      expect(press_keys(picker, "enter")).to eq(result.handled)
      expect([picker.current_dir, picker.entries]).to eq([File.join(@root, "docs"), %w[../ api/ guide.md]])

      expect(press_keys(picker, "down", "right")).to eq(result.handled)
      expect(picker.current_dir).to eq(File.join(@root, "docs", "api"))

      second = described_class.new(root: @root)
      press_keys(second, "j", "l")
      expect(second.current_dir).to eq(File.join(@root, "lib"))
    end

    it "selects a file's absolute path on enter; right and l leave files alone" do
      press_keys(picker, "down", "down")

      expect(press_keys(picker, "right")).to be_nil
      expect(press_keys(picker, "l")).to be_nil
      expect(press_keys(picker, "enter")).to eq(result.selected(File.join(@root, "README.md")))

      press_keys(picker, "up", "up", "enter", "down", "down")
      expect(press_keys(picker, "enter")).to eq(result.selected(File.join(@root, "docs", "guide.md")))
    end

    it "goes up with left, h, backspace or the parent entry, never above the root" do
      press_keys(picker, "enter", "down", "enter")
      expect(picker.current_dir).to eq(File.join(@root, "docs", "api"))

      expect(press_keys(picker, "backspace")).to eq(result.handled)
      expect(picker.current_dir).to eq(File.join(@root, "docs"))
      expect(press_keys(picker, "enter")).to eq(result.handled) # on "../"
      expect(picker.current_dir).to eq(@root)

      %w[left h backspace].each { |name| expect(press_keys(picker, name)).to be_nil }
      expect(picker.current_dir).to eq(@root)

      press_keys(picker, "enter")
      expect(press_keys(picker, "h")).to eq(result.handled)
      press_keys(picker, "enter")
      expect(press_keys(picker, "left")).to eq(result.handled)
      expect(picker.current_dir).to eq(@root)
    end

    it "starts each directory on its first entry" do
      press_keys(picker, "down", "enter")
      expect(rows(picker).first).to eq("> ../")

      press_keys(picker, "backspace")
      expect(rows(picker).first(2)).to eq(["> docs/", "  lib/"])
    end

    it "toggles dotfiles with ." do
      expect(press_keys(picker, ".")).to eq(result.handled)
      expect(picker.entries.first).to eq(".git/")
    end

    it "keeps List's navigation and leaves other keys unhandled" do
      expect(press_keys(picker, "down", "j", "page_down")).to eq(result.handled)
      expect(rows(picker).last).to eq("> Zeta.txt")
      expect(press_keys(picker, "k")).to eq(result.handled)
      expect(press_keys(picker, "x")).to be_nil
      expect(press_keys(picker, "escape")).to be_nil
    end

    it "turns the h/j/k/l letters off with keymap: nil" do
      plain = described_class.new(root: @root, keymap: nil)

      %w[j k l h].each { |name| expect(press_keys(plain, name)).to be_nil }
      expect(press_keys(plain, "down", "down", "enter")).to eq(result.selected(File.join(@root, "README.md")))
    end

    it "does nothing on enter in an empty root" do
      empty = described_class.new(root: File.join(@root, "docs", "api"))

      expect(empty.entries).to eq([])
      expect(press_keys(empty, "enter")).to be_nil
      expect(press_keys(empty, "right")).to be_nil
      expect(press_keys(empty, "down")).to eq(result.handled)
    end
  end

  describe "mouse" do
    it "activates the clicked entry like enter" do
      expect(picker.handle_mouse(mouse_at(2))).to eq(result.selected(File.join(@root, "README.md")))

      expect(picker.handle_mouse(mouse_at(0))).to eq(result.handled)
      expect(picker.current_dir).to eq(File.join(@root, "docs"))
      expect(picker.handle_mouse(mouse_at(0))).to eq(result.handled) # "../"
      expect(picker.current_dir).to eq(@root)
    end

    it "activates the entry drawn under the pointer once the listing has scrolled" do
      press_keys(picker, "down", "down", "down")
      drawn = rows(picker, height: 2)

      expect(drawn).to eq(["  README.md", "> Zeta.txt"])
      expect(picker.handle_mouse(mouse_at(0))).to eq(result.selected(File.join(@root, "README.md")))
    end

    {right: 2, middle: 1}.each do |name, button|
      it "opens neither a file nor a directory on a #{name} click" do
        expect(picker.handle_mouse(mouse_at(0, button: button))).to be_nil # docs/
        expect(picker.handle_mouse(mouse_at(2, button: button))).to be_nil # README.md
        expect([picker.current_dir, rows(picker).first]).to eq([@root, "> docs/"])
      end
    end

    it "moves with the wheel, ignoring releases, drags and clicks past the last entry" do
      expect(picker.handle_mouse(mouse_at(0, button: 65))).to eq(result.handled)
      expect(picker.handle_mouse(mouse_at(1, button: 3, release: true))).to be_nil
      expect(picker.handle_mouse(mouse_at(0, motion: true))).to be_nil
      expect(picker.handle_mouse(mouse_at(9))).to be_nil
      expect([picker.current_dir, rows(picker)[1]]).to eq([@root, "> lib/"])
    end
  end

  describe "drawing" do
    it "draws like a List of its entries, focus and theme included" do
      list = Ratacharm::Components::List.new(items: picker.entries)
      expect(cells(picker)).to eq(cells(list))

      [picker, list].each do |component|
        component.focused = true
        component.app_theme = nord
      end
      expect(cells(picker)).to eq(cells(list))
    end

    it "paints the highlight with the focus style while focused" do
      picker.focused = true

      headless(14, 4) do
        Ratacharm::Renderer.new.render(picker)
        expect(RatatuiRuby.get_cell_at(2, 0)).to have_attributes(symbol: "d", fg: :yellow, modifiers: include(:bold))
        expect(RatatuiRuby.get_cell_at(2, 1).fg).to be_nil
      end
    end

    it "draws on tiny areas without raising" do
      expect(screen_text(picker, width: 0, height: 0)).to eq("")
      expect(screen_text(picker, width: 1, height: 1)).to eq(">\n")
    end
  end

  it "browses into a directory and selects a file through on_select end to end" do
    FilepickerSpecApp.root = @root
    app = FilepickerSpecApp::Application.new
    frames = run_app(app, keystroke("enter"), keystroke("down"), keystroke("down"), keystroke("enter"), width: 40, height: 4)

    expect(frames[1]).to include("> ../")
    expect(frames.last).to include("log: picked=/docs/guide.md")
  end

  it "opens directories and files with clicks end to end" do
    FilepickerSpecApp.root = @root
    app = FilepickerSpecApp::Application.new
    frames = run_app(app, click(3, 1), release(3, 1), click(3, 3), release(3, 3), width: 40, height: 4)

    expect(frames.last).to include("log: picked=/docs/guide.md")
  end
end
