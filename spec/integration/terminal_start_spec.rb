# frozen_string_literal: true

require "spec_helper"
require_relative "../support/tty_modes"
require "pty"
require "tmpdir"

module TerminalStartSpec
  ROOT = File.expand_path("../..", __dir__)
  # The lib directory rspec loaded, so bin/mutate's copy is what the child runs.
  LIB = begin
    feature = $LOADED_FEATURES.find { it.end_with?("/ratacharm.rb") }
    raise "ratacharm.rb not loaded" unless feature

    File.dirname(feature)
  end

  # Pausing on "z" sends SIGTSTP from inside the action (Runtime#process), so
  # SIGCONT's resume runs under Charming's rescue of the action error. On "x"
  # the action rescues that error itself and quits, with no read after it.
  # "w" quits a while after the pause, with no read after it.
  # On "p" the main thread writes to stdout outside a render, and stays inside
  # that write until the spec reads; "o" does the same, then quits like "w".
  PAUSE_APP = <<~RUBY
    require "ratacharm"

    module PauseApp
      class HomeView < Ratacharm::View
        def draw(frame, area)
          frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "Ratacharm pause app"), area)
        end
      end

      class HomeController < Charming::Controller
        include Ratacharm::ControllerHelpers

        key "z", :pause
        key "x", :pause_or_quit
        key "w", :pause_and_quit
        key "p", :print_dots
        key "o", :print_dots_and_quit
        key "q", :quit

        def show
          draw HomeView.new
        end

        def pause
          Process.kill("TSTP", Process.pid)
          show
        end

        def pause_or_quit
          pause
        rescue RatatuiRuby::Error::Terminal
          quit
        end

        def pause_and_quit
          Process.kill("TSTP", Process.pid)
          sleep(0.3)
          quit
        end

        def print_dots
          $stdout.write("." * 100_000)
          show
        end

        def print_dots_and_quit
          $stdout.write("." * 100_000)
          sleep(0.3)
          quit
        end
      end

      class Application < Charming::Application
        routes { root "home#show" }
      end
    end

    Ratacharm.run(PauseApp::Application.new)
  RUBY

  # Runs examples/hello with stdout on /dev/full, then again on the real one.
  RETRY_APP = <<~RUBY
    out = $stdout.dup
    $stdout.reopen("/dev/full")
    begin
      load ENV.fetch("HELLO")
    rescue RatatuiRuby::Error::Terminal
      $stdout.reopen(out)
      Ratacharm.run(Hello::Application.new)
    end
  RUBY

  # A Ruby app on its own PTY at 80x24. stdout goes to *out* (a path, :close, or
  # a pipe's write end); stderr is saved to a file. The master is drained with
  # nonblocking reads so writes to the tty never block the app.
  class PtyApp
    attr_reader :pid, :slave, :error_path

    def initialize(script, dir:, out:)
      @master, @slave = PTY.open
      @slave.winsize = [24, 80]
      @error_path = File.join(dir, "stderr")
      @pid = Process.spawn(RbConfig.ruby, "-I", TerminalStartSpec::LIB, script,
        in: @slave, out: out, err: @error_path, pgroup: true)
    end

    def write(text) = @master.write(text)

    # Drops *text* when the tty's input is full: the app stopped reading.
    def write_nonblock(text) = @master.write_nonblock(text, exception: false)

    # Reads the pipe until *text* shows, or raises with what came so far.
    def wait_for(reader, text, seconds: 10)
      output = +""
      deadline = now + seconds
      until output.include?(text)
        remaining = deadline - now
        ready = remaining.positive? && IO.select([reader, @master], nil, nil, remaining)&.first
        raise EOFError unless ready # out of time, like the pipe closing

        drain_master if ready.include?(@master)
        output << reader.read_nonblock(65_536) if ready.include?(reader)
      end
    rescue EOFError
      raise "no #{text.inspect} in stdout: #{output.inspect}"
    end

    def wait_stopped(seconds: 10)
      deadline = now + seconds
      loop do
        drain_master
        _, status = Process.waitpid2(@pid, Process::WUNTRACED | Process::WNOHANG)
        return status if status
        raise "the app did not stop within #{seconds}s" if now > deadline

        sleep(0.02)
      end
    end

    def wait_exit(seconds: 15)
      deadline = now + seconds
      loop do
        drain_master
        _, status = Process.waitpid2(@pid, Process::WNOHANG)
        return status if status
        return nil if now > deadline

        sleep(0.02)
      end
    rescue Errno::ECHILD
      nil
    end

    def stderr = File.read(@error_path)

    def kill
      Process.kill(:KILL, -@pid)
    rescue Errno::ESRCH
      nil
    ensure
      reap
      [@master, @slave].each { it.close unless it.closed? }
    end

    private

    def drain_master
      loop do
        @master.read_nonblock(65_536)
      rescue IO::WaitReadable, EOFError, Errno::EIO
        break
      end
    end

    def reap
      Process.waitpid(@pid)
    rescue Errno::ECHILD
      nil
    end

    def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end
