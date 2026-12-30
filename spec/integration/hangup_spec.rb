# frozen_string_literal: true

require "spec_helper"
require "etc"
require "json"
require "pty"
require "shellwords"
require "tmpdir"

module HangupSpec
  ROOT = File.expand_path("../..", __dir__)
  # The lib directory rspec loaded, so bin/mutate's copy is what the child runs.
  LIB = File.dirname($LOADED_FEATURES.find { it.end_with?("/ratacharm.rb") })

  # Counts presses in a persisted session; the third press shows a marker that
  # ratatui's diff writes in one run, so the spec knows every key was handled.
  PERSIST_APP = <<~RUBY
    require "ratacharm"

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      key "space", :count
      key "s", :nap
      key "x", :explode

      def show
        text = (session[:presses] == 3) ? "HANGUP-NOW" : "presses=\#{session[:presses].to_i}"
        draw(->(frame) { frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: text), frame.area) })
      end

      def count
        session[:presses] = session[:presses].to_i + 1
        show
      end

      def nap
        sleep(0.6)
        show
      end

      def explode = raise("kaboom")
    end

    class PersistApp < Charming::Application
      persist_session to: ENV.fetch("SESSION_PATH")
      routes { root "home#show" }
    end

    Ratacharm.run(PersistApp.new)
  RUBY

  # Shows the number of the run and the size the app knows, and quits into a
  # second run of the same process. SLOW names a method that takes long.
  SIZE_APP = <<~RUBY
    require "ratacharm"

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      key "t", :nap_in_timer
      key "r", :nap_after_task
      key "k", :tell_size
      timer :nap, every: 0.05, action: :nap, autostart: false
      on_task :nap, action: :nap

      def screen_entered
        take_long if ENV["SLOW"] == "screen_entered"
      end

      def show
        take_long if ENV["SLOW"] == "show"
        text = "run\#{$run}:\#{screen.width}x\#{screen.height}"
        draw(->(frame) { frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: text), frame.area) })
      end

      # Both draw: an action that renders nothing blanks the screen, and the nap's
      # frame would then write the text again without any resize.
      def nap_in_timer
        start_timer(:nap)
        show
      end

      def nap_after_task
        run_task(:nap) { nil }
        show
      end

      def nap
        stop_timer(:nap)
        take_long
        show
      end

      def tell_size
        title("key:\#{screen.width}x\#{screen.height}")
        show
      end

      private

      def take_long
        title("napping")
        sleep(0.6)
      end

      # The title tells the spec what the app does.
      def title(text)
        $stdout.write("\\e]2;\#{text}\\a")
        $stdout.flush
      end
    end

    class SizeApp < Charming::Application
      routes { root "home#show" }
    end

    1.upto(2) do |run|
      $run = run
      Ratacharm.run(SizeApp.new)
    end
  RUBY

  # Tells in the title of each tick of its timer and of each key it counts, shows
  # its size, and saves the count.
  TICK_APP = <<~RUBY
    require "ratacharm"

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      key "space", :count
      key "up", :count
      timer :tick, every: 0.1, action: :tick

      def show
        text = "\#{screen.width}x\#{screen.height}"
        draw(->(frame) { frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: text), frame.area) })
      end

      def tick
        title("tick")
        show
      end

      def count
        session[:keys] = session[:keys].to_i + 1
        title("keys=\#{session[:keys]}")
        show
      end

      private

      def title(text)
        $stdout.write("\\e]2;\#{text}\\a")
        $stdout.flush
      end
    end

    class TickApp < Charming::Application
      persist_session to: ENV.fetch("SESSION_PATH")
      routes { root "home#show" }
    end

    Ratacharm.run(TickApp.new)
  RUBY

  # A Ruby script on its own PTY at 80x24. The child leads the session, so
  # closing the master hangs up its controlling terminal like closing a window.
  class PtyApp
    attr_reader :output

    def initialize(script, env: {}, wrapper: false, stdin: nil)
      command = Shellwords.join([RbConfig.ruby, "-I", LIB, script])
      command += " < #{Shellwords.escape(stdin)}" if stdin
      # A non-interactive sh takes the kernel's SIGHUP and dies without passing it
      # on: the app learns of the hangup only from its tty.
      command = wrapper ? "#{command}; :" : "exec #{command}"
      @reader, @writer, @pid = PTY.spawn(env, "stty rows 24 cols 80 && #{command}")
      @output = +""
    end

    def wait_for(text, seconds: 10)
      deadline = now + seconds
      drain until @output.include?(text) || now > deadline
      @output.include?(text)
    end

    def write(text) = @writer.write(text)

    def signal(name) = Process.kill(name, @pid)

    # Like dragging the window: the kernel sends SIGWINCH to the app. Rows and
    # columns, optionally with the pixel width and height.
    def resize(*winsize) = (@reader.winsize = winsize)

    # True when the app has stopped (SIGSTOP) within *seconds*.
    def stopped_within?(seconds)
      deadline = now + seconds
      until Process.waitpid(@pid, Process::WNOHANG | Process::WUNTRACED)
        return false if now > deadline

        drain
      end
      Process.last_status.stopped?
    end

    # CPU time the app has used so far (Linux /proc).
    def cpu_seconds
      fields = File.read("/proc/#{@pid}/stat").split(") ").last.split
      fields.values_at(11, 12).sum(&:to_i) / Etc.sysconf(Etc::SC_CLK_TCK).to_f
    end

    def hang_up
      [@reader, @writer].each(&:close)
    end

    # True when every process of the app's group has exited within *seconds*.
    def gone_within?(seconds)
      deadline = now + seconds
      loop do
        reap
        Process.kill(0, -@pid)
        return false if now > deadline

        @reader.closed? ? sleep(0.05) : drain
      end
    rescue Errno::ESRCH
      nil while !@reader.closed? && drain # the last frame and the terminal restore
      true
    end

    def kill
      Process.kill(:KILL, -@pid)
    rescue Errno::ESRCH
      nil
    ensure
      reap
      hang_up unless @reader.closed?
    end

    private

    # Reads what the app wrote within 50ms; false when nothing came.
    def drain
      return false unless @reader.wait_readable(0.05)

      @output << @reader.read_nonblock(65_536)
    rescue IO::WaitReadable
      false
    rescue EOFError, Errno::EIO # every slave fd is closed
      sleep(0.05)
      false
    end

    # A zombie leader still counts as a member of its process group.
    def reap
      Process.waitpid(@pid, Process::WNOHANG)
    rescue Errno::ECHILD
      nil
    end

    def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end
