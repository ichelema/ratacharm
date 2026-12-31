# frozen_string_literal: true

require "spec_helper"
require_relative "support/tty_modes"

RSpec.describe Ratacharm::Backend do
  # The tty read_event waits on: a pipe holding a byte, so every read polls the
  # stubbed crossterm, and an idle one for the waiting specs.
  let(:tty) { IO.pipe.tap { |_, writer| writer.write("x") } }
  let(:idle) { IO.pipe }
  let(:backend) { on_tty(described_class.new) }
  let(:none) { RatatuiRuby::Event::None.new }
  let(:j) { RatatuiRuby::Event::Key.new(code: "j", modifiers: []) }

  after { [*tty, *idle].each { |io| io.close unless io.closed? } }

  def on_tty(backend, io = tty.first)
    backend.tap { allow(it).to receive(:tty).and_return(io) }
  end

  def terminal_size(width, height)
    allow(RatatuiRuby).to receive(:get_terminal_size)
      .and_return(RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: width, height: height))
  end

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

    # crossterm 0.29 on Windows reports AltGr as the typed char with CONTROL|ALT.
    context "with AltGr on Windows" do
      before { allow(Gem).to receive(:win_platform?).and_return(true) }

      it "types the char of a ctrl+alt key that is not an ASCII letter or digit" do
        expect(fields(key("@", :ctrl, :alt))).to eq([:"@", "@", false, false, false])
        expect(fields(key("€", :ctrl, :alt))).to eq([:€, "€", false, false, false])
        expect(fields(key("{", :ctrl, :alt, :shift))).to eq([:"{", "{", false, false, false])
        # "]" and "\\" keep their own key: CTRL_NAMES renames them only in ctrl chords.
        expect(fields(key("]", :ctrl, :alt))).to eq([:"]", "]", false, false, false])
        expect(fields(key("\\", :ctrl, :alt))).to eq([:"\\", "\\", false, false, false])
      end

      # ICH-553: they came as chords with no char, which no text field types.
      it "types every space but the ASCII one" do
        ["\u00A0", "\u1680", "\u2000", "\u200A", "\u202F", "\u205F", "\u3000"].each do |space|
          expect(fields(key(space, :ctrl, :alt))).to eq([space.to_sym, space, false, false, false])
        end
      end

      it "keeps ctrl+alt letters, digits and space as chords, and ctrl or alt alone as before" do
        expect(fields(key("a", :ctrl, :alt))).to eq([:a, nil, true, true, false])
        expect(fields(key("A", :ctrl, :alt, :shift))).to eq([:a, nil, true, true, false])
        expect(fields(key("1", :ctrl, :alt))).to eq([:"1", nil, true, true, false])
        expect(fields(key(" ", :ctrl, :alt))).to eq([:space, nil, true, true, false])
        expect(fields(key("@", :ctrl))).to eq([:"@", nil, true, false, false])
        expect(fields(key("@", :alt))).to eq([:"@", "@", false, true, false])
      end
    end

    it "keeps ctrl+alt chords on Linux and macOS, where the terminal translates AltGr" do
      allow(Gem).to receive(:win_platform?).and_return(false)
      expect(fields(key("@", :ctrl, :alt))).to eq([:"@", nil, true, true, false])
      expect(fields(key(" ", :ctrl, :alt))).to eq([:space, nil, true, true, false])
      no_break = "\u00A0"
      expect(fields(key(no_break, :ctrl, :alt))).to eq([no_break.to_sym, nil, true, true, false])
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

      hover = on_tty(described_class.new.tap { |b| b.enable_mouse_tracking(motion: :all) })
      event = RatatuiRuby::Event::Mouse.new(kind: "moved", x: 1, y: 2, button: "none")
      expect(translate(event, backend: hover)).to have_attributes(
        motion?: true, drag?: false, click?: false, release?: false, button_name: :release
      )

      hover.enable_mouse_tracking
      expect(translate(event, backend: hover)).to be_nil
    end

    it "drops the horizontal wheel (Charming would read 66/67 as a vertical scroll)" do
      expect(mouse("scroll_left", button: "none")).to be_nil
      expect(mouse("scroll_right", button: "none")).to be_nil
    end
  end

  # ICH-375: init_terminal's mouse capture turns on any-event tracking (?1003h),
  # so with mouse_motion :drag the terminal still sent a report for every move:
  # coalesce_input's drain of a held key stopped at the first one, and the
  # reports on the way at exit landed in the shell's input.
  describe "mouse modes" do
    let(:drags_only) { "\e[?1003l\e[?1002h" }

    def start(backend)
      allow(RatatuiRuby).to receive(:terminal_active?).and_return(false)
      allow(RatatuiRuby).to receive(:init_terminal)
      backend.enter_alt_screen
    end

    it "turns hover reports off after its own init_terminal, keeping clicks and drags" do
      allow(backend).to receive(:write_escape).and_call_original
      start(backend)

      expect { backend.enable_mouse_tracking }.to output(drags_only).to_stdout
      expect(backend).to have_received(:write_escape).with(drags_only).once
    end

    it "turns them off again after SIGCONT's init_terminal, not on a SIGCONT that finds the terminal running" do
      start(backend)
      expect { backend.enable_mouse_tracking(motion: :drag) }.to output(drags_only).to_stdout
      backend.suspend

      expect { backend.resume }.to output(drags_only).to_stdout
      allow(RatatuiRuby).to receive(:terminal_active?).and_return(true)
      expect { backend.resume }.not_to output.to_stdout
    end

    # Ruby refuses a write to $stdout in SIGCONT's trap when the main thread is
    # already inside one.
    it "turns them off on fd 1, as crossterm writes, when the resume cannot write to $stdout" do
      start(backend)
      expect { backend.enable_mouse_tracking }.to output(drags_only).to_stdout
      backend.suspend
      allow(backend).to receive(:write_escape).and_raise(ThreadError, "deadlock; recursive locking")

      expect { backend.resume }.to output(drags_only).to_stdout_from_any_process
      expect(backend).to have_received(:write_escape).with(drags_only).once
    end

    it "leaves the terminal alone with mouse_motion :all" do
      start(backend)

      expect do
        backend.enable_mouse_tracking(motion: :all)
        backend.suspend
        backend.resume
        translate(RatatuiRuby::Event::None.new)
      end.not_to output.to_stdout
    end

    # RatatuiRuby's test terminal (run_app, the specs) is not the terminal of
    # whoever runs them; Windows reads the mouse through the console API.
    it "writes nothing where it did not start crossterm on a tty" do
      RatatuiRuby.init_test_terminal(10, 2)
      expect { backend.tap(&:enter_alt_screen).enable_mouse_tracking }.not_to output.to_stdout
      RatatuiRuby.restore_terminal

      windows = on_tty(described_class.new)
      allow(Gem).to receive(:win_platform?).and_return(true)
      allow(IO).to receive(:console).and_return(nil)
      start(windows)
      expect { windows.enable_mouse_tracking }.not_to output.to_stdout
    ensure
      RatatuiRuby.restore_terminal if RatatuiRuby.terminal_active?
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

      expect(Timeout.timeout(2) { backend.input_pending? }).to be false
    end

    # ICH-375: a hover move the app never sees ended coalesce_input's drain, so a
    # held key acted once per repeat while the mouse moved.
    it "skips the events the app never sees, a hover without :all or the sideways wheel" do
      allow(RatatuiRuby).to receive(:poll_event).with(timeout: 0.0).and_return(
        RatatuiRuby::Event::Mouse.new(kind: "moved", x: 1, y: 2, button: "none"),
        RatatuiRuby::Event::Mouse.new(kind: "scroll_left", x: 1, y: 2, button: "none"),
        RatatuiRuby::Event::Key.new(code: "j", modifiers: [])
      )

      expect(backend.input_pending?).to be true
      expect(backend.read_event(timeout: 0).key).to eq(:j)
    end

    it "reports no pending input when only skipped events are queued" do
      moved = RatatuiRuby::Event::Mouse.new(kind: "moved", x: 1, y: 2, button: "none")
      allow(RatatuiRuby).to receive(:poll_event).and_return(moved, moved, RatatuiRuby::Event::None.new)

      expect(Timeout.timeout(2) { backend.input_pending? }).to be false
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
  end

  # ENV-1: crossterm spun forever, without the GVL, on a hung-up tty, so no
  # signal trap ran. The wait happens in Ruby; crossterm only reads what is there.
  describe "waiting for input" do
    let(:k) { RatatuiRuby::Event::Key.new(code: "k", modifiers: []) }
    let(:waiting) { on_tty(described_class.new, idle.first) }

    it "waits inside crossterm on Windows, where IO.select cannot wait on the console" do
      allow(Gem).to receive(:win_platform?).and_return(true)
      expect(waiting).not_to receive(:tty)
      expect(RatatuiRuby).to receive(:poll_event).with(timeout: 0.05).and_return(j)

      expect(waiting.read_event.key).to eq(:j)
    end

    context "on POSIX", skip: Gem.win_platform? && "IO.select cannot wait on the Windows console" do
      before { allow(idle.first).to receive(:wait_readable).and_call_original }

      it "never enters crossterm while the tty is idle, and waits the runtime's timeout, 50ms by default" do
        expect(RatatuiRuby).not_to receive(:poll_event)

        expect(waiting.read_event).to be_nil
        expect(waiting.read_event(timeout: 0.1)).to be_nil
        expect(Timeout.timeout(2) { waiting.input_pending? }).to be false
        expect(idle.first).to have_received(:wait_readable).with(0.05).once
        expect(idle.first).to have_received(:wait_readable).with(0.1).once
      end

      it "reads crossterm's leftover events without waiting on the tty, until it has none" do
        allow(RatatuiRuby).to receive(:poll_event).with(timeout: 0.0).and_return(j, k, none)
        idle.last.write("jk")

        expect(waiting.read_event(timeout: 1).key).to eq(:j)
        idle.first.read_nonblock(2) # crossterm read both keys at once
        expect(waiting.read_event(timeout: 1).key).to eq(:k)
        expect(waiting.read_event(timeout: 1)).to be_nil
        expect(waiting.read_event(timeout: 0.05)).to be_nil

        expect(RatatuiRuby).to have_received(:poll_event).exactly(3).times
        expect(idle.first).to have_received(:wait_readable).with(1).once
      end

      # crossterm reads 1 KB at a time and the rest only once more bytes come.
      it "waits the timeout, instead of spinning, while crossterm leaves bytes on the tty" do
        allow(RatatuiRuby).to receive(:poll_event).and_return(none)
        started = Process.clock_gettime(Process::CLOCK_MONOTONIC)

        Timeout.timeout(5) { 3.times { expect(backend.read_event(timeout: 0.05)).to be_nil } }

        expect(Process.clock_gettime(Process::CLOCK_MONOTONIC) - started).to be >= 0.15
        expect(RatatuiRuby).to have_received(:poll_event).at_most(160).times
      end

      # A large paste gives crossterm no event until its end, and the next piece can
      # come right after crossterm found the tty empty, many times over: the whole
      # timeout there made the paste slow. The pauses are read, not timed: a busy
      # machine makes each one longer.
      it "goes on reading a paste that comes in pieces, with a pause of 1 ms at most" do
        allow(RatatuiRuby).to receive(:poll_event).and_return(*Array.new(20) { none }, j)
        pauses = []
        allow(backend).to receive(:sleep) { pauses << it }

        expect(Timeout.timeout(5) { backend.read_event(timeout: 1) }.key).to eq(:j)
        expect(pauses.max).to be <= 0.001
      end

      it "asks crossterm once when it may not wait" do
        allow(RatatuiRuby).to receive(:poll_event).and_return(none)

        expect(Timeout.timeout(5) { backend.input_pending? }).to be false
        expect(RatatuiRuby).to have_received(:poll_event).once
      end

      it "raises EOFError when the terminal closes while crossterm finds nothing" do
        idle.last.write("x")
        expect(RatatuiRuby).to receive(:poll_event).once do
          idle.first.read_nonblock(1)
          idle.last.close
          none
        end

        expect { Timeout.timeout(5) { waiting.read_event(timeout: 1) } }.to raise_error(EOFError)
      end

      it "raises EOFError without polling crossterm when the tty is readable with no bytes" do
        expect(RatatuiRuby).not_to receive(:poll_event)
        idle.last.close

        expect { waiting.read_event }.to raise_error(EOFError)
        expect { waiting.input_pending? }.to raise_error(EOFError)
      end

      it "stops skipping the events the app never sees at a hangup" do
        idle.last.write("x")
        expect(RatatuiRuby).to receive(:poll_event).once do
          idle.first.read_nonblock(1) # crossterm read the hover report, then the terminal closed
          idle.last.close
          RatatuiRuby::Event::Mouse.new(kind: "moved", x: 1, y: 2, button: "none")
        end

        expect { Timeout.timeout(2) { waiting.input_pending? } }.to raise_error(EOFError)
      end

      it "checks for a hangup after the wait, before polling crossterm" do
        expect(RatatuiRuby).not_to receive(:poll_event)
        closer = Thread.new { sleep(0.05) && idle.last.close }

        expect { waiting.read_event(timeout: 1) }.to raise_error(EOFError)
      ensure
        closer.join
      end

      # Without a controlling terminal crossterm can't run: RatatuiRuby's test terminal.
      it "polls inside crossterm when there is no tty" do
        allow(IO).to receive(:for_fd).and_call_original
        allow(IO).to receive(:for_fd).with(0, autoclose: false).and_return(idle.first)
        allow(File).to receive(:open).and_call_original
        allow(File).to receive(:open).with("/dev/tty").and_raise(Errno::ENXIO)
        expect(RatatuiRuby).to receive(:poll_event).with(timeout: 0.05).and_return(j)

        expect(described_class.new.read_event.key).to eq(:j)
      end

      context "on a real PTY" do
        before { require "pty" }

        it "raises EOFError once the terminal closed (the byte count fails with EIO)" do
          master, slave = PTY.open
          master.close
          expect(RatatuiRuby).not_to receive(:poll_event)

          expect { on_tty(described_class.new, slave).read_event }.to raise_error(EOFError)
        ensure
          slave&.close
        end

        # ICH-632: the flag belongs to the open file, which the app shares with the
        # shell and with the programs it starts.
        [false, true].each do |flag|
          it "makes the tty nonblocking only while crossterm reads it, also when the read fails (#{flag} before)" do
            require "io/nonblock"
            master, slave = PTY.open
            slave.raw! # as crossterm holds it
            slave.nonblock = flag
            master.write("j")
            during = []
            allow(RatatuiRuby).to receive(:poll_event) do
              during << slave.nonblock?
              (during.size == 1) ? j : raise("read failed")
            end
            backend = on_tty(described_class.new, slave)

            expect(backend.read_event.key).to eq(:j)
            expect(slave.nonblock?).to be flag
            expect { backend.read_event }.to raise_error("read failed")
            expect(slave.nonblock?).to be flag
            expect(during).to eq([true, true])
          ensure
            [master, slave].each { it&.close }
          end
        end

        # The traps of SIGTSTP and SIGCONT can run inside the read: with a busy thread
        # the main one waits up to some 100 ms there for its turn to put the flag back.
        context "when a SIGTSTP or a SIGCONT comes" do
          let(:pty) { PTY.open }
          let(:slave) { pty.last }
          let(:backend) { on_tty(described_class.new, slave) }
          let(:runtime) { Charming::Runtime.new(Charming::Application.new, backend: backend, renderer: Ratacharm::Renderer.new) }
          let(:signals) { [] }

          before do
            require "io/nonblock"
            slave.raw! # as crossterm holds it
            allow(backend).to receive(:size).and_return([20, 4])
            allow(Process).to receive(:kill) do |signal, pid|
              signals << [signal, pid, slave.nonblock?]
              # The trap runs before kill returns.
              runtime.send(:suspend) if signal == "TSTP"
              runtime.send(:resume) if signal == "CONT"
            end
          end

          after { pty.each(&:close) }

          it "suspends the app after the read, with the shell's tty blocking" do
            pty.first.write("j")
            allow(RatatuiRuby).to receive(:poll_event) do
              runtime.send(:suspend) # what the TSTP trap runs
              expect(signals).to be_empty
              j
            end

            expect(backend.read_event).to be_nil # the key waits for the resume
            expect(signals).to eq([["TSTP", Process.pid, false], ["STOP", Process.pid, false]])
          end

          # On SIGCONT the app can read before the trap that takes the terminal back:
          # the tty still has the shell's echo.
          it "reads without blocking before the resume takes the terminal back" do
            pty.first.write("j")
            during = []
            allow(RatatuiRuby).to receive(:poll_event) do |timeout:|
              during << [timeout, slave.nonblock?]
              j
            end
            backend.read_event
            slave.cooked!
            backend.read_event

            expect(during).to eq([[0.0, true], [0.0, true]])
          end

          # init_terminal's writes fail with EAGAIN on a nonblocking tty that takes no
          # output (a slow connection, ctrl+s), and the app quits.
          it "resumes the app after the read, with the tty blocking" do
            pty.first.write("j")
            starts = []
            allow(RatatuiRuby).to receive(:init_terminal) { starts << slave.nonblock? }
            backend.enable_mouse_tracking(motion: :all) # no escape on rspec's stdout
            allow(RatatuiRuby).to receive(:poll_event) do
              runtime.send(:resume) # what the CONT trap runs
              expect(starts).to be_empty
              j
            end

            backend.read_event
            expect(starts).to eq([false])
            expect(signals).to eq([["CONT", Process.pid, false]])
          end

          # As the kernel does: the last of the two wins.
          {%i[suspend resume] => "CONT", %i[resume suspend] => "TSTP"}.each do |traps, signal|
            it "sends only #{signal} again after a #{traps.join(" and a ")} in one read" do
              pty.first.write("j")
              allow(RatatuiRuby).to receive(:init_terminal)
              backend.enable_mouse_tracking(motion: :all) # no escape on rspec's stdout
              allow(RatatuiRuby).to receive(:poll_event) do
                traps.each { runtime.send(it) }
                j
              end

              backend.read_event
              expect(signals.map(&:first) - ["STOP"]).to eq([signal])
            end
          end

          it "suspends the app after a read that fails too, and only once" do
            pty.first.write("j")
            failed = false
            allow(RatatuiRuby).to receive(:poll_event) do
              next j if failed

              failed = true
              runtime.send(:suspend)
              raise "read failed"
            end

            expect { backend.read_event }.to raise_error("read failed")
            backend.read_event
            expect(signals).to eq([["TSTP", Process.pid, false], ["STOP", Process.pid, false]])
          end
        end

        # ICH-589: crossterm queues its own SIGWINCH and, when a key comes next, the
        # same wait reports both: it returns the resize, leaves the key unread, and
        # (mio is edge-triggered) never sees the tty ready again until more bytes
        # come. The idle backend lets crossterm take its resize while no key waits.
        context "when the idle tty saw a resize" do
          let(:pty) { PTY.open }
          let(:crossterm_resize) { RatatuiRuby::Event::Resize.new(width: 100, height: 30) }
          let(:resized) { Charming::Events::ResizeEvent.new(width: 100, height: 30) }
          let(:backend) do
            master, slave = pty
            slave.raw! # as crossterm holds it
            master.winsize = [24, 80]
            on_tty(described_class.new, slave)
          end

          before do
            allow(RatatuiRuby).to receive(:resize_terminal)
            terminal_size(100, 30)
          end

          after { pty.each(&:close) }

          def resize_while_idle
            expect(backend.read_event(timeout: 0)).to be_nil
            pty.first.winsize = [30, 100]
          end

          it "lets crossterm take its own resize at once, and reports the resize once" do
            allow(RatatuiRuby).to receive(:poll_event).with(timeout: 0.0).and_return(crossterm_resize, none)
            resize_while_idle

            expect(backend.read_event(timeout: 0)).to eq(resized)
            expect(backend.read_event(timeout: 0)).to be_nil # crossterm's leftovers: none
            expect(RatatuiRuby).to have_received(:poll_event).twice
          end

          # The kernel sends SIGWINCH when any field of the winsize changes, the
          # pixel size too: crossterm queues that resize as well.
          it "lets crossterm take a resize that changes only the pixel size" do
            allow(RatatuiRuby).to receive(:poll_event).with(timeout: 0.0).and_return(crossterm_resize, none)
            expect(backend.read_event(timeout: 0)).to be_nil
            pty.first.winsize = [24, 80, 800, 600]

            expect(backend.read_event(timeout: 0)).to eq(resized)
          end

          it "reports the resize when crossterm has nothing yet" do
            allow(RatatuiRuby).to receive(:poll_event).with(timeout: 0.0).and_return(none)
            resize_while_idle

            expect(backend.read_event(timeout: 0)).to eq(resized)
            expect(backend.read_event(timeout: 0)).to be_nil
            expect(RatatuiRuby).to have_received(:poll_event).once
          end

          # The size to compare with came from the first idle wait: a key before it,
          # then a resize, and that wait took the new size as the old one.
          it "sees a resize that comes before the first idle wait" do
            allow(RatatuiRuby).to receive(:poll_event).with(timeout: 0.0).and_return(j, none, crossterm_resize, none)
            backend.size # Runtime#initialize, at 80x24
            pty.first.write("j")

            expect(backend.read_event(timeout: 0).key).to eq(:j)
            pty.last.read_nonblock(1) # crossterm read the key
            expect(backend.read_event(timeout: 0)).to be_nil
            pty.first.winsize = [30, 100]
            expect(backend.read_event(timeout: 0)).to eq(resized)
          end

          # ICH-583: a first action that took long left the app at the old size.
          it "sees a resize that comes after the Runtime read the size, before the first read" do
            allow(RatatuiRuby).to receive(:poll_event).with(timeout: 0.0).and_return(crossterm_resize, none)
            backend.size
            pty.first.winsize = [30, 100]

            expect(backend.read_event(timeout: 0)).to eq(resized)
            expect(backend.read_event(timeout: 0)).to be_nil
          end

          # No signal here, as once the app has set its own trap: the app handled
          # the key, or a click, at the old size.
          it "reports the resize, then a key that waits on the tty" do
            allow(RatatuiRuby).to receive(:poll_event).with(timeout: 0.0).and_return(j, none)
            resize_while_idle
            pty.first.write("j")

            expect(backend.read_event(timeout: 0)).to eq(resized)
            expect(backend.read_event(timeout: 0).key).to eq(:j)
          end

          it "reports the resize, then a key crossterm read meanwhile" do
            allow(RatatuiRuby).to receive(:poll_event).with(timeout: 0.0).and_return(j, none)
            resize_while_idle

            expect(backend.read_event(timeout: 0)).to eq(resized)
            expect(backend.read_event(timeout: 0).key).to eq(:j)
          end
        end

        # crossterm reads the tty only in raw mode: a tty with echo on is the
        # shell's, under RatatuiRuby's test terminal.
        it "waits on the tty only while crossterm holds it in raw mode" do
          master, slave = PTY.open
          backend = on_tty(described_class.new, slave)
          expect(RatatuiRuby).to receive(:poll_event).with(timeout: 0.05).once.and_return(j)

          expect(backend.read_event.key).to eq(:j)
          slave.raw!
          expect(backend.read_event).to be_nil
        ensure
          [master, slave].each { it&.close }
        end
      end
    end
  end

  # ICH-799: a resize there and back leaves the size as it was, so only the signal
  # tells the backend. Runtime calls both methods, around the event loop.
  describe "SIGWINCH", skip: Gem.win_platform? && "Windows has no SIGWINCH" do
    let(:pty) { PTY.open }
    let(:resized) { Charming::Events::ResizeEvent.new(width: 80, height: 24) }
    let(:backend) do
      pty.last.raw! # as crossterm holds it
      on_tty(described_class.new, pty.last)
    end

    around do |example|
      require "pty"
      before = Signal.trap("WINCH", "DEFAULT")
      example.run
    ensure
      Signal.trap("WINCH", before || "DEFAULT")
    end

    before do
      allow(RatatuiRuby).to receive(:poll_event).and_return(none)
      terminal_size(80, 24)
    end

    after { pty.each { it.close unless it.closed? } }

    def winch = Process.kill("WINCH", Process.pid)

    it "reports a resize that leaves the size as it was, once" do
      backend.size
      backend.install_resize_handler
      winch

      expect(backend.input_pending?).to be true
      expect(backend.read_event(timeout: 0)).to eq(resized)
      expect(backend.read_event(timeout: 0)).to be_nil
    end

    it "reports a resize to a new size once, though the signal and the size both tell of it" do
      backend.size
      backend.install_resize_handler
      pty.first.winsize = [30, 100]
      winch

      expect(Array.new(3) { backend.read_event(timeout: 0) }).to eq([resized, nil, nil])
    end

    # The app would handle a click at the old size, and crossterm, given both in
    # one read, would leave the key on the tty (ICH-589).
    it "reports the resize before a key that comes in the same wait" do
      backend.install_resize_handler
      allow(RatatuiRuby).to receive(:poll_event).and_return(j, none)
      allow(pty.last).to receive(:wait_readable).and_call_original
      expect(pty.last).to receive(:wait_readable).with(0.05).once do
        pty.first.write("j")
        winch
        pty.last
      end

      expect(backend.read_event).to eq(resized)
      expect(backend.read_event(timeout: 0).key).to eq(:j)
    end

    # During a slow screen_entered nothing listens to the signal yet.
    it "reports a resize from before the app started, then a key typed after it" do
      allow(RatatuiRuby).to receive(:poll_event).and_return(j, none)
      backend.size
      pty.first.winsize = [30, 100]
      pty.first.write("j")
      backend.install_resize_handler

      expect(backend.read_event(timeout: 0)).to eq(resized)
      expect(backend.read_event(timeout: 0).key).to eq(:j)
    end

    # Without the signal, as once the app has set its own trap.
    it "reports a resize, then the key kept since the start" do
      allow(RatatuiRuby).to receive(:poll_event).and_return(j, none)
      backend.size
      pty.first.write("j")
      backend.install_resize_handler
      Signal.trap("WINCH", "IGNORE")
      pty.first.winsize = [30, 100]

      expect(backend.read_event(timeout: 0)).to eq(resized)
      expect(backend.read_event(timeout: 0).key).to eq(:j)
    end

    it "reports a second resize, then the key kept behind the first one" do
      allow(RatatuiRuby).to receive(:poll_event).and_return(j, none)
      backend.size
      pty.first.write("j")
      2.times do |time|
        pty.first.winsize = [30 + time, 100]
        expect(backend.read_event(timeout: 0)).to eq(resized)
      end

      expect(backend.read_event(timeout: 0).key).to eq(:j)
    end

    # On SIGCONT the app can run before the trap that takes the terminal back, and
    # RatatuiRuby has no size to give without one: the app closed.
    ["with the signal", "that sends no signal"].each do |name|
      it "waits for the resume to report a resize #{name} while the app is suspended" do
        active = true
        allow(RatatuiRuby).to receive(:terminal_active?) { active }
        allow(RatatuiRuby).to receive(:restore_terminal) { active = false }
        allow(RatatuiRuby).to receive(:init_terminal) { active = true }
        allow(RatatuiRuby).to receive(:get_terminal_size) do
          raise RatatuiRuby::Error::Terminal, "Terminal is not initialized" unless active

          RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 80, height: 24)
        end
        backend.enable_mouse_tracking(motion: :all) # no escape on rspec's stdout
        backend.size
        backend.install_resize_handler
        backend.suspend
        pty.first.winsize = [30, 100]
        winch if name == "with the signal"
        resumer = Thread.new { sleep(0.01) && backend.resume }

        expect(Timeout.timeout(2) { backend.read_event(timeout: 0) }).to eq(resized)
        expect(active).to be true
      ensure
        resumer&.join
      end
    end

    # Runtime sees SIGTERM only between two reads.
    it "goes back to the event loop when no resume comes" do
      allow(RatatuiRuby).to receive(:terminal_active?).and_return(false)
      backend.install_resize_handler
      backend.suspend
      winch

      expect(Timeout.timeout(2) { backend.read_event(timeout: 0) }).to be_nil
    end

    it "keeps a signal that comes while it compares the sizes" do
      backend.size
      backend.install_resize_handler
      allow(pty.last).to receive(:ioctl).and_wrap_original do |ioctl, *args|
        winch
        ioctl.call(*args)
      end

      expect(backend.read_event(timeout: 0)).to eq(resized)
    end

    # crossterm sets its own handler in its first poll_event.
    it "still gets the signal once crossterm has started" do
      start = ->(**) { Signal.trap("WINCH", "IGNORE") && none }
      allow(RatatuiRuby).to receive(:poll_event).and_invoke(start, ->(**) { none })
      backend.install_resize_handler
      pty.first.write("j")
      backend.read_event(timeout: 0)
      winch

      expect(backend.read_event(timeout: 0)).to eq(resized)
    end

    it "keeps a key typed before the app started" do
      allow(RatatuiRuby).to receive(:poll_event).and_return(j, none)
      pty.first.write("j")
      backend.install_resize_handler

      expect(backend.read_event(timeout: 0).key).to eq(:j)
    end

    it "calls the handler the app had, with the signal's number, and puts it back" do
      calls = []
      Signal.trap("WINCH") { calls << it }
      backend.install_resize_handler
      winch
      expect(calls).to eq([Signal.list["WINCH"]])
      expect(backend.read_event(timeout: 0)).to eq(resized)

      backend.restore_resize_handler
      winch
      expect(calls.size).to eq(2)
      expect(backend.read_event(timeout: 0)).to be_nil
    end

    it "puts the handler of before back only once" do
      calls = []
      backend.install_resize_handler
      backend.restore_resize_handler
      Signal.trap("WINCH") { calls << it }
      backend.restore_resize_handler
      winch

      expect(calls.size).to eq(1)
    end

    # Signal.trap answers nil for a handler Ruby did not set, such as crossterm's.
    it "stops listening on restore when Ruby does not know the handler of before" do
      allow(Signal).to receive(:trap).and_wrap_original do |trap, *args, &block|
        trap.call(*args, &block)
        nil
      end
      backend.install_resize_handler
      backend.restore_resize_handler
      winch

      expect(backend.read_event(timeout: 0)).to be_nil
    end

    context "where crossterm does not read a tty" do
      before { allow(Signal).to receive(:trap).and_call_original }

      def expect_no_trap(backend)
        backend.install_resize_handler
        backend.restore_resize_handler

        expect(Signal).not_to have_received(:trap)
        expect(RatatuiRuby).not_to have_received(:poll_event)
      end

      it "leaves the signal alone without a tty, or on one with echo on (the shell's)" do
        expect_no_trap(on_tty(described_class.new, nil))
        expect_no_trap(on_tty(described_class.new, pty.last))
      end

      it "leaves the signal alone on Windows" do
        allow(Gem).to receive(:win_platform?).and_return(true)
        expect_no_trap(backend)
      end

      it "leaves the signal alone on a closed terminal, for the first read to report" do
        backend
        pty.first.close

        expect_no_trap(backend)
        expect { backend.read_event }.to raise_error(EOFError)
      end

      # Runtime#run calls it before the ensure that saves the session: a hangup in
      # that instant, a /dev/tty out of reach, an I/O error in crossterm.
      [EOFError, Errno::EACCES, RuntimeError].each do |error|
        it "leaves the signal alone, and a #{error} for the first read to report" do
          allow(backend).to receive(:hung_up?).and_return(false)
          allow(backend).to receive(:poll_now).and_raise(error)

          expect_no_trap(backend)
          pty.first.write("j")
          expect { backend.read_event }.to raise_error(error)
        end
      end
    end
  end

  describe "terminal lifecycle" do
    it "reads the size as [width, height] from the live terminal, with or without a tty" do
      terminal_size(100, 40)
      expect(backend.size).to eq([100, 40])
      expect(on_tty(described_class.new, nil).size).to eq([100, 40])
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
      expect { runtime.send(:resume) }.to output("\e[?1003l\e[?1002h").to_stdout

      expect(backend.read_event).to eq(Charming::Events::ResizeEvent.new(width: 20, height: 4))
    end

    it "touches neither the tty nor the session when the terminal already runs" do
      RatatuiRuby.init_test_terminal(10, 2)
      expect(backend).not_to receive(:tty)
      expect(RatatuiRuby).not_to receive(:init_terminal)

      backend.enter_alt_screen

      expect(RatatuiRuby.terminal_active?).to be true
    ensure
      RatatuiRuby.restore_terminal
    end

    # ICH-373: init_terminal turns raw mode on and marks the session active before
    # its first write. When the write fails (stdout on /dev/full, a closed pipe),
    # the shell stayed raw, without echo, and restore_terminal had nothing to undo.
    context "when init_terminal fails halfway", skip: Gem.win_platform? && "needs a POSIX PTY" do
      include TtyModes

      let(:failure) { RatatuiRuby::Error::Terminal.new("No space left on device (os error 28)") }

      before do
        require "pty"
        @master, @slave = PTY.open
      end

      after do
        [@master, @slave].each { it.close unless it.closed? }
        RatatuiRuby.restore_terminal if RatatuiRuby.terminal_active?
      end

      # Like RatatuiRuby's: the session active, raw mode on, then the write fails.
      def fail_init(error = failure)
        allow(RatatuiRuby).to receive(:init_terminal) do
          RatatuiRuby.init_test_terminal(10, 2)
          @slave.raw!
          raise error
        end
      end

      def raise_failure = raise_error { expect(it).to be(failure) }

      it "puts back the tty's own mode, ends the session, and raises init_terminal's error" do
        @slave.echo = false # the shell's own mode, not a default one
        modes = tty_modes(@slave)
        fail_init

        expect { on_tty(described_class.new, @slave).enter_alt_screen }.to raise_failure
        expect(tty_modes(@slave)).to eq(modes)
        expect(RatatuiRuby.terminal_active?).to be false
      end

      it "leaves raw mode and the session on when init_terminal succeeds" do
        allow(RatatuiRuby).to receive(:init_terminal) do
          RatatuiRuby.init_test_terminal(10, 2)
          @slave.raw!
        end

        on_tty(described_class.new, @slave).enter_alt_screen

        expect(tty_modes(@slave)).to eq(%w[-echo -icanon -isig])
        expect(RatatuiRuby.terminal_active?).to be true
      end

      # ICH-770: after a failed start crossterm takes raw mode as on, and the next
      # init_terminal of the process leaves the tty as it is.
      [true, false].each do |echo|
        it "puts the tty in raw mode when init_terminal did not, with the shell's echo #{echo ? "on" : "off"}" do
          @slave.echo = echo
          allow(RatatuiRuby).to receive(:init_terminal) { RatatuiRuby.init_test_terminal(10, 2) }

          on_tty(described_class.new, @slave).enter_alt_screen

          expect(tty_modes(@slave)).to eq(%w[-echo -icanon -isig])
        end
      end

      # crossterm keeps no such state there, and IO.console is the console of
      # whoever runs the specs.
      it "leaves raw mode to crossterm on Windows" do
        allow(Gem).to receive(:win_platform?).and_return(true)
        allow(IO).to receive(:console).and_return(@slave)
        modes = tty_modes(@slave)
        allow(RatatuiRuby).to receive(:init_terminal) { RatatuiRuby.init_test_terminal(10, 2) }

        on_tty(described_class.new, @slave).enter_alt_screen

        expect(tty_modes(@slave)).to eq(modes)
      end

      it "raises init_terminal's error when the mode cannot go back" do
        fail_init
        allow(@slave).to receive(:console_mode=).and_raise(Errno::EIO)

        expect { on_tty(described_class.new, @slave).enter_alt_screen }.to raise_failure
        expect(RatatuiRuby.terminal_active?).to be false
      end

      it "raises init_terminal's error, with the mode back, when ending the session fails" do
        modes = tty_modes(@slave)
        fail_init
        allow(RatatuiRuby).to receive(:restore_terminal).and_wrap_original do |restore|
          restore.call
          raise IOError, "closed stream"
        end

        expect { on_tty(described_class.new, @slave).enter_alt_screen }.to raise_failure
        expect(tty_modes(@slave)).to eq(modes)
      end

      # With stdin no tty crossterm opens /dev/tty itself, which a sandbox may
      # lack (ENOENT) or forbid (EACCES): no mode is saved, init_terminal still runs.
      [nil, Errno::ENOENT, Errno::EACCES].each do |tty|
        it "starts the terminal, or ends the session and raises its error, with #{tty.inspect} for a tty" do
          backend = described_class.new
          tty ? allow(backend).to(receive(:tty).and_raise(tty)) : allow(backend).to(receive(:tty).and_return(nil))
          allow(RatatuiRuby).to receive(:init_terminal) { RatatuiRuby.init_test_terminal(10, 2) }
          backend.enter_alt_screen
          expect(RatatuiRuby.terminal_active?).to be true
          RatatuiRuby.restore_terminal
          fail_init

          expect { backend.enter_alt_screen }.to raise_failure
          expect(RatatuiRuby.terminal_active?).to be false
        end
      end

      # SIGCONT's trap raises inside whatever the main thread runs. Runtime#process
      # rescues an error from an action and renders the ErrorScreen, which draws
      # nothing without a terminal: the app went on, cooked, and quit with 0. Every
      # read after a failed resume raises the error, outside Charming's rescues.
      it "fails SIGCONT's resume the same way, and every later read raises the error" do
        backend = on_tty(described_class.new, @slave)
        allow(backend).to receive(:size).and_return([20, 4])
        runtime = Charming::Runtime.new(Charming::Application.new, backend: backend, renderer: Ratacharm::Renderer.new)
        allow(Process).to receive(:kill)
        modes = tty_modes(@slave)
        fail_init

        runtime.send(:suspend)
        expect { runtime.send(:resume) }.to raise_failure
        expect(tty_modes(@slave)).to eq(modes)
        expect(RatatuiRuby.terminal_active?).to be false
        expect { backend.input_pending? }.to raise_failure
        expect { backend.read_event }.to raise_failure
      end

      # A read can answer without polling crossterm: a resize from an earlier
      # resume, not read yet, or a key input_pending? peeked.
      {resize: :notify_resize, key: :input_pending?}.each do |pending, setup|
        it "raises a failed resume's error before a pending #{pending}" do
          backend = on_tty(described_class.new, @slave)
          allow(RatatuiRuby).to receive(:poll_event).and_return(RatatuiRuby::Event::Key.new(code: "j", modifiers: []))
          backend.public_send(setup)
          fail_init

          expect { backend.resume }.to raise_failure
          expect { backend.input_pending? }.to raise_failure
          expect { backend.read_event }.to raise_failure
        end
      end

      # Every runtime ends in leave_alt_screen (Runtime#restore_terminal): an app
      # that rescues the error and quits before another read still fails with it.
      it "raises a failed resume's error when the runtime ends without another read" do
        backend = on_tty(described_class.new, @slave)
        fail_init

        expect { backend.resume }.to raise_failure
        expect { backend.leave_alt_screen }.to raise_failure
      end

      it "ends a session a later SIGCONT started before it raises the failed resume's error" do
        backend = on_tty(described_class.new, @slave)
        backend.enable_mouse_tracking(motion: :all) # no escape on rspec's stdout
        fail_init
        expect { backend.resume }.to raise_failure
        allow(RatatuiRuby).to receive(:init_terminal) { RatatuiRuby.init_test_terminal(10, 2) }
        backend.resume

        expect { backend.leave_alt_screen }.to raise_failure
        expect(RatatuiRuby.terminal_active?).to be false
      end

      # crossterm puts CONIN$ in raw mode on Windows, whatever fd 0 is: with stdin
      # redirected there is no tty to save, but the console still needs its mode.
      it "puts back the console's own mode on Windows, where stdin may be no tty" do
        allow(Gem).to receive(:win_platform?).and_return(true)
        allow(IO).to receive(:console).and_return(@slave)
        backend = described_class.new
        allow(backend).to receive(:tty).and_raise(Errno::ENOENT)
        @slave.echo = false
        modes = tty_modes(@slave)
        fail_init

        expect { backend.enter_alt_screen }.to raise_failure
        expect(tty_modes(@slave)).to eq(modes)
        expect(RatatuiRuby.terminal_active?).to be false
      end

      it "starts the terminal on Windows with no console, and raises its error" do
        allow(Gem).to receive(:win_platform?).and_return(true)
        allow(IO).to receive(:console).and_return(nil)
        backend = described_class.new
        expect(backend).not_to receive(:tty)
        fail_init

        expect { backend.enter_alt_screen }.to raise_failure
        expect(RatatuiRuby.terminal_active?).to be false
      end
    end

    it "writes out-of-band escapes raw to stdout" do
      expect { backend.write_escape(Struct.new(:payload).new("\e]0;title\a")) }
        .to output("\e]0;title\a").to_stdout
    end
  end
end
