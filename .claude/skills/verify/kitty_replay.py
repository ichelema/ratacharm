"""Replays the bytes a Ratacharm app wrote on a PTY into kitty's headless Screen.

<dir> holds the .bin files of kitty_capture.rb; a file named 3-* resizes the screen to 100x30
first. For each file it prints the order of transmission and placeholder cells, whether the
alternate screen is on, the images kitty stores and the image rows it resolves.
Run: KITTY_REPLAY_DIR=<dir> kitty +runpy "import runpy; runpy.run_path('<this file>', run_name='__main__')"
Each step is fed in 1 KB pieces with a paint after every piece: the worst case for
"the terminal painted the placeholders before the image data arrived".
"""
import os
import sys

from kitty.fast_data_types import Screen, set_options
from kitty.options.types import defaults

CW, CH = 10, 20


class Callbacks:
    def write(self, data):
        pass

    def __getattr__(self, name):
        def noop(*a, **k):
            return None
        return noop


def feed(s, data, paint_every=1024):
    for start in range(0, len(data), paint_every):
        piece = memoryview(data[start:start + paint_every])
        while piece:
            dest = s.test_create_write_buffer()
            n = s.test_commit_write_buffer(piece, dest)
            piece = piece[n:]
            s.test_parse_written_data()
        s.update_only_line_graphics_data()


def refs(s):
    dx, dy = 2 / s.columns, 2 / s.lines
    return len(s.grman.update_layers(0, -1, 1, dx, dy, s.columns, s.lines, CW, CH))


def main():
    directory = os.environ["KITTY_REPLAY_DIR"]
    set_options(defaults)
    c = Callbacks()
    s = Screen(c, 24, 80, 0, CW, CH, 0, c)
    for name in sorted(os.listdir(directory)):
        if not name.endswith(".bin"):
            continue
        if name.startswith("3-"):
            s.resize(30, 100)
        with open(os.path.join(directory, name), "rb") as f:
            data = f.read()
        first_apc = data.find(b"\x1b_G")
        first_cell = data.find("\U0010EEEE".encode())
        order = "-"
        if first_apc >= 0 and first_cell >= 0:
            order = "transmit->frame" if first_apc < first_cell else "frame->transmit"
        feed(s, data)
        print(f"{name}: order={order} alt={not s.is_main_linebuf()} images={s.grman.image_count} image_rows_drawn={refs(s)}")


main()
sys.stdout.flush()
