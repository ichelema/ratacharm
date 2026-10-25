# frozen_string_literal: true

require "spec_helper"

RSpec.describe Ratacharm::Backend do
  let(:backend) { described_class.new }

  def translate(event, backend: self.backend)
    allow(RatatuiRuby).to receive(:poll_event).and_return(event)
    backend.read_event(timeout: 0)
  end

  def key(code, *modifiers)
    translate(RatatuiRuby::Event::Key.new(code: code, modifiers: modifiers.map(&:to_s)))
  end

  def mouse(kind, button: "left", x: 4, y: 7, modifiers: [])
    translate(RatatuiRuby::Event::Mouse.new(kind: kind, x: x, y: y, button: button, modifiers: modifiers))
  end

  def fields(event)
    [event.key, event.char, event.ctrl, event.alt, event.shift]
  end

  describe "keys (same events as Charming's TTY KeyNormalizer)" do
    it "keeps plain characters, including non-ASCII ones" do
      expect(fields(key("a"))).to eq([:a, "a", false, false, false])
      expect(fields(key("é"))).to eq([:é, "é", false, false, false])
    end

    it "drops shift from characters, so key \"G\" and key \"?\" bindings match" do
      expect(fields(key("G", :shift))).to eq([:G, "G", false, false, false])
      expect(fields(key("?", :shift))).to eq([:"?", "?", false, false, false])
    end

    it "gives ctrl chords no char and a lowercase key (shortcuts, not text)" do
      expect(fields(key("s", :ctrl))).to eq([:s, nil, true, false, false])
      expect(fields(key("A", :ctrl, :shift))).to eq([:a, nil, true, false, false])
    end

    it "keeps the char on alt chords, like Charming's ESC-prefixed alt" do
      expect(fields(key("x", :alt))).to eq([:x, "x", false, true, false])
    end

    it "names space :space and gives enter/tab/space their printable char" do
      expect(fields(key(" "))).to eq([:space, " ", false, false, false])
      expect(fields(key(" ", :ctrl))).to eq([:space, nil, true, false, false])
      expect(fields(key("enter"))).to eq([:enter, "\n", false, false, false])
      expect(fields(key("tab"))).to eq([:tab, "\t", false, false, false])
    end

    it "translates esc and back_tab to Charming's names" do
      expect(fields(key("esc"))).to eq([:escape, nil, false, false, false])
      expect(fields(key("back_tab", :shift))).to eq([:tab, nil, false, false, true])
      expect(fields(key("back_tab", :ctrl, :shift))).to eq([:tab, nil, true, false, true])
    end

    it "names ctrl+\\ and ctrl+] as Charming's TTY does (crossterm reads them as ctrl+4/ctrl+5 on Unix)" do
      expect(fields(key("4", :ctrl))).to eq([:backslash, nil, true, false, false])
      expect(fields(key("\\", :ctrl))).to eq([:backslash, nil, true, false, false])
      expect(fields(key("5", :ctrl))).to eq([:square_close, nil, true, false, false])
      expect(fields(key("]", :ctrl))).to eq([:square_close, nil, true, false, false])
      expect(fields(key("4"))).to eq([:"4", "4", false, false, false])
    end

    it "keeps modifiers on named keys" do
      expect(fields(key("up", :shift))).to eq([:up, nil, false, false, true])
      expect(fields(key("left", :ctrl))).to eq([:left, nil, true, false, false])
      expect(fields(key("f5"))).to eq([:f5, nil, false, false, false])
      expect(fields(key("page_down", :alt))).to eq([:page_down, nil, false, true, false])
    end

    it "produces the binding signatures Charming resolves" do
      expect(Charming.key_signature(key("G", :shift))).to eq(Charming.key_binding_name("G"))
      expect(Charming.key_signature(key(" "))).to eq(Charming.key_binding_name("space"))
      expect(Charming.key_signature(key("p", :ctrl))).to eq(Charming.key_binding_name("ctrl+p"))
      expect(Charming.key_signature(key("back_tab", :shift))).to eq(Charming.key_binding_name("shift+tab"))
    end
  end

  describe "mouse" do
    it "translates clicks, buttons, and modifiers to Charming button codes" do
      expect(mouse("down")).to have_attributes(button: 0, x: 4, y: 7, click?: true)
      expect(mouse("down", button: "right").button_name).to eq(:right)
      expect(mouse("down", button: "middle").button_name).to eq(:middle)
      expect(mouse("down", modifiers: %w[ctrl shift])).to have_attributes(ctrl: true, shift: true, alt: false)
      expect(mouse("down", modifiers: %w[alt])).to have_attributes(ctrl: false, shift: false, alt: true)
    end

    it "translates releases so they never read as clicks (would double-fire buttons)" do
      expect(mouse("up")).to have_attributes(release?: true, click?: false)
    end

    it "translates drags as motion with the held button" do
      expect(mouse("drag")).to have_attributes(drag?: true, click?: false)
      expect(mouse("drag", button: "right")).to have_attributes(drag?: true, button_name: :right)
    end

    it "translates the wheel" do
      expect(mouse("scroll_up", button: "none").button_name).to eq(:scroll_up)
      expect(mouse("scroll_down", button: "none").scroll?).to be true
    end

    it "drops hover moves unless the app opted into mouse_motion :all" do
      expect(mouse("moved", button: "none")).to be_nil

      hover = described_class.new.tap { |b| b.enable_mouse_tracking(motion: :all) }
      moved = translate(RatatuiRuby::Event::Mouse.new(kind: "moved", x: 1, y: 2, button: "none"), backend: hover)
      expect(moved).to have_attributes(motion?: true, click?: false, release?: false)
    end

    it "drops the horizontal wheel (Charming would read 66/67 as a vertical scroll)" do
      expect(mouse("scroll_left", button: "none")).to be_nil
      expect(mouse("scroll_right", button: "none")).to be_nil
    end
  end

  describe "event loop hooks (coalesce_input, resize)" do
    it "peeks one event for input_pending?, then returns it from read_event" do
      expect(RatatuiRuby).to receive(:poll_event).with(timeout: 0.0).once
        .and_return(RatatuiRuby::Event::Key.new(code: "j", modifiers: []))

      expect([backend.input_pending?, backend.input_pending?]).to eq([true, true])
      expect(backend.read_event(timeout: 0).key).to eq(:j)
    end

    it "reports no pending input on an empty queue" do
      allow(RatatuiRuby).to receive(:poll_event).and_return(RatatuiRuby::Event::None.new)

      expect(backend.input_pending?).to be false
    end

    # Runtime#resume calls notify_resize: a stuck flag would hide every key after `fg`.
    it "reports the current size on the read after notify_resize, once" do
      allow(backend).to receive(:size).and_return([70, 20])
      expect(RatatuiRuby).to receive(:poll_event).once.and_return(RatatuiRuby::Event::Key.new(code: "j", modifiers: []))
      backend.notify_resize

      expect(backend.input_pending?).to be true
      expect(backend.read_event).to eq(Charming::Events::ResizeEvent.new(width: 70, height: 20))
      expect(backend.read_event.key).to eq(:j)
    end
  end

  describe "other events" do
    it "translates resize, paste, and focus changes" do
      resized = headless(10, 5) { translate(RatatuiRuby::Event::Resize.new(width: 90, height: 30)) }
      expect(resized).to eq(Charming::Events::ResizeEvent.new(width: 90, height: 30))
      expect(translate(RatatuiRuby::Event::Paste.new(content: "hi")))
        .to eq(Charming::Events::PasteEvent.new(text: "hi"))
      expect(translate(RatatuiRuby::Event::FocusGained.new).focused?).to be true
      expect(translate(RatatuiRuby::Event::FocusLost.new).focused?).to be false
    end

    it "reports the size ratatui draws at, not the resize payload (they differ on Windows)" do
      allow(RatatuiRuby).to receive(:resize_terminal)
      allow(backend).to receive(:size).and_return([30, 3])

      expect(translate(RatatuiRuby::Event::Resize.new(width: 31, height: 4)))
        .to eq(Charming::Events::ResizeEvent.new(width: 30, height: 3))
    end

    it "returns nil on Event::None so the runtime treats it as a timeout" do
      expect(translate(RatatuiRuby::Event::None.new)).to be_nil
    end

    it "polls with the runtime's timeout, defaulting to 50ms" do
      expect(RatatuiRuby).to receive(:poll_event).with(timeout: 0.05).and_return(RatatuiRuby::Event::None.new)
      backend.read_event
    end
  end

  describe "terminal lifecycle" do
    it "reads the size as [width, height] from the live terminal" do
      allow(RatatuiRuby).to receive(:get_terminal_size)
        .and_return(RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 100, height: 40))
      expect(backend.size).to eq([100, 40])
    end

    it "maps the alt screen onto init/restore without double-initializing" do
      allow(RatatuiRuby).to receive(:terminal_active?).and_return(false, true)
      expect(RatatuiRuby).to receive(:init_terminal).once
      expect(RatatuiRuby).to receive(:restore_terminal).once
      backend.enter_alt_screen
      backend.leave_alt_screen
    end

    it "drives Charming's suspend (SIGTSTP) and resume (SIGCONT) handlers" do
      allow(backend).to receive(:size).and_return([20, 4])
      runtime = Charming::Runtime.new(Charming::Application.new, backend: backend, renderer: Ratacharm::Renderer.new)
      allow(Process).to receive(:kill)
      allow(RatatuiRuby).to receive(:terminal_active?).and_return(true, false)
      expect(RatatuiRuby).to receive(:restore_terminal).once
      expect(RatatuiRuby).to receive(:init_terminal).once

      runtime.send(:suspend)
      expect(Process).to have_received(:kill).with("STOP", Process.pid)
      runtime.send(:resume)

      expect(backend.read_event).to eq(Charming::Events::ResizeEvent.new(width: 20, height: 4))
    end

    it "writes out-of-band escapes raw to stdout" do
      expect { backend.write_escape(Struct.new(:payload).new("\e]0;title\a")) }
        .to output("\e]0;title\a").to_stdout
    end
  end
end
