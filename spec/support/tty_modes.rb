# frozen_string_literal: true

# What the shell needs back from a TUI: line editing (icanon), ctrl+c and ctrl+z
# (isig) and echo, as stty reports them for *tty*, e.g. ["echo", "icanon", "isig"].
module TtyModes
  def tty_modes(tty)
    IO.popen(["stty", "-a"], in: tty, &:read).split(/[\s;]+/).grep(/\A-?(icanon|isig|echo)\z/).sort
  end
end
