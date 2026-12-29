"""El puntero del ratón: los estilos que se ofrecen, sus muestras y ponerlos.

Ninguno viene con Mosaiku: se bajan de la web de cada autor, con la versión y la huella apuntadas en assets/cursors.json.
"""
import array
import hashlib
import http.client
import io
import json
import os
import re
import shutil
import stat
import struct
import subprocess
import tarfile
import tempfile
import threading
import urllib.error
import urllib.parse
import zipfile
import zlib
from concurrent.futures import ThreadPoolExecutor

from . import hypr, settings, tools
from .i18n import T
from .journal import Journal, swap
from .paths import REPO

HOSTS = re.compile(r"(github\.com|codeload\.github\.com|[a-z0-9-]+\.githubusercontent\.com)")
# lo que enseña la muestra: la flecha, la mano y el texto, con los nombres que les da cada tema
SHOW = (("default", "left_ptr", "arrow"), ("pointer", "hand2", "hand1"), ("text", "xterm", "ibeam"))
NAME = r"[\w .+\-]{1,80}"
# todo lo que puede fallar al bajar y leer un archivo ajeno
BAD = (OSError, ValueError, KeyError, EOFError, struct.error, tarfile.TarError, zipfile.BadZipFile, http.client.HTTPException, zlib.error)


def catalog():
    with open(f"{REPO}/assets/cursors.json") as f:
        return json.load(f)


def find(theme):
    return next((c for f in catalog() for c in f["colors"] if c["theme"] == theme), None)


def homes(paths):
    return f"{paths.home}/.local/share/icons", f"{paths.home}/.icons", paths.sys("/usr/share/icons")


def where(paths, theme):
    """la carpeta de un tema instalado, o "" """
    theme = real(paths, theme or "")
    if not re.fullmatch(NAME, theme or ""):
        return ""
    return next((f"{d}/{theme}" for d in homes(paths) if os.path.isdir(f"{d}/{theme}/cursors")), "")


# ---------------------------------------------------------------- bajar y abrir
def grab(url, limit=40 << 20):
    from .wallhaven import Web
    for _ in range(6):
        u = urllib.parse.urlsplit(url)
        if u.scheme != "https" or not HOSTS.fullmatch(u.hostname or ""):
            raise ValueError(url)
        try:
            r, done = Web(u.hostname).open(url)
        except urllib.error.HTTPError as e:
            if e.code not in (301, 302, 303, 307, 308) or not e.headers.get("Location"):
                raise
            url = urllib.parse.urljoin(url, e.headers["Location"])
            continue
        try:
            b = r.read(limit + 1)
        finally:
            done()
        if len(b) > limit:
            raise ValueError(url)
        return b
    raise ValueError(url)


def archive(paths, c):
    """el archivo de un color, de la caché o de la web, con su huella comprobada"""
    f = f"{paths.cache}/cursors/{hashlib.md5(c['url'].encode()).hexdigest()}"
    try:
        with open(f, "rb") as h:
            b = h.read()
    except OSError:
        b = b""
    good = lambda b: b and (hashlib.sha256(b).hexdigest() == c["sha256"] if c.get("sha256") else True)
    if not good(b):
        b = grab(c["url"])
        if not good(b):
            raise ValueError(T("La descarga no es la esperada"))
        os.makedirs(os.path.dirname(f), exist_ok=True)
        tmp = f"{f}.{os.getpid()}.{threading.get_ident()}.parte"
        with open(tmp, "wb") as h:
            h.write(b)
        os.replace(tmp, f)
    return b


