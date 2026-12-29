"""El instalador en la terminal: una pregunta por página, piezas que encajan, y nada cambia hasta confirmar.

Cada página dice qué bloques lleva (elegir, texto, tabla…) y `Guide` los coloca, los anima y sabe qué hay bajo el ratón.
"""
import math
import os
import shutil
import sys
import textwrap
import time
from dataclasses import dataclass, field
from typing import Any, Callable

from . import i18n
from .i18n import T
from .keys import listening
from .paper import Sheet, blend

PLAIN = os.environ.get("TERM", "") in ("linux", "vt220", "vt100", "dumb")      # consola de texto: sin ratón ni movimiento
NIGHT, SLOT, LIT, PERI, HUSH = (14, 16, 32), (36, 40, 67), (58, 64, 104), (185, 195, 255), (132, 136, 168)
NAVY, CORAL, SNOW, RED, MINT, PALE, COBALT = (10, 28, 112), (255, 138, 91), (238, 240, 255), (255, 130, 120), (150, 224, 180), (222, 224, 240), (47, 77, 219)
UMBER = (58, 16, 0)
TILES = [(PERI, NAVY), (CORAL, UMBER), (SNOW, NAVY), (PERI, NAVY), (CORAL, UMBER), (COBALT, SNOW), (PERI, NAVY)]
TERM = {"ok": 32, "warn": 33, "stop": 31, "": 39}
MARKS = {"ok": ("✓", MINT), "warn": ("!", CORAL), "stop": ("×", RED), "": (" ", PALE)}


def unit(v):
    return 0.0 if v < 0 else 1.0 if v > 1 else v


def settle(t, stiff=380.0, drag=31.2):
    """de 0 a 1 como un muelle: se pasa un poco y vuelve"""
    if t <= 0:
        return 0.0
    decay = drag / 2
    beat = math.sqrt(stiff - decay * decay)
    return 1 - math.exp(-decay * t) * (math.cos(beat * t) + decay / beat * math.sin(beat * t))


# ---------------------------------------------------------------- bloques
OFF = "· " if os.environ.get("TERM") == "linux" else "□ "     # la letra de la consola no tiene □ y pone una almohadilla


@dataclass
class Choice:
    """elegir uno, o encender y apagar varios (many)"""
    key: str
    title: str
    options: list
    value: Callable[[], Any]
    choose: Callable[[Any], None]
    notes: dict = field(default_factory=dict)
    many: bool = False

    def on(self, v):
        return v in self.value() if self.many else v == self.value()


@dataclass
class Say:
    text: str
    color: tuple = HUSH
    bold: bool = False
    gap: int = 0


@dataclass
class Check:
    state: str
    text: str
    fix: str = ""


@dataclass
class Fact:
    name: str
    value: str
    color: tuple = HUSH


@dataclass
class Meter:
    part: float
    text: str


@dataclass
class Page:
    title: str = ""
    blocks: list = field(default_factory=list)
    word: bool = False          # la palabra Mosaiku, arriba
    centered: bool = False
    desk: int = 0               # vista previa con ese número de ventanas