end

# ICH-373: RatatuiRuby.init_terminal turns raw mode on before its first write.
# When that write fails (stdout on /dev/full, a closed or dead pipe), the app
# exited with RatatuiRuby::Error::Terminal leaving the shell raw, without echo,
# icanon or isig; the same happened on SIGCONT when the stdout reader had died
# while the app was suspended.
RSpec.describe "terminal start on an unwritable stdout", skip: Gem.win_platform? && "needs a POSIX PTY" do
  include TtyModes

  let(:hello) { File.join(TerminalStartSpec::ROOT, "examples/hello/app.rb") }
  let(:shell_modes) { %w[echo icanon isig] }

  def with_app(script, dir:, out:)
    app = TerminalStartSpec::PtyApp.new(script, dir: dir, out: out)
    yield app
  ensure
    app&.kill
  end

  def with_stdout_pipe(script, dir)
    reader, writer = IO.pipe
    with_app(script, dir: dir, out: writer) do |app|
      writer.close
      yield app, reader
    end
  ensure
    reader&.close unless reader&.closed?
    writer&.close unless writer&.closed?
  end

  def expect_terminal_failure(app, message)
    status = app.wait_exit
    expect(status).to be_a(Process::Status), "the app did not exit: #{app.stderr}"
    expect(status.exitstatus).to eq(1)
    expect(app.stderr).to include("RatatuiRuby::Error::Terminal", message)
    expect(tty_modes(app.slave)).to eq(shell_modes)
  end

  describe "when stdout cannot be written" do
    it "restores the tty and exits 1 with /dev/full" do
      skip "needs /dev/full (Linux)" unless File.exist?("/dev/full")

      Dir.mktmpdir do |dir|
        with_app(hello, dir: dir, out: "/dev/full") do |app|
          expect_terminal_failure(app, "No space left on device (os error 28)")
        end
      end
    end

    it "restores the tty and exits 1 with a pipe that has no reader" do
      reader, writer = IO.pipe
      reader.close
      Dir.mktmpdir do |dir|
        with_app(hello, dir: dir, out: writer) do |app|
          writer.close
          expect_terminal_failure(app, "Broken pipe (os error 32)")
        end
      end
    ensure
      writer&.close unless writer&.closed?
    end

    it "restores the tty and exits 1 with stdout closed" do
      Dir.mktmpdir do |dir|
        with_app(hello, dir: dir, out: :close) do |app|
          expect_terminal_failure(app, "Broken pipe (os error 32)")
        end
      end
    end
  end

  # ICH-770: crossterm took the raw mode of the failed start as still on, and the
  # second one ran with the shell's echo and line editing.
  it "holds the tty in raw mode when the app starts again after a failed start, and gives it back" do
    skip "needs /dev/full (Linux)" unless File.exist?("/dev/full")

    Dir.mktmpdir do |dir|
      script = File.join(dir, "app.rb")
      File.write(script, TerminalStartSpec::RETRY_APP.sub('ENV.fetch("HELLO")', hello.inspect))
      with_stdout_pipe(script, dir) do |app, reader|
        app.wait_for(reader, "Ratacharm")
        expect(tty_modes(app.slave)).to eq(%w[-echo -icanon -isig])
        app.write("q")

        expect(app.wait_exit).to be_success, app.stderr
        expect(tty_modes(app.slave)).to eq(shell_modes)
      end
    end
  end

  it "restores the tty and exits 1 when SIGCONT resumes with the stdout reader gone" do
    Dir.mktmpdir do |dir|
      with_stdout_pipe(hello, dir) do |app, reader|
        app.wait_for(reader, "Ratacharm")
        Process.kill("TSTP", app.pid)
        expect(app.wait_stopped.stopped?).to be(true)
        expect(tty_modes(app.slave)).to eq(shell_modes)
        reader.close
        Process.kill("CONT", app.pid)

        expect_terminal_failure(app, "Broken pipe (os error 32)")
      end
    end
  end

  {"z" => "Charming rescues the error", "x" => "the action rescues the error and quits"}.each do |key, outcome|
    it "restores the tty and exits 1 when SIGCONT resumes from inside an action and #{outcome}" do
      Dir.mktmpdir do |dir|
        script = File.join(dir, "app.rb")
        File.write(script, TerminalStartSpec::PAUSE_APP)
        with_stdout_pipe(script, dir) do |app, reader|
          app.wait_for(reader, "Ratacharm")
          app.write(key)
          expect(app.wait_stopped.stopped?).to be(true)
          reader.close
          Process.kill("CONT", app.pid)

          expect_terminal_failure(app, "Broken pipe (os error 32)")
        end
      end
    end
  end