class Box:
    """los cursores de un tema dentro de su archivo: {nombre: (enlace o "", función que lo lee)}"""
    def __init__(self, raw, folder):
        self.files, self.index = {}, ""
        for name, link, get in self.walk(raw):
            parts = [p for p in name.split("/") if p not in ("", ".")]
            if folder not in parts or ".." in parts:
                continue
            rest = parts[parts.index(folder) + 1:]
            if rest == ["index.theme"] and not link:
                self.index = get().decode(errors="replace")
            elif len(rest) == 2 and rest[0] == "cursors" and re.fullmatch(r"[\w.+\-]+", rest[1]):
                # un enlace solo vale si apunta a un vecino
                if link is None or re.fullmatch(r"(?:\./)?[\w.+\-]+", link):
                    self.files[rest[1]] = ((link or "").removeprefix("./"), get)

    @staticmethod
    def walk(raw):
        if raw[:2] == b"PK":
            z = zipfile.ZipFile(io.BytesIO(raw))
            for i in z.infolist():
                if not i.is_dir():
                    yield i.filename, z.read(i).decode() if stat.S_ISLNK(i.external_attr >> 16) else None, lambda i=i: z.read(i)
            return
        t = tarfile.open(fileobj=io.BytesIO(raw))
        for m in t:
            if m.issym():
                yield m.name, m.linkname, None
            elif m.isreg():
                b = t.extractfile(m).read()
                yield m.name, None, lambda b=b: b

    def read(self, names):
        for n in names:
            for _ in range(8):
                link, get = self.files.get(n, ("", None))
                if not link:
                    break
                n = link
            if get:
                return get()
        return b""

    def unpack(self, to, theme, turn=lambda b: b):
        os.makedirs(f"{to}/cursors")
        for n, (link, get) in self.files.items():
            if link:
                if link in self.files and link != n:
                    os.symlink(link, f"{to}/cursors/{n}")
            else:
                with open(f"{to}/cursors/{n}", "wb") as f:
                    f.write(turn(get()))
        # a algunos temas les faltan los nombres nuevos de los de estirar
        for n, old in (("ns-resize", ("size_ver", "sb_v_double_arrow", "v_double_arrow", "row-resize")), ("ew-resize", ("size_hor", "sb_h_double_arrow", "h_double_arrow", "col-resize"))):
            o = next((x for x in old if x in self.files), "")
            if o and not os.path.lexists(f"{to}/cursors/{n}"):
                os.symlink(o, f"{to}/cursors/{n}")
        with open(f"{to}/index.theme", "w") as f:
            f.write(self.index if self.index and theme != MINE else f"[Icon Theme]\nName={theme}\n")