class Guide:
    def __init__(self, opts, checks, installed="", version="", motion=True):
        self.o, self.checks, self.installed, self.version = opts, checks, installed, version
        self.sheet = Sheet(sys.stdout, NIGHT)
        self.motion = motion and not PLAIN
        self.pages = [self.at_check, self.at_hello, self.at_desktop, self.at_look, self.at_apps, self.at_extras, self.at_ready]
        self.page, self.way, self.focus = 0, 1, 0
        self.cursor = {}                # en cada bloque de varios, cuál tiene el foco
        self.plan, self.listing, self.top = "install", False, 0
        self.answer = None
        self.mouse, self.spots = (-1, -1), []
        self.born = self.turned = time.monotonic()
        self.touched = 0.0
        self.stuck = any(c[0] == "stop" for c in checks)

    # ---- qué hay en cada página
    def at_check(self):
        close = Say(T("Hay algo que resolver antes de seguir."), RED, gap=1) if self.stuck else Say(T("Hasta que pulses Instalar no cambia nada."), gap=1)
        return Page(word=True, blocks=[Check(*c) for c in self.checks] + [close])

    def at_hello(self):
        ask = [Choice("lang", "", [("es", "Español"), ("en", "English")], lambda: i18n.LANG, i18n.pick)]
        if self.installed:
            ask.append(Choice("plan", T("Mosaiku %1 ya está instalado", self.installed), [("install", T("Actualizar")), ("restore", T("Volver atrás"))], lambda: self.plan, lambda v: setattr(self, "plan", v)))
        return Page(word=True, centered=True, blocks=[Say(T("Unas pocas elecciones y tu escritorio queda listo."), PALE), *ask])

    def pick(self, name, title, options, notes=None):
        return Choice(name, title, options, lambda: getattr(self.o, name), lambda v: setattr(self.o, name, v), notes or {})

    def at_desktop(self):
        ask = self.pick("hypr", T("Tu configuración de Hyprland"), [("new", T("Usar la de Mosaiku")), ("keep", T("Conservar la mía"))], {
            "new": T("La tuya se guarda entera y vuelve al restaurar. Se trasladan monitores, teclado y apps."),
            "keep": T("No se toca. Mosaiku se arranca con «mosaiku start».")})
        warn = self.o.warnings() if self.o.hypr == "new" else []
        return Page(T("Escritorio"), [ask, *(Say(w, CORAL if w.startswith(" ") else HUSH) for w in warn)], desk=3)

    def at_look(self):
        from .greeter import available
        either = [(True, T("Sí")), (False, T("No"))]
        return Page(T("Apariencia"), desk=2, blocks=[
            self.pick("wall", T("Fondo"), [("all", T("Colección")), ("mine", T("El mío")), ("builtin", T("Los incluidos"))], {
                "all": T("Dieciséis cuadros y fotos de dominio público, de Wikimedia Commons."),
                "mine": T("El que tienes puesto ahora, si se encuentra."),
                "builtin": T("Los que vienen con Mosaiku, sin descargar nada.")}),
            self.pick("light", T("Modo"), [(False, T("Oscuro")), (True, T("Claro"))]),
            self.pick("terminal", T("Colores en la terminal"), either, {True: T("Solo colores: ni la fuente ni el intérprete cambian."), False: T("Tu terminal se queda como está.")}),
            self.pick("greeter", T("Pantalla de acceso"), either, {
                True: T("Con tu fondo y tus colores. Si falla, arranca sola la de antes.") + ("" if available() else " " + T("Instala greetd.")),
                False: T("La pantalla de acceso no cambia.")})])

    def at_extras(self):
        from .plan import EXTRAS
        o = self.o
        names = {"noise": T("Supresión de ruido"), "camera": T("Efectos de cámara"), "text": T("Texto y QR"), "rec": T("Grabación"), "light": T("Brillo de monitores"), "music": T("Visualizador")}
        what = {"noise": T("Crea un micrófono que limpia tu voz de ventiladores y teclado. Se enciende desde el panel."),
                "camera": T("Cámara virtual con el fondo desenfocado o cambiado. Usa OBS mientras está encendida."),
                "text": T("Copia el texto o el código QR de cualquier parte de la pantalla."),
                "rec": T("Graba la pantalla con el sonido del equipo."),
                "light": T("Cambia el brillo de monitores externos desde el panel."),
                "music": T("Barras que se mueven con la música, en la barra y en el escritorio.")}

        return self.several(T("Extras"), "extras", names, what, EXTRAS)

    def at_apps(self):
        from .apps import APPS
        names = {"strata": "Strata", "zen": "Zen Browser", "nvim": "Neovim", "kitty": "kitty", "zsh": "zsh", "tmux": "tmux"}
        what = {"strata": T("Administrador de archivos, rápido y para usar con el teclado. Sigue los colores de tu fondo."),
                "zen": T("Navegador basado en Firefox, tranquilo y cuidadoso con tu privacidad."),
                "nvim": T("Editor de texto en la terminal, con una configuración de partida y los colores de tu fondo. Si ya tienes la tuya, no se toca."),
                "kitty": T("Terminal acelerada por la gráfica."),
                "zsh": T("Intérprete con sugerencias mientras escribes, órdenes en color y un prompt con la carpeta, la rama de git y $. Lo que tengas en .zshrc se queda."),
                "tmux": T("Divide la terminal en paneles y pestañas que siguen abiertos al cerrarla. Casi todo se hace con Alt, y sigue los colores de tu fondo.")}
        return self.several(T("Apps"), "apps", names, what, APPS)

    def several(self, title, field_, names, what, table):
        """una página de cosas que se encienden y apagan, con la explicación de la que tiene el foco"""
        o, on = self.o, getattr(self.o, field_)

        def flip(k):
            on.symmetric_difference_update({k})
        k = list(names)[self.cursor.get(field_, 0)]
        repo, aur, _ = table[k]
        need = ", ".join([*repo, *(f"{x}*" for x in aur)]) + ("   " + T("* desde AUR") if aur else "")
        want, miss = len(o.wanted()), len(o.missing())
        return Page(title, [
            Choice(field_, "", list(names.items()), lambda: on, flip, many=True),
            Say(names[k], SNOW, bold=True, gap=1), Say(what[k], PALE), Say(need),
            Meter((want - miss) / max(1, want), T("%1 de %2 paquetes ya están", want - miss, want))])

    def at_ready(self):
        o = self.o
        if self.listing:
            verbs = {"create": (T("crear"), MINT), "replace": (T("reemplazar"), CORAL), "modify": (T("modificar"), PERI)}
            return Page(T("Todo listo"), [Fact(verbs[what][0], path.replace(o.p.home, "~"), verbs[what][1]) for what, path in o.files()])
        short = {"noise": T("ruido"), "camera": T("cámara"), "text": T("texto"), "rec": T("grabación"), "light": T("brillo"), "music": T("música")}
        same, miss = T("sin cambios"), len(o.missing())
        return Page(T("Todo listo"), [
            Fact(T("Paquetes"), T("%1 por instalar", miss) if miss else T("ya están todos")),
            Fact("Hyprland", T("configuración de Mosaiku") if o.hypr == "new" else T("se queda la tuya")),
            Fact(T("Fondo"), {"all": T("colección de cuadros"), "mine": T("el que tienes"), "builtin": T("los incluidos")}[o.wall]),
            Fact(T("Modo"), T("claro") if o.light else T("oscuro")),
            Fact(T("Terminal"), T("colores nuevos") if o.terminal else same),
            Fact(T("Acceso"), T("pantalla de Mosaiku") if o.greeter else same),
            Fact(T("Apps"), ", ".join(k for k in ("strata", "zen", "nvim", "kitty", "zsh", "tmux") if k in o.apps) or T("ninguna")),
            Fact(T("Extras"), ", ".join(v for k, v in short.items() if k in o.extras) or T("ninguno")),
            *(Say(w, gap=not i) for i, w in enumerate([*o.warnings(), T("Lo tuyo se guarda antes de tocar nada; «mosaiku restore» lo devuelve todo."), *([T("Pedirá tu contraseña.")] if o.sudo() else [])]))])

    # ---- colocar y dibujar
    def draw(self, now):
        cols, rows = shutil.get_terminal_size((100, 32))
        cols, rows = max(50, cols), max(18, rows)
        self.wide = min(108, cols - 8)
        self.left = (cols - self.wide) // 2
        self.life = now - self.born
        self.age = now - self.turned - (.45 if self.turned == self.born else .06) if self.motion else 60.0
        self.dim = unit(self.age / .2)
        self.slide = round(10 * self.way * (1 - settle(self.age)))
        page = self.pages[self.page]()
        self.asks = [b for b in page.blocks if isinstance(b, Choice)]
        # con aire si cabe; si algo quedaría fuera, apretado
        for self.roomy in (True, False) if cols >= 84 and rows >= 30 else (False,):
            self.floor = rows - (5 if self.roomy else 3)
            self.sheet.blank(cols, rows)
            self.spots, self.order = [], 0
            if self.body(page, cols, rows, now) <= self.floor or self.listing:
                break
        self.buttons(rows)
        if self.motion and self.life < 1:
            self.assemble(cols, rows)
        self.sheet.show()

    def body(self, page, cols, rows, now):
        """todo menos los botones de abajo; devuelve la fila donde acaba"""
        if self.motion:
            self.twinkle(cols, rows)
        self.steps(cols)
        y = 10 if self.roomy else 5
        if page.word:
            y = self.wordmark(cols, rows)
        elif self.roomy and 6 * len(page.title) <= self.wide:
            shown = page.title[:int(max(0, self.age) / .035) + 1]
            self.sheet.stamp(self.left + self.slide, 6, shown, SNOW, self.dim)
        else:
            self.sheet.write(self.left + self.slide, 3, page.title, SNOW, self.dim, bold=True)
        x, wide = self.left, self.wide
        if page.desk and self.wide >= 84:
            size = min(46, 2 * self.wide // 5)
            self.desk(x + self.slide, 2 * y, size, min(30, 2 * (self.floor - y) - 1), page.desk, now)
            x, wide = x + size + 3, wide - size - 3
        elif page.word and not page.centered:
            wide = min(76, wide)
            x = (cols - wide) // 2
        blocks = page.blocks
        if self.listing:
            room = max(1, self.floor - y)
            self.top = max(0, min(self.top, len(blocks) - room))
            blocks = blocks[self.top:self.top + room]
        for b in blocks:
            y = self.put(b, x, y, wide, page.centered)
        return y

    def enter(self):
        """cada bloque llega un poco después que el anterior, desde abajo: (cuánto le falta, cuánto se ve)"""
        t = self.age - .1 - .045 * self.order
        self.order += 1
        return 3 * (1 - settle(t)), unit(t * 6)

    def put(self, b, x, y, wide, centered):
        drop, k = self.enter()
        s, X = self.sheet, x + self.slide
        if isinstance(b, Say):
            y += b.gap
            for line in textwrap.wrap(b.text.strip() if centered else b.text, max(20, wide)) or [""]:
                if y < self.floor:
                    s.write((self.sheet.cols - len(line)) // 2 + self.slide if centered else X, y + drop, line, b.color, k, b.bold)
                y += 1
            return y + centered
        if isinstance(b, Check):
            mark, color = MARKS[b.state]
            if y >= self.floor:
                return y + 1
            s.write(X, y + drop, mark, color, k, bold=True)
            s.write(X + 3, y + drop, b.text[:wide - 4], PALE, k)
            return self.put(Say(b.fix), x + 3, y + 1, wide - 4, False) if b.fix else y + 1
        if isinstance(b, Fact):
            if y >= self.floor:
                return y + 1
            s.write(X, y + drop, b.name, b.color, k)
            s.write(X + 14, y + drop, b.value[:wide - 14], SNOW, k)
            return y + 1
        if isinstance(b, Meter):
            if y + 1 >= self.floor:
                return y + 2
            long = min(40, wide - 30)
            s.fill(X, 2 * y + 2, long, 2, SLOT, k)
            s.fill(X, 2 * y + 2, long * b.part * unit(settle(self.age - .3, 120, 20)), 2, PERI, k)
            s.write(X + long + 2, y + 1, b.text, HUSH, k)
            return y + 2
        return self.choice(b, x, y + drop, wide, k, centered) - drop

    def choice(self, b, x, y, wide, k, centered):
        mine = self.asks.index(b) == self.focus
        if b.title:
            self.sheet.write((self.sheet.cols - len(b.title)) // 2 if centered else x + self.slide, y, b.title, SNOW if mine and not centered else HUSH, k, bold=mine)
            y += 1
        labels = [("■ " if b.on(v) else OFF) + n if b.many else n for v, n in b.options]
        sizes = [self.size(n) for n in labels]
        at = start = (self.sheet.cols - sum(sizes) - len(sizes) + 1) // 2 if centered else x
        high = 3 if self.roomy else 1
        for i, ((v, _), label, size) in enumerate(zip(b.options, labels, sizes)):
            if at > start and at + size > start + wide:
                at, y = start, y + high
            if y + high > self.floor:
                break
            aim = self.cursor.get(b.key, 0) == i if b.many else b.on(v)
            self.button(at, y, label, b.on(v), lambda b=b, i=i: self.take(b, i), k, aim=mine and aim)
            at += size + 1
        y += high
        note = "" if b.many else b.notes.get(b.value(), "")
        for line in textwrap.wrap(note, max(20, wide)):
            if y < self.floor:
                self.sheet.write(x + self.slide, y, line, HUSH, k)
            y += 1
        return y + (self.sheet.rows >= 26)

    def size(self, label):
        return len(label) + (4 if self.roomy else 2)

    def button(self, col, row, label, on, act, k=1.0, aim=False, faint=False):
        col, row, size = round(col) + self.slide, round(row), self.size(label)
        high = 3 if self.roomy else 1
        near = col <= self.mouse[0] < col + size and row <= self.mouse[1] < row + high
        face = (blend(PERI, SNOW, .5) if near else PERI) if on else LIT if near else SLOT
        self.sheet.fill(col, 2 * row + (1 if self.roomy else 0), size, 4 if self.roomy else 2, face, k)
        mid = row + high // 2
        self.sheet.write(col + (size - len(label)) // 2, mid, label, NAVY if on else HUSH if faint and not near else PALE, k, bold=on)
        if aim:
            self.sheet.write(col, mid, "▌", CORAL, k)
        if k > .5:
            self.spots.append((range(col, col + size), range(row, row + high), act))
        return size

    def buttons(self, rows):
        """la fila de abajo: salir a un lado, seguir al otro"""
        slide, self.slide = self.slide, 0
        k, row = unit((self.life - .5) * 4) if self.motion else 1.0, rows - (4 if self.roomy else 2)
        used = self.left + self.button(self.left, row, T("Salir"), False, self.leave, k, faint=True)
        if not self.stuck:
            last = self.page == len(self.pages) - 1
            go = (T("Empezar") if self.page == 0 else T("Volver atrás") if self.plan == "restore" else T("Seguir") if not last else T("Actualizar") if self.installed else T("Instalar"))
            row_ = [(go, True, lambda: self.turn(1))]
            if self.page:
                row_.append((T("Atrás"), False, lambda: self.turn(-1)))
            if last:
                row_.append((T("Ver resumen") if self.listing else T("Ver archivos"), False, self.flip_list))
            at = self.left + self.wide
            for label, on, act in row_:
                at -= self.size(label)
                self.button(at, row, label, on, act, k)
                at -= 1
            hint = T("flechas: elegir   intro: seguir   retroceso: volver")
            if 0 < self.page < len(self.pages) - 1 and at - used > len(hint) + 4:
                self.sheet.write((used + at - len(hint)) // 2, row + (1 if self.roomy else 0), hint, HUSH, .7 * k)
        self.slide = slide

    def steps(self, cols):
        """por dónde vamos"""
        if not self.page:
            return
        many = len(self.pages) - 1
        long = 9 if cols >= 84 else 5
        x = (cols - many * (long + 1) + 1) // 2
        for i in range(1, many + 1):
            self.sheet.fill(x, 2, long, 1, SLOT)
            done = i < self.page or i == self.page and (settle(self.age, 200, 26) if self.way > 0 else 1)
            self.sheet.fill(x, 2, long * unit(done), 1, PERI)
            x += long + 1

    # ---- adornos
    def twinkle(self, cols, rows):
        """un mosaico muy tenue que respira detrás de todo"""
        for i in range(26):
            beat = self.life / (3.5 + i % 5) + i * .381966
            turn = int(beat)
            spot = (i * 7919 + turn * 104729) % 9973
            x, y, size = spot % cols, (i * 104729 + turn * 7907) % 9967 % (2 * rows), 1 + (i + turn) % 3
            self.sheet.fill(x, y, size, size, CORAL if (i + turn) % 5 == 0 else PERI, .16 * math.sin(math.pi * (beat - turn)))

    def assemble(self, cols, rows):
        """la entrada: las piezas se encogen desde el centro hacia fuera y dejan ver la página"""
        nx, ny = 12, 6
        w, h = cols / nx, 2 * rows / ny
        tones = (COBALT, PERI, CORAL, SLOT, COBALT)
        for i in range(nx * ny):
            gx, gy = i % nx, i // nx
            far = math.hypot(gx - (nx - 1) / 2, 1.6 * (gy - (ny - 1) / 2))
            left = 1 - unit(settle(self.life - .12 - .045 * far, 200, 28))
            if left > .02:
                self.sheet.fill(gx * w + w * (1 - left) / 2, gy * h + h * (1 - left) / 2, w * left + .5, h * left + .5, tones[(2 * gx + 3 * gy) % 5], over=True)

    def wordmark(self, cols, rows):
        """las siete piezas del nombre: caen, encajan y de vez en cuando una salta"""
        zoom = 2 if cols >= 125 and rows >= 34 else 1
        side = 8 * zoom
        x, y = (cols - 7 * side - 6) // 2 + self.slide, max(3, rows // 6)
        for i, (ch, (face, ink)) in enumerate(zip("mosaiku", TILES)):
            t = self.age - .08 * i
            up = 0.0
            if self.motion:
                if t < 0:
                    continue
                up = (1 - settle(t, 260, 17)) * (2 * y + side)
                rest = (t - 3) % 4.2
                if t > 3 and rest < .6:
                    up = 4 * zoom * math.sin(math.pi * rest / .6)
            px, py = x + i * (side + 1), 2 * y - up
            self.sheet.fill(px, py, side, 12 * zoom, face)
            self.sheet.stamp(px + zoom, py, ch, ink, zoom=zoom)
        return y + 6 * zoom + 3

    def desk(self, x, y, wide, high, most, now):
        """un escritorio en miniatura que obedece a lo elegido y va abriendo ventanas"""
        o, s = self.o, self.sheet
        _, k = self.enter()
        sky, accent = {
            "all": (((39, 64, 143), (125, 111, 174), (255, 157, 118)), ((61, 83, 196), PERI)),
            "mine": (((233, 184, 114), (180, 85, 63), (90, 39, 64)), ((160, 63, 34), (255, 181, 154))),
            "builtin": (((21, 63, 58), (63, 138, 114), (228, 220, 160)), ((20, 108, 80), (165, 227, 201)))}[o.wall]
        accent = accent[0 if o.light else 1]
        paper, faint = ((243, 241, 251), (200, 198, 215)) if o.light else ((22, 24, 40), (74, 79, 114))
        s.fill(x, y, wide, high, accent, k)
        flash = now - self.touched
        for row in range(1, high - 1):
            t = 2 * row / high
            color = blend(sky[0], sky[1], t) if t < 1 else blend(sky[1], sky[2], t - 1)
            # al elegir, una luz baja por el cielo
            s.fill(x + 1, y + row, wide - 2, 1, blend(color, SNOW, .4 * unit(1 - abs(flash * 40 - row) / 5)), k)
        clock = (now - self.born) % 5.6 if self.motion else 5.0
        opened = [0.0, *([1.5] if most > 1 else []), *([3.0] if most > 2 else [])]
        opened = [t for t in opened if t <= clock]
        halves = {1: [(0, 0, 1, 1)], 2: [(0, 0, .58, 1), (.58, 0, .42, 1)], 3: [(0, 0, .58, 1), (.58, 0, .42, .5), (.58, .5, .42, .5)]}
        now_, was = halves[len(opened)], halves.get(len(opened) - 1, [])
        part = settle(clock - opened[-1]) if self.motion else 1.0
        inner, deep = wide - 3, high - 7
        for i, (fx, fy, fw, fh) in enumerate(now_):
            if i < len(was):
                fx, fy, fw, fh = (a + (b - a) * part for a, b in zip(was[i], (fx, fy, fw, fh)))
            else:
                grow = .4 + .6 * part
                fx, fy, fw, fh = fx + fw * (1 - grow) / 2, fy + fh * (1 - grow) / 2, fw * grow, fh * grow
            wx, wy, ww, wh = x + 2 + fx * inner, y + 2 + fy * deep, fw * inner - 1, fh * deep - 1
            term = i == 0
            s.fill(wx, wy, ww, wh, accent if i == len(now_) - 1 else faint, k)
            s.fill(wx + 1, wy + 1, ww - 2, wh - 2, (38, 38, 38) if term and not o.terminal else paper, k)
            for n in range(max(0, int(wh - 4) // 3)):
                typed = unit((clock - .4 * n) * 2.4) if term and self.motion else 1.0
                s.fill(wx + 2, wy + 3 + 3 * n, (ww - 5) * (.72, .44, .86, .6)[(n + i) % 4] * typed, 1, accent if n == 0 and (o.terminal or not term) else faint, k)
        s.fill(x + .22 * wide, y + high - 4, .56 * wide, 3, paper, k)
        s.fill(x + .22 * wide + 1, y + high - 3, 2, 1, accent, k)

    # ---- lo que hace la persona
    def leave(self):
        self.answer = "exit"

    def flip_list(self):
        self.listing, self.top = not self.listing, 0

    def turn(self, way):
        if self.stuck or not 0 <= self.page + way:
            return
        if way > 0 and (self.page == len(self.pages) - 1 or self.page == 1 and self.plan == "restore"):
            self.answer = self.plan
            return
        self.page, self.way, self.focus, self.listing = self.page + way, way, 0, False
        self.turned = time.monotonic()

    def take(self, b, i):
        self.focus = next(n for n, a in enumerate(self.asks) if a.key == b.key)
        self.cursor[b.key] = i
        b.choose(b.options[i][0])
        self.touched = time.monotonic()

    def hear(self, said):
        if isinstance(said, tuple):
            what, *at = said
            self.mouse = tuple(at)
            if what == "press":
                act = next((a for cols, rows, a in reversed(self.spots) if at[0] in cols and at[1] in rows), None)
                if act:
                    act()
        elif said == "quit":
            self.leave()
        elif said in ("next", "prev"):
            self.turn(1 if said == "next" else -1)
        elif self.page == len(self.pages) - 1:
            if said in ("up", "down"):
                self.top += 1 if said == "down" else -1
            elif said in ("left", "right", "toggle", "f"):
                self.flip_list()
        elif self.asks and said in ("up", "down"):
            self.focus = (self.focus + (1 if said == "down" else -1)) % len(self.asks)
        elif self.asks and said in ("left", "right", "toggle"):
            b = self.asks[self.focus]
            i = self.cursor.get(b.key, 0) if b.many else next((n for n, (v, _) in enumerate(b.options) if b.on(v)), 0)
            if said != "toggle":
                i = (i + (1 if said == "right" else -1)) % len(b.options)
                self.cursor[b.key] = i
            if b.many == (said == "toggle"):
                self.take(b, i)

    def show(self):
        beat = 1 / 30 if self.motion else 1 / 12
        self.asks = []
        with listening(mouse=not PLAIN) as keys:
            while not self.answer:
                began = time.monotonic()
                self.draw(began)
                try:
                    for said in keys.poll(beat - (time.monotonic() - began)):
                        self.hear(said)
                        if self.answer:
                            break
                except (EOFError, OSError):
                    return "exit"
        return self.answer


# ---------------------------------------------------------------- mientras instala
class Progress:
    """cabecera fija con los pasos; lo que escriben pacman y los demás corre por debajo"""
    HEAD = 5

    def __init__(self, title):
        self.title, self.fixed = title, False

    def __enter__(self):
        self.fixed = sys.stdout.isatty() and not PLAIN and shutil.get_terminal_size().lines > self.HEAD + 8
        if self.fixed:
            print("\033[2J", end="")
            self.head(-1, 1, "")
            print(f"\033[{self.HEAD + 1}H", end="", flush=True)
        return self

    def __exit__(self, *_):
        if self.fixed:
            print("\0337\033[r\0338", end="", flush=True)       # toda la pantalla vuelve a correr

    def step(self, i, n, name):
        if self.fixed:
            self.head(i, n, name)
        # con los colores de la terminal, no con los nuestros: puede ser clara, o volverse clara a mitad de camino
        print(f"\033[1;34m■ {name}\033[0m" if sys.stdout.isatty() else f"== {name}", flush=True)

    def head(self, i, n, name):
        cols, rows = shutil.get_terminal_size()
        long = max(2, min(11, (cols - 4) // n - 1))
        ground = "\033[48;2;%d;%d;%dm" % NIGHT
        ink = lambda c, t: "\033[38;2;%d;%d;%dm%s" % (*c, t)
        steps = " ".join(ink(PERI if j < i else CORAL if j == i else SLOT, "▀" * long) for j in range(n))
        text = {2: "  " + steps, 4: "  \033[1m" + ink(SNOW, "Mosaiku") + "\033[22m  " + ink(HUSH, self.title) + "  " + ink(PERI, name)}
        band = "".join(f"\033[{r}H{ground}\033[K{text.get(r, '')}\033[0m" for r in range(1, self.HEAD + 1))
        print(f"\0337\033[{self.HEAD + 1};{rows}r{band}\0338", end="", flush=True)


def lines(rows):
    """el resultado, en texto: queda en la terminal al salir"""
    for state, text in rows:
        mark = MARKS[state][0]
        print(f"  \033[1;{TERM[state]}m{mark}\033[0m {text}" if sys.stdout.isatty() else f"  {mark} {text}")


def ask(question):
    try:
        said = input(f"  {question} [{T('s')}/N] ")
    except EOFError:
        return False
    return said.strip().lower() in {"s", "si", "sí", "y", "yes"}
