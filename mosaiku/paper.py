"""Una hoja de cuadraditos para la terminal: cada celda son dos, uno encima del otro, y encima van las letras."""
from .glyphs import GLYPHS

# cada letra grande, como la lista de sus cuadraditos (6 de ancho, 13 de alto)
SHAPES = {ch: [(col, row) for row, bits in enumerate(bytes.fromhex(code)) for col in range(6) if bits & 32 >> col] for ch, code in GLYPHS.items()}


def blend(under, over, k):
    if k >= 1:
        return over
    if k <= 0:
        return under
    r, g, b = under
    R, G, B = over
    return int(r + (R - r) * k + .5), int(g + (G - g) * k + .5), int(b + (B - b) * k + .5)


class Sheet:
    def __init__(self, out, ground):
        self.out, self.ground = out, ground
        self.cols = self.rows = 0
        self.printed = []

    def blank(self, cols, rows):
        """hoja nueva; si cambió de tamaño, se borra lo que hubiera en pantalla"""
        if (cols, rows) != (self.cols, self.rows):
            self.cols, self.rows, self.printed = cols, rows, None
        self.dots = [[self.ground] * cols for _ in range(2 * rows)]
        self.signs = [{} for _ in range(rows)]

    def fill(self, x, y, wide, high, color, k=1.0, over=False):
        """rectángulo en cuadraditos; con over tapa también las letras"""
        left, right = max(0, round(x)), min(self.cols, round(x + wide))
        top, low = max(0, round(y)), min(2 * self.rows, round(y + high))
        if right <= left or k <= 0:
            return
        for line in self.dots[top:low]:
            line[left:right] = [color] * (right - left) if k >= 1 else [blend(c, color, k) for c in line[left:right]]
        if over:
            for signs in self.signs[top // 2:(low + 1) // 2]:
                for col in [c for c in signs if left <= c < right]:
                    del signs[col]

    def write(self, col, row, text, color, k=1.0, bold=False):
        col, row = round(col), round(row)
        if 0 <= row < self.rows and k > 0:
            self.signs[row].update({c: (ch, color, k, bold) for c, ch in enumerate(text, col) if 0 <= c < self.cols and ch != " "})

    def stamp(self, x, y, text, color, k=1.0, zoom=1):
        """texto en letras grandes"""
        for n, ch in enumerate(text):
            for col, row in SHAPES.get(ch, ()):
                self.fill(x + (6 * n + col) * zoom, y + row * zoom, zoom, zoom, color, k)

    def _line(self, row):
        signs, cells = self.signs[row], []
        for col, (up, down) in enumerate(zip(self.dots[2 * row], self.dots[2 * row + 1])):
            sign = signs.get(col)
            if sign:
                ch, color, k, bold = sign
                under = up if up == down else blend(up, down, .5)
                cells.append((ch, blend(under, color, k), under, bold))
            elif up == down:
                cells.append((" ", up, up, False))
            else:
                cells.append(("▀", up, down, False))
        return cells

    def show(self):
        """escribe solo el tramo que cambió de cada fila"""
        lines = [self._line(r) for r in range(self.rows)]
        send = []
        if self.printed is None:
            send.append("\033[0m\033[2J")
            self.printed = [[None] * self.cols for _ in lines]
        for r, (new, old) in enumerate(zip(lines, self.printed), 1):
            if new == old:
                continue
            a = next(i for i in range(self.cols) if new[i] != old[i])
            z = next(i for i in range(self.cols, 0, -1) if new[i - 1] != old[i - 1])
            send.append(f"\033[{r};{a + 1}H")
            style = None
            for ch, *look in new[a:z]:
                if look != style:
                    style = look
                    send.append("\033[%d;38;2;%d;%d;%d;48;2;%d;%d;%dm" % (1 if look[2] else 22, *look[0], *look[1]))
                send.append(ch)
        self.printed = lines
        if send:
            # todo de una vez: la terminal no enseña el dibujo a medias
            self.out.write("\033[?2026h" + "".join(send) + "\033[0m\033[?2026l")
            self.out.flush()
