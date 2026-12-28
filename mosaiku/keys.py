"""Teclado y ratón de la terminal, traducidos a lo que significan."""
import contextlib
import os
import re
import select
import sys
import termios

# primero el ratón, luego las flechas, luego un carácter entero
TOKEN = re.compile(rb"""
    \x1b\[<(?P<button>\d+);(?P<col>\d+);(?P<row>\d+)(?P<edge>[Mm])
  | \x1b[\[O][\d;]*(?P<final>[@-~])
  | (?P<char>[\x00-\x1a\x1c-\x7f] | [\xc2-\xdf][\x80-\xbf] | [\xe0-\xef][\x80-\xbf]{2} | [\xf0-\xf4][\x80-\xbf]{3})
""", re.X)
ARROW = {b"A": "up", b"B": "down", b"C": "right", b"D": "left", b"Z": "up"}
PLAIN = {"\r": "next", "\n": "next", "\t": "down", "\x7f": "prev", "\x08": "prev", "\x03": "quit", " ": "toggle"}


def meaning(m):
    if m["edge"]:
        code, at = int(m["button"]), (int(m["col"]) - 1, int(m["row"]) - 1)
        if code & 32:
            return ("point", *at)
        return ("press", *at) if code == 0 and m["edge"] == b"M" else None
    if m["final"]:
        return ARROW.get(m["final"])
    ch = m["char"].decode()
    return PLAIN.get(ch, ch)


class Reader:
    def __init__(self, fd):
        self.fd, self.rest = fd, b""

    def _wait(self, seconds):
        if not select.select([self.fd], [], [], max(0, seconds))[0]:
            return False
        got = os.read(self.fd, 1024)
        if not got:
            raise EOFError
        self.rest += got
        return True

    def poll(self, seconds):
        """lo pulsado en ese rato; vacío si nada"""
        said = []
        self._wait(seconds)
        while self.rest:
            m = TOKEN.match(self.rest)
            if m:
                self.rest = self.rest[m.end():]
                said.append(meaning(m))
            elif self.rest[0] == 0x1b:
                # Escape a secas, o el principio de una secuencia que aún no llegó entera
                if not self._wait(.03):
                    self.rest = self.rest[1:]
                    said.append("quit")
            elif len(self.rest) < 4 and self.rest[0] >= 0xc2:
                break
            else:
                self.rest = self.rest[1:]
        return [s for s in said if s]


@contextlib.contextmanager
def listening(mouse=True):
    """pantalla aparte, sin eco y sin cursor; al salir, todo como estaba"""
    fd = sys.stdin.fileno()
    before = termios.tcgetattr(fd)
    quiet = termios.tcgetattr(fd)
    quiet[3] &= ~(termios.ECHO | termios.ICANON | termios.ISIG)
    quiet[6][termios.VMIN], quiet[6][termios.VTIME] = 1, 0
    modes = ["?1049", "?1003", "?1006"] if mouse else ["?1049"]
    termios.tcsetattr(fd, termios.TCSAFLUSH, quiet)
    print(*(f"\033[{m}h" for m in modes), "\033[?25l", sep="", end="", flush=True)
    try:
        yield Reader(fd)
    finally:
        print("\033[0m\033[?25h", *(f"\033[{m}l" for m in reversed(modes)), sep="", end="", flush=True)
        termios.tcsetattr(fd, termios.TCSAFLUSH, before)