# ---------------------------------------------------------------- con los colores del tema
def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def repaint(raw, old, new, most=96):
    """un Xcursor de dos colores (relleno, contorno) con otros dos. Cada punto se cambia según lo cerca que esté de uno u otro, así los bordes
    siguen suaves; lo que no es ninguno (la rueda de espera de colores) se queda. Los tamaños enormes no se guardan"""
    if raw[:4] != b"Xcur":
        return raw
    (a, b), (fill, line) = map(lambda p: tuple(map(rgb, p)), (old, new))
    way = [y - x for x, y in zip(a, b)]
    size2 = sum(x * x for x in way) or 1
    seen = {}

    def turn(v):
        k = v >> 24
        if not k:
            return 0
        c = [min(255, (v >> s & 255) * 255 // k) for s in (16, 8, 0)]
        t = max(0.0, min(1.0, sum((x - y) * w for x, y, w in zip(c, a, way)) / size2))
        far = sum((x - y - t * w) ** 2 for x, y, w in zip(c, a, way))
        if far > 5200 or k < 110 and t < .35:       # de otro color, o la sombra
            return v
        r, g, u = (round((x + (y - x) * t) * k / 255) for x, y in zip(fill, line))
        return k << 24 | r << 16 | g << 8 | u
    head, ver, n = struct.unpack_from("<III", raw, 4)
    toc = [struct.unpack_from("<III", raw, head + 12 * i) for i in range(min(n, 4096))]
    toc = [t for t in toc if t[0] == 0xFFFD0002 and t[1] <= most] or [t for t in toc if t[0] == 0xFFFD0002]
    out, body, at = [], [], 16 + 12 * len(toc)
    for kind, size, pos in toc:
        h = struct.unpack_from("<9I", raw, pos)
        w, tall = h[4], h[5]
        if not (0 < w <= 1024 and 0 < tall <= 1024):
            raise ValueError("Xcursor")
        px = array.array("I", raw[pos + h[0]:pos + h[0] + w * tall * 4])
        for v in set(px) - seen.keys():
            seen[v] = turn(v)
        part = struct.pack("<9I", 36, *h[1:]) + array.array("I", map(seen.__getitem__, px)).tobytes()
        out.append(struct.pack("<III", kind, size, at))
        body.append(part)
        at += len(part)
    return b"".join([b"Xcur", struct.pack("<III", 16, ver, len(toc)), *out, *body])


AUTO = "auto:"      # «auto:bibata-modern»: ese estilo con los colores del tema
MINE = "Mosaiku"    # el nombre con el que lo piden las apps: un enlace al repintado de ahora, que se turna entre dos carpetas


def family(theme):
    """el estilo que hay detrás de «auto:…» y el color de dos tonos del que se parte"""
    f = next((f for f in catalog() if theme == AUTO + f["id"]), None)
    return next((c for c in f["colors"] if c["theme"] == f.get("base")), f["colors"][0]) if f else None


def tones(paths):
    """(relleno, contorno) del tema de ahora"""
    try:
        with open(paths.colors) as f:
            c = json.load(f)
        r = c["surface"], c["primary"]
    except (OSError, ValueError, KeyError):
        r = "", ""
    return r if all(re.fullmatch(r"#[0-9a-fA-F]{6}", x) for x in r) else ("#1b1b1f", "#c4c6d0")


def real(paths, theme):
    """el tema con el que se pide de verdad: el repintado cambia de nombre cada vez para que nadie se quede con el viejo en memoria"""
    if not theme.startswith(AUTO):
        return theme
    try:
        return os.readlink(f"{homes(paths)[0]}/{MINE}")
    except OSError:
        return ""


def tint(paths, theme, j):
    """repinta y cambia de carpeta; devuelve su nombre. Las tres rutas se anotan una vez, para quitarlas al restaurar"""
    c, top, new = family(theme), homes(paths)[0], tones(paths)
    if not c:
        raise ValueError(T("No se encuentra ese puntero"))
    mark = " ".join((theme, *new))
    now = real(paths, theme)
    if now and tools.read(f"{top}/{now}/de") == mark:
        return now
    to = f"{MINE}-B" if now == f"{MINE}-A" else f"{MINE}-A"
    for n in (to, MINE):        # antes de crear nada: así se sabe qué carpetas no estaban
        j.note("tree", f"{top}/{n}", generated=True)
    os.makedirs(top, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=top, prefix=".mosaiku-") as d:
        Box(archive(paths, c), c["dir"]).unpack(f"{d}/t", MINE, lambda b: repaint(b, c["dot"], new))
        with open(f"{d}/t/de", "w") as f:
            f.write(mark)
        swap(f"{d}/t", f"{top}/{to}")
        os.symlink(to, f"{d}/l")
        os.replace(f"{d}/l", f"{top}/{MINE}")
    return to


def retint(paths):
    """cambió el tema: si el puntero lo sigue, se repinta"""
    s = settings.load(paths)
    if not s["cursor"]["theme"].startswith(AUTO):
        return 0
    j = Journal(paths, "runtime")
    try:
        tint(paths, s["cursor"]["theme"], j)
    except BAD:
        return 1
    apply(paths, s, j)
    return 0


# ---------------------------------------------------------------- muestras
def frame(raw, want=64):
    """el primer dibujo de un archivo Xcursor, en el tamaño más cercano: (ancho, alto, RGBA)"""
    if raw[:4] != b"Xcur":
        return None
    head, _, n = struct.unpack_from("<III", raw, 4)
    toc = [struct.unpack_from("<III", raw, head + 12 * i) for i in range(min(n, 4096))]
    pics = [(abs(size - want), i, at) for i, (kind, size, at) in enumerate(toc) if kind == 0xFFFD0002]
    if not pics:
        return None
    at = min(pics)[2]
    size, _, _, _, w, h = struct.unpack_from("<IIIIII", raw, at)
    if not (0 < w <= 512 and 0 < h <= 512) or at + size + w * h * 4 > len(raw):
        return None
    px = bytearray(w * h * 4)
    for i, v in enumerate(struct.unpack_from(f"<{w * h}I", raw, at + size)):
        a = v >> 24
        if a:       # viene con el color ya multiplicado por la opacidad
            px[i * 4:i * 4 + 4] = bytes((min(255, (v >> 16 & 255) * 255 // a), min(255, (v >> 8 & 255) * 255 // a), min(255, (v & 255) * 255 // a), a))
    return w, h, bytes(px)


def png(w, h, px):
    part = lambda k, d: struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d))
    rows = b"".join(b"\0" + px[y * w * 4:(y + 1) * w * 4] for y in range(h))
    return b"\x89PNG\r\n\x1a\n" + part(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + part(b"IDAT", zlib.compress(rows, 6)) + part(b"IEND", b"")


def sample(paths, theme, fetch=True):
    """las tres muestras de un tema, como archivos PNG; None si no se pueden sacar"""
    auto = family(theme) if theme.startswith(AUTO) else None
    d = f"{paths.cache}/cursors/{hashlib.md5(' '.join((theme, *(tones(paths) if auto else ()))).encode()).hexdigest()}"
    out = [f"{d}-{i}.png" for i in range(3)]
    if all(map(os.path.exists, out)):
        return out
    here, c = "" if auto else where(paths, theme), auto or find(theme)
    if here:
        def read(names):
            for n in names:
                try:
                    with open(f"{here}/cursors/{n}", "rb") as f:
                        return f.read()
                except OSError:
                    pass
            return b""
    elif c and fetch:
        read = Box(archive(paths, c), c["dir"]).read
    else:
        return None
    pics = [frame(repaint(read(names), c["dot"], tones(paths)) if auto else read(names)) for names in SHOW]
    if not pics[0]:
        return None
    os.makedirs(os.path.dirname(d), exist_ok=True)
    for f, p in zip(out, pics):
        with open(f, "wb") as h:
            h.write(png(*(p or (1, 1, b"\0\0\0\0"))))
    return out


# ---------------------------------------------------------------- lo que pide la interfaz
say = tools.emit


def current(paths):
    s = settings.load(paths)["cursor"]["theme"]
    if s:
        return s
    try:
        r = subprocess.run(["gsettings", "get", "org.gnome.desktop.interface", "cursor-theme"], capture_output=True, text=True, timeout=5).stdout.strip().strip("'")
    except (OSError, subprocess.TimeoutExpired):
        r = ""
    return r if where(paths, r) and r != "default" else "Adwaita"


def show(paths, only=""):
    """primero la lista; después, una línea por muestra según llega"""
    fam, known = catalog(), {c["theme"] for f in catalog() for c in f["colors"]}
    if only:
        jobs = [only]
    else:
        more = sorted({n for d in homes(paths) if os.path.isdir(d) for n in os.listdir(d) if n not in known and n != "default" and not n.startswith((MINE, ".")) and re.fullmatch(NAME, n) and os.path.isdir(f"{d}/{n}/cursors")})
        now = current(paths)
        say({"now": now, "have": [t for t in known if where(paths, t)], "more": more, "families": [{"id": f["id"], "name": f["name"], "repo": f["repo"], "license": f["license"],
             "colors": [{"theme": AUTO + f["id"], "en": "Theme colors", "es": "Los del tema", "dot": tones(paths), "size": 0}, *({k: c[k] for k in ("theme", "en", "es", "dot", "size")} for c in f["colors"])]} for f in fam]})
        # de cada familia, el color puesto o el primero
        jobs = [*more, *(now if now == AUTO + f["id"] else next((c["theme"] for c in f["colors"] if c["theme"] == now), f["colors"][0]["theme"]) for f in fam)]

    def one(t):
        try:
            r = sample(paths, t)
        except BAD:
            r = None
        say({"theme": t, "pics": r or []})
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(one, jobs))
    return 0


def put(paths, theme, size=None):
    """instala el tema si hace falta y lo pone en todas partes"""
    size = max(16, min(96, int(size or settings.load(paths)["cursor"]["size"])))
    j = Journal(paths, "runtime")
    try:
        if theme.startswith(AUTO):
            tint(paths, theme, j)
        elif not where(paths, theme):
            c = find(theme)
            if not c:
                raise ValueError(T("No se encuentra ese puntero"))
            with tempfile.TemporaryDirectory() as d:
                Box(archive(paths, c), c["dir"]).unpack(f"{d}/t", theme)
                if not any(os.path.exists(f"{d}/t/cursors/{n}") for n in SHOW[0]):
                    raise ValueError(T("La descarga no es la esperada"))
                j.replace_tree(f"{d}/t", f"{homes(paths)[0]}/{theme}")
    except BAD as e:
        say({"error": str(e) if type(e) is ValueError and "http" not in str(e) else T("No se pudo descargar. Revisa la conexión")})
        return 1
    settings.update(paths, cursor__theme=theme, cursor__size=size)
    apply(paths, settings.load(paths), j)
    # las apps que se abran desde ahora lo leen del entorno
    if hypr.write(paths, settings.load(paths)):
        hypr.apply_live(paths, settings.load(paths))
    say({"ok": theme})
    return 0


def apply(paths, s, j=None):
    """en vivo: Hyprland y las apps de GTK. Lo que ya estaba abierto con XWayland lo toma al reabrirse"""
    c = s["cursor"]
    if not c["theme"] or not where(paths, c["theme"]):
        return
    if os.environ.get("DBUS_SESSION_BUS_ADDRESS") and shutil.which("gsettings"):
        j = j or Journal(paths, "runtime")
        j.gsetting("org.gnome.desktop.interface", "cursor-theme", real(paths, c["theme"]))
        j.gsetting("org.gnome.desktop.interface", "cursor-size", str(c["size"]))
    if hypr.running():
        hypr.hyprctl("setcursor", real(paths, c["theme"]), str(c["size"]))


def main(paths, args):
    do, *a = args or ["show"]
    if do == "show":
        return show(paths, a[0] if a else "")
    if do == "tint":
        return retint(paths)
    if do == "put" and a:
        return put(paths, *a[:2])
    return 2