end

# ENV-1: crossterm spun forever, without the GVL, on a hung-up tty: the app
# stayed at 100% CPU, deaf to every signal but SIGKILL, and never saved its
# session. A closed terminal must stop the app the way Charming's TTY does.
RSpec.describe "terminal hangup", skip: Gem.win_platform? && "needs a POSIX PTY" do
  let(:hello) { File.join(HangupSpec::ROOT, "examples/hello/app.rb") }

  def with_app(script, **options)
    app = HangupSpec::PtyApp.new(script, **options)
    yield app
  ensure
    app&.kill
  end

  # *keyboard*: where the presses are typed, the app's terminal by default.
  def with_persist_app(keyboard: nil, **options)
    Dir.mktmpdir do |dir|
      script = File.join(dir, "app.rb")
      File.write(script, HangupSpec::PERSIST_APP)
      session = File.join(dir, "session.json")
      with_app(script, env: {"SESSION_PATH" => session}, **options) do |app|
        expect(app.wait_for("presses=0")).to be(true), "no first frame:\n#{app.output.inspect}"
        (keyboard || app).write("   ")
        expect(app.wait_for("HANGUP-NOW")).to be(true), "the presses never landed:\n#{app.output.inspect}"
        yield app, session
      end
    end
  end

  # *slow*: the method of SIZE_APP that takes long at the start.
  def with_size_app(slow: nil)
    Dir.mktmpdir do |dir|
      script = File.join(dir, "app.rb")
      File.write(script, HangupSpec::SIZE_APP)
      with_app(script, env: {"SLOW" => slow}) do |app|
        yield app
      end
    end
  end

  def with_tick_app
    Dir.mktmpdir do |dir|
      script = File.join(dir, "app.rb")
      File.write(script, HangupSpec::TICK_APP)
      session = File.join(dir, "session.json")
      with_app(script, env: {"SESSION_PATH" => session}) do |app|
        expect(app.wait_for("tick")).to be(true), "the timer never ran:\n#{app.output.inspect}"
        yield app, session
      end
    end
  end

  # Runs the block once the app is inside its slow action.
  def while_napping(app)
    expect(app.wait_for("napping")).to be(true), "the slow action never ran:\n#{app.output.inspect}"
    yield
    app.output.clear
  end

  def resize_there_and_back(app)
    app.resize(20, 60)
    sleep(0.1)
    app.resize(24, 80)
  end

  it "stops the app when its terminal closes" do
    with_app(hello) do |app|
      expect(app.wait_for("Ratacharm")).to be(true), "no first frame:\n#{app.output.inspect}"
      app.hang_up

      expect(app.gone_within?(2)).to be true
    end
  end

  it "stops the app when its terminal closes and nobody sends it SIGHUP" do
    with_app(hello, wrapper: true) do |app|
      expect(app.wait_for("Ratacharm")).to be(true), "no first frame:\n#{app.output.inspect}"
      app.hang_up

      expect(app.gone_within?(2)).to be true
    end
  end

  # crossterm reads 1 KB at a time and the rest only once more bytes come: a
  # backlog (a paste, mouse moves while the app is busy) must not spin.
  it "idles with more input than crossterm reads at once, and still stops when the terminal closes" do
    skip "needs /proc" unless File.exist?("/proc/self/stat")
    with_app(hello) do |app|
      expect(app.wait_for("Ratacharm")).to be(true), "no first frame:\n#{app.output.inspect}"
      app.write("j" * 1500)
      sleep(0.3)
      used = app.cpu_seconds
      sleep(1)

      expect(app.cpu_seconds - used).to be < 0.3
      app.hang_up
      expect(app.gone_within?(2)).to be true
    end
  end

  # ICH-589: after the first key crossterm queues its own SIGWINCH; the next key
  # came in the same wait, crossterm returned only the resize and never read the
  # key, so the app stayed open until another byte came.
  it "reads a key after an idle wait without a resize" do
    with_persist_app do |app|
      sleep(0.3)
      app.write("\x03") # unbound ctrl+c quits

      expect(app.gone_within?(2)).to be(true), "the key never landed:\n#{app.output.inspect}"
    end
  end

  # A window that keeps its cells and changes its pixel size sends SIGWINCH too.
  [[30, 100], [24, 80, 800, 600]].each do |winsize|
    it "reads the first key after a resize the idle app saw (#{winsize.join("x")})" do
      with_persist_app do |app|
        app.resize(*winsize)
        sleep(0.3) # the idle wait sees the new size
        app.write("\x03") # unbound ctrl+c quits

        expect(app.gone_within?(2)).to be(true), "the key after the resize never landed:\n#{app.output.inspect}"
      end
    end
  end

  # ICH-376: ratatui found no cell changed and wrote nothing, so what another
  # program had written on the screen stayed. The text does not change here: it
  # comes again only with a frame that writes every cell.
  it "writes the whole screen again after a resize there and back while an action runs" do
    with_persist_app do |app|
      app.write("s")
      sleep(0.2) # inside the action
      app.resize(20, 60)
      sleep(0.1)
      app.resize(24, 80)
      app.output.clear

      expect(app.wait_for("HANGUP-NOW", seconds: 3)).to be(true), "no full repaint:\n#{app.output.inspect}"
    end
  end

  # ICH-799: with no key to read the app never asked crossterm, which alone knew
  # of the resize, and the size was the old one again. crossterm sets its SIGWINCH
  # handler once per process, in the first run: the second one must see it too.
  {"a timer" => "t", "a task" => "r"}.each do |name, key|
    it "writes the whole screen again after a resize there and back while the action of #{name} runs, and reads the next key, in two runs" do
      with_size_app do |app|
        1.upto(2) do |run|
          expect(app.wait_for("run#{run}:80x24")).to be(true), "no run #{run}:\n#{app.output.inspect}"
          app.write(key)
          while_napping(app) { resize_there_and_back(app) }

          expect(app.wait_for("run#{run}:80x24", seconds: 3)).to be(true), "no full repaint:\n#{app.output.inspect}"
          app.write("\x03") # unbound ctrl+c quits
        end

        expect(app.gone_within?(2)).to be(true), "the key after the resize never landed:\n#{app.output.inspect}"
      end
    end

    it "reads a key pressed after a resize while the action of #{name} runs" do
      with_size_app do |app|
        expect(app.wait_for("run1:80x24")).to be(true), "no first frame:\n#{app.output.inspect}"
        app.write(key)
        while_napping(app) do
          resize_there_and_back(app)
          app.write("\x03") # unbound ctrl+c quits
        end

        expect(app.wait_for("run2:", seconds: 3)).to be(true), "the key never landed:\n#{app.output.inspect}"
      end
    end
  end

  it "reads the first key after SIGSTOP, a resize there and back, and SIGCONT" do
    with_persist_app do |app|
      sleep(0.3)
      app.signal("STOP")
      expect(app.stopped_within?(10)).to be(true), "never stopped"
      resize_there_and_back(app)
      app.signal("CONT")
      sleep(0.3)
      app.write("\x03") # unbound ctrl+c quits

      expect(app.gone_within?(2)).to be(true), "the key never landed:\n#{app.output.inspect}"
    end
  end

  # ICH-583: the size to compare with came from the first wait for input, after
  # the resize: the app kept the size it started with until the next one.
  %w[screen_entered show].each do |slow|
    it "draws at the new size after a resize during a slow #{slow} at the start" do
      with_size_app(slow: slow) do |app|
        while_napping(app) { app.resize(30, 100) }

        expect(app.wait_for("run1:100x30", seconds: 3)).to be(true), "still at the old size:\n#{app.output.inspect}"
      end
    end

    it "handles a key pressed after a resize during a slow #{slow} at the new size" do
      with_size_app(slow: slow) do |app|
        while_napping(app) do
          app.resize(30, 100)
          app.write("k")
        end

        expect(app.wait_for("key:", seconds: 5)).to be(true), "the key never landed:\n#{app.output.inspect}"
        expect(app.output).to include("key:100x30")
      end
    end
  end

  # ratatui clears the screen itself here, with the background color another
  # program left on: the two blank frames look redundant and are not. On the test
  # terminal a resize comes before the draw, so only a real one shows a guard.
  it "writes both blank frames after a resize to a new size too" do
    with_persist_app do |app|
      app.output.clear
      app.resize(30, 100)

      expect(app.wait_for("HANGUP-NOW", seconds: 3)).to be(true), "no repaint:\n#{app.output.inspect}"
      expect(app.output.count(" ")).to be >= 2 * 30 * 100
    end
  end

  it "writes the whole screen again after SIGSTOP and SIGCONT" do
    with_persist_app do |app|
      app.signal("STOP")
      sleep(0.1)
      app.output.clear
      app.signal("CONT")

      expect(app.wait_for("HANGUP-NOW", seconds: 3)).to be(true), "no full repaint:\n#{app.output.inspect}"
    end
  end

  # ICH-807: the resume opens an empty alternate screen, and Charming's error
  # mode drops the resize that repaints any other screen. The panel is centered:
  # its message starts at another cell in a larger window.
  {"" => [24, 80, "\e[9;9H"], ", at the size the window took meanwhile" => [30, 100, "\e[12;19H"]}.each do |name, (rows, columns, cell)|
    it "shows the error screen again after SIGTSTP and SIGCONT, until a key#{name}" do
      with_persist_app do |app|
        app.write("x")
        expect(app.wait_for("continue")).to be(true), "no error screen:\n#{app.output.inspect}"
        app.signal("TSTP")
        expect(app.wait_for("\e[?1049l")).to be(true), "never suspended:\n#{app.output.inspect}"
        # The STOP comes after the terminal restore: a CONT between them is lost.
        expect(app.stopped_within?(10)).to be(true), "never stopped"
        app.resize(rows, columns)
        app.output.clear
        app.signal("CONT")

        expect(app.wait_for(cell, seconds: 3) && app.wait_for("kaboom")).to be(true), "no error screen after the resume:\n#{app.output.inspect}"
        expect(app.output).not_to include("HANGUP-NOW")
        app.write("z")
        expect(app.wait_for("HANGUP-NOW", seconds: 3)).to be(true), "the key never dismissed it:\n#{app.output.inspect}"
      end
    end
  end

  # ICH-632: crossterm read the start of the sequence, then blocked in a second
  # read() until the next byte: no timer, no resize, no signal. Alt+[ sends "\e[".
  {"Alt+[" => "\e[", "a mouse report cut short" => "\e[<0;"}.each do |name, bytes|
    it "goes on after #{name}: the timer ticks, a resize redraws, and SIGTERM saves the session" do
      with_tick_app do |app, session|
        app.write(" ")
        expect(app.wait_for("keys=1")).to be(true), "the key never landed:\n#{app.output.inspect}"
        app.write(bytes)
        sleep(0.2)
        app.output.clear

        expect(app.wait_for("tick", seconds: 3)).to be(true), "the timer stopped"
        app.resize(30, 100)
        expect(app.wait_for("100x30", seconds: 3)).to be(true), "no redraw after the resize:\n#{app.output.inspect}"
        app.signal("TERM")
        expect(app.gone_within?(2)).to be true
        expect(JSON.parse(File.read(session))).to eq("keys" => 1)
      end
    end
  end

  it "reads a sequence that comes in two pieces as one key" do
    with_tick_app do |app, session|
      app.write("\e[")
      app.output.clear
      expect(app.wait_for("tick", seconds: 3)).to be(true), "the timer stopped"
      app.write("A")
      expect(app.wait_for("keys=1", seconds: 3)).to be(true), "the key never landed:\n#{app.output.inspect}"
      app.write("\x03") # unbound ctrl+c quits

      expect(app.gone_within?(2)).to be true
      expect(JSON.parse(File.read(session))).to eq("keys" => 1)
    end
  end

  # The limit in the README: crossterm 0.29 keeps every key in the cut report.
  it "loses the keys after a mouse report cut short, until an M" do
    with_tick_app do |app|
      app.write("\e[<0;\x03")
      sleep(0.2)
      app.write("M ")
      expect(app.wait_for("keys=1", seconds: 3)).to be(true), "the key never landed:\n#{app.output.inspect}"
      app.write("\x03") # unbound ctrl+c quits

      expect(app.gone_within?(2)).to be true
    end
  end

  it "quits on ctrl+c after a whole mouse report" do
    with_tick_app do |app|
      app.write("\e[<0;99;99M\x03")

      expect(app.gone_within?(2)).to be true
    end
  end

  it "saves the session when the terminal closes" do
    with_persist_app do |app, session|
      app.hang_up

      expect(app.gone_within?(2)).to be true
      expect(JSON.parse(File.read(session))).to eq("presses" => 3)
    end
  end

  # crossterm reads /dev/tty when stdin is not a terminal: so must the wait.
  it "reads keys from /dev/tty when stdin is not a terminal, and stops when the terminal closes" do
    with_persist_app(stdin: File::NULL) do |app, session|
      app.hang_up

      expect(app.gone_within?(2)).to be true
      expect(JSON.parse(File.read(session))).to eq("presses" => 3)
    end
  end

  # No SIGHUP comes when a terminal other than the controlling one closes.
  it "reads keys from stdin when it is a terminal other than the controlling one, like crossterm, and stops when it closes" do
    keyboard, other = PTY.open
    with_persist_app(stdin: other.path, keyboard: keyboard) do |app, session|
      keyboard.close

      expect(app.gone_within?(2)).to be true
      expect(JSON.parse(File.read(session))).to eq("presses" => 3)
    end
  ensure
    [keyboard, other].each { it&.close }
  end

  %w[TERM HUP INT].each do |name|
    it "stops through Runtime#run's ensure on SIG#{name} while waiting for input" do
      with_persist_app do |app, session|
        app.signal(name)

        expect(app.gone_within?(2)).to be true
        expect(JSON.parse(File.read(session))).to eq("presses" => 3)
        expect(app.output).to include("\e[?1049l") # alt screen left: terminal restored
      end
    end
  end
end
