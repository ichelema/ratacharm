# frozen_string_literal: true

# Runs kitty_image_app.rb through `bundle exec` on a PTY (TERM=xterm-kitty) and saves the bytes
# the app writes after each step, one .bin per step, for kitty_replay.py. Steps: 1 first frame,
# 2 three redraws, 3 resize to 100x30, 4 SIGTSTP, 5 SIGCONT, 6 one redraw, 7 quit.
# Usage: ruby kitty_capture.rb <worktree> <lib dir> <out dir> [MODE] [NO_COLOR value]
require "pty"
require "io/console"
require "shellwords"
require "fileutils"

worktree, lib, out, mode, no_color = ARGV
FileUtils.mkdir_p(out)
app = File.join(__dir__, "kitty_image_app.rb")
env = {"MODE" => mode || "embed", "TERM" => "xterm-kitty", "NO_COLOR" => no_color, "LANG" => "C.UTF-8", "LC_ALL" => "C.UTF-8"}
# Without bundle exec, ruby loads charming from RubyGems instead of the Gemfile's fork.
command = "stty rows 24 cols 80 && exec bundle exec ruby -I #{Shellwords.escape(lib)} #{Shellwords.escape(app)}"
reader, writer, pid = PTY.spawn(env, command, chdir: worktree)

def drain(reader, quiet: 0.8, limit: 15)
  data = +"".b
  deadline = Time.now + limit
  loop do
    break if Time.now > deadline
    break unless reader.wait_readable(quiet)

    begin
      data << reader.read_nonblock(65_536)
    rescue IO::WaitReadable
      next
    rescue Errno::EIO, EOFError
      break
    end
  end
  data
end

steps = [
  ["1-first-frame", -> { sleep 2 }],
  ["2-keys", -> { 3.times { writer.write(" ") && sleep(0.2) } }],
  ["3-resize", -> { (writer.winsize = [30, 100]) && Process.kill("WINCH", pid) }],
  ["4-tstp", -> { Process.kill("TSTP", pid) }],
  ["5-cont", -> { Process.kill("CONT", pid) }],
  ["6-key", -> { writer.write(" ") }],
  ["7-quit", -> { writer.write("q") }]
]

puts "START pid=#{pid} lib=#{lib} mode=#{env["MODE"]} no_color=#{no_color.inspect}"
steps.each do |name, action|
  action.call
  data = drain(reader)
  File.binwrite(File.join(out, "#{name}.bin"), data)
  apc = data.scan("\e_Ga=t".b).size
  placement = data.scan("a=p,U=1".b).size
  cells = data.scan("\u{10EEEE}".b).size
  fg = data.scan(/\e\[[0-9;]*38;2;/n).size
  puts format("%-14s bytes=%-6d transmits=%d placements=%d placeholder_cells=%d truecolor_fg=%d", name, data.bytesize, apc, placement, cells, fg)
end
_, status = Process.wait2(pid)
puts "EXIT #{status.inspect}"