end

# ICH-375: init_terminal's mouse capture turns on any-event tracking (?1003h)
# even for an app without mouse_motion :all: the terminal sent a report for
# every move, and those on the way when the app quit landed in the shell's
# input. The spec plays a terminal that sends a hover report every 1ms once the
# last any-event tracking mode the app set has been on for 50ms (init_terminal
# turns it on, and the Backend off right after). The app quits within a
# few ms of the q, so the leftover check finds the bug most of the time, not
# always; the mode checks find it every time.
RSpec.describe "mouse modes on a real terminal", skip: Gem.win_platform? && "needs a POSIX PTY" do
  let(:hello) { File.join(TerminalStartSpec::ROOT, "examples/hello/app.rb") }

  def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)

  def any_motion?(output)
    (output.rindex("\e[?1003h") || -1) > (output.rindex("\e[?1003l") || -1)
  end

  # What the app wrote to stdout within 1ms; empty when nothing came or it exited.
  def read_ready(reader)
    return "".b unless reader.wait_readable(0.001)

    reader.read_nonblock(65_536)
  rescue EOFError
    sleep(0.001)
    "".b
  end

  # Reads the app's stdout into *output* until the block is true, sending a
  # hover report every 1ms once any-event tracking has been on for 50ms.
  def play(app, reader, output, seconds: 10)
    deadline = now + seconds
    on_since = nil
    until yield
      raise "timed out, stdout ends with #{(output.byteslice(-300, 300) || output).inspect}" if now > deadline

      on_since = any_motion?(output) ? (on_since || now) : nil
      app.write_nonblock("\e[<35;10;5M") if on_since && now - on_since > 0.05
      output << read_ready(reader)
    end
  end

  it "keeps hover reports off at launch and after SIGCONT, and leaves none in the shell's input" do
    Dir.mktmpdir do |dir|
      reader, writer = IO.pipe
      app = TerminalStartSpec::PtyApp.new(hello, dir: dir, out: writer)
      writer.close
      output = "".b

      play(app, reader, output) { output.include?("Ratacharm") }
      expect(any_motion?(output)).to be(false), "any-event tracking is on at the first frame"

      Process.kill("TSTP", app.pid)
      expect(app.wait_stopped.stopped?).to be(true)
      until (chunk = read_ready(reader)).empty?
        output << chunk
      end
      resumed = output.bytesize
      Process.kill("CONT", app.pid)
      play(app, reader, output) { output.byteslice(resumed..).include?("Ratacharm") }
      expect(any_motion?(output)).to be(false), "any-event tracking is on after SIGCONT"

      app.write("q")
      status = nil
      play(app, reader, output) { status = Process.waitpid2(app.pid, Process::WNOHANG)&.last }
      expect(status).to be_success, app.stderr
      app.slave.raw! # the restored, canonical tty would hold back a report with no newline
      expect(app.slave.read_nonblock(4096, exception: false)).to eq(:wait_readable)
    ensure
      app&.kill
      reader&.close
    end
  end

  {"z" => "draws a frame", "w" => "quits with no read after it"}.each do |key, outcome|
    it "keeps hover reports off when SIGCONT resumes an action that #{outcome}" do
      Dir.mktmpdir do |dir|
        script = File.join(dir, "app.rb")
        File.write(script, TerminalStartSpec::PAUSE_APP)
        reader, writer = IO.pipe
        app = TerminalStartSpec::PtyApp.new(script, dir: dir, out: writer)
        writer.close
        output = "".b
        play(app, reader, output) { output.include?("Ratacharm") }

        app.write(key)
        expect(app.wait_stopped.stopped?).to be(true)
        until (chunk = read_ready(reader)).empty?
          output << chunk
        end
        resumed = output.bytesize
        Process.kill("CONT", app.pid)
        if key == "z"
          play(app, reader, output) { output.byteslice(resumed..).include?("Ratacharm") }
          expect(any_motion?(output)).to be(false), "any-event tracking is on at the action's frame"
          app.write("q")
        end

        status = nil
        play(app, reader, output) { status = Process.waitpid2(app.pid, Process::WNOHANG)&.last }
        expect(status).to be_success, app.stderr
        app.slave.raw!
        expect(app.slave.read_nonblock(4096, exception: false)).to eq(:wait_readable)
      ensure
        app&.kill
        reader&.close
      end
    end
  end

  # SIGCONT's trap runs on the main thread: with stdout on a tty, a write to
  # $stdout there raises ThreadError when that thread is already inside one, and
  # the app exited.
  {"p" => "draws a frame", "o" => "quits with no read after it"}.each do |key, outcome|
    it "goes on, with hover reports off, when SIGCONT comes while an action writes to stdout and then #{outcome}" do
      Dir.mktmpdir do |dir|
        script = File.join(dir, "app.rb")
        File.write(script, TerminalStartSpec::PAUSE_APP)
        screen, out = PTY.open
        out.winsize = [24, 80]
        app = TerminalStartSpec::PtyApp.new(script, dir: dir, out: out)
        output = "".b
        play(app, screen, output) { output.include?("Ratacharm") }

        app.write(key)
        play(app, screen, output) { output.include?("....") }
        sleep(0.2) # the tty fills up again: the app is inside the write
        Process.kill("TSTP", app.pid)
        sleep(0.2) # its trap runs there, before the write can end
        status = nil
        play(app, screen, output) { status = Process.waitpid2(app.pid, Process::WUNTRACED | Process::WNOHANG)&.last }
        expect(status).to be_stopped
        expect(output.count(".")).to be < 100_000

        Process.kill("CONT", app.pid)
        if key == "p"
          play(app, screen, output) { output.count(".") >= 100_000 && output.byteslice(output.rindex(".")..).include?("Ratacharm") }
          expect(any_motion?(output)).to be(false), "any-event tracking is on at the action's frame"
          app.write("q")
        end

        play(app, screen, output) { status = Process.waitpid2(app.pid, Process::WNOHANG)&.last }
        expect(status).to be_success, app.stderr
        app.slave.raw!
        expect(app.slave.read_nonblock(4096, exception: false)).to eq(:wait_readable)
      ensure
        app&.kill
        [screen, out].each { it&.close }
      end
    end
  end
end
