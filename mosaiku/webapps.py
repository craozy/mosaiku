"""Aplicaciones web: una página en su propia ventana, con su icono en el lanzador y en el dock, dentro del Zen de siempre.

La ventana la abre el propio Zen (config/zen/webapps.sys.mjs), en el mismo perfil: con las sesiones iniciadas y los complementos.
La lista está en ~/.config/mosaiku/webapps.json; de cada una hay un .desktop y un icono.
"""
import hashlib
import html.parser
import json
import os
import re
import shutil
import sqlite3
import subprocess
import tempfile
import time
import unicodedata
import urllib.error
import urllib.parse
import urllib.request

from .i18n import T

# los sitios dan la página de siempre a un navegador, y a veces nada a lo demás
UA = {"User-Agent": "Mozilla/5.0 (X11; Linux x86_64; rv:140.0) Gecko/20100101 Firefox/140.0", "Accept-Language": "es,en;q=0.7",
      "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8", "Sec-Fetch-Dest": "document", "Sec-Fetch-Mode": "navigate", "Sec-Fetch-Site": "none", "Sec-Fetch-User": "?1", "Upgrade-Insecure-Requests": "1"}
SIZE = 256


class Bad(Exception):
    pass


def book(p):
    return f"{p.conf}/webapps.json"


def load(p):
    """{nombre corto: {name, url}}, en el orden en que se añadieron"""
    try:
        with open(book(p)) as f:
            d = json.load(f)
        return {k: {"name": str(v["name"]), "url": str(v["url"]), "px": v["px"] if isinstance(v.get("px"), int) else 0, "pic": v["pic"] if re.fullmatch(r"[a-z0-9-]{1,60}\.png", str(v.get("pic"))) else f"{k}.png"}
                for k, v in d.items() if re.fullmatch(r"[a-z0-9-]{1,40}", k) and address(v["url"])}
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        return {}


def table(p):
    """lo que lee Zen"""
    return json.dumps({k: {"name": a["name"], "url": a["url"]} for k, a in load(p).items()}, ensure_ascii=False, indent=1) + "\n"


def address(text):
    """una dirección web entera a partir de lo que se escriba; "" si no lo es"""
    t = str(text).strip()
    if not t or re.search(r"[\s\x00-\x1f\x7f\"'<>\\`]", t):
        return ""
    if not re.match(r"[a-z][a-z0-9+.-]*://", t, re.I):
        t = "https://" + t
    try:
        u = urllib.parse.urlsplit(t)
        host = u.hostname or ""
        host.encode("idna")
        u.port
    except (ValueError, UnicodeError):
        return ""
    if u.scheme.lower() not in ("http", "https") or u.username or not host or not ("." in host or host == "localhost" or ":" in host):
        return ""
    return urllib.parse.urlunsplit((u.scheme.lower(), u.netloc.lower(), u.path or "/", u.query, u.fragment))


# ---------------------------------------------------------------- lo que dice el sitio de sí mismo
class Head(html.parser.HTMLParser):
    def __init__(self):
        super().__init__()
        self.title, self.meta, self.icons, self.manifest, self.on = "", {}, [], "", False

    def handle_starttag(self, tag, attrs):
        a = {k: v or "" for k, v in attrs}
        if tag == "title":
            self.on = not self.title
        elif tag == "meta":
            self.meta.setdefault((a.get("property") or a.get("name") or "").lower(), a.get("content", ""))
        elif tag == "link" and a.get("href"):
            rel = a.get("rel", "").lower().split()
            if "manifest" in rel:
                self.manifest = self.manifest or a["href"]
            elif "icon" in rel or "apple-touch-icon" in rel or "apple-touch-icon-precomposed" in rel:
                self.icons.append((side(a.get("sizes", "")) or (180 if rel != ["icon"] and "shortcut" not in rel else 32), a["href"]))

    def handle_endtag(self, tag):
        if tag == "title":
            self.on = False

    def handle_data(self, data):
        if self.on:
            self.title += data


def side(sizes):
    """el lado de «192x192 512x512»; «any», un dibujo que sirve a cualquier tamaño"""
    if "any" in str(sizes).lower():
        return SIZE
    return max((int(x) for x in re.findall(r"(\d{1,4})x\d", str(sizes))), default=0)


def fetch(url, most, timeout=10):
    """(contenido, dirección final); solo páginas web y hasta un tope"""
    if not address(url):
        raise ValueError(url)
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=timeout) as r:
        if not address(r.url):
            raise ValueError(r.url)
        b = r.read(most + 1)
        if len(b) > most:
            raise ValueError("demasiado grande")
        return b, r.url


def about(url):
    """(nombre, [iconos, el mejor primero]) de una página; lo que no se pueda saber, vacío"""
    own = [urllib.parse.urljoin(url, x) for x in ("/apple-touch-icon.png", "/favicon.ico")]
    try:
        b, base = fetch(url, 3 << 20)
    except (OSError, ValueError):
        # pide entrar, o no se deja leer: su portada suele decir lo mismo, y el favicon del sitio está donde siempre
        top = urllib.parse.urljoin(url, "/")
        return about(top) if top != url else ("", own)
    h = Head()
    try:
        h.feed(b.decode("utf-8", errors="replace"))
    except Exception:           # una página puede venir como sea
        pass
    name, icons = h.meta.get("application-name") or h.meta.get("apple-mobile-web-app-title") or h.meta.get("og:site_name") or "", list(h.icons)
    if h.manifest:
        try:
            m, at = fetch(urllib.parse.urljoin(base, h.manifest), 1 << 20)
            m = json.loads(m)
            name = str(m.get("short_name") or m.get("name") or name)
            for i in m.get("icons") or []:
                # los «maskable» llevan margen de sobra y los «monochrome» son una silueta
                if "any" in str(i.get("purpose") or "any"):
                    icons.append((side(i.get("sizes", "")) or 64, urllib.parse.urljoin(at, i["src"])))
        except (OSError, ValueError, KeyError, TypeError, AttributeError):
            pass
    # el primero que llega al tamaño; de los que no, el mayor
    icons = sorted(((n, urllib.parse.urljoin(base, i)) for n, i in icons), key=lambda x: (x[0] < SIZE, x[0] if x[0] >= SIZE else -x[0]))
    icons = [i for _, i in icons]
    # Gmail o Calendar mandan a la página de entrar de otro sitio: lo que diga esa no es suyo
    away = urllib.parse.urlsplit(base).hostname != urllib.parse.urlsplit(url).hostname and domain(base) == domain(url)
    if away and re.search(r"(?i)sign-?in|login|auth|accounts?\.", base):
        return "", own
    return clean(name) or clean(re.split(r"\s+[|·–—-]\s+", h.title.strip())[0]), icons[:4] + own


def domain(url):
    return ".".join((urllib.parse.urlsplit(url).hostname or "").split(".")[-2:])


def called(url):
    """un nombre sacado de la dirección: «web.whatsapp.com» es Whatsapp, no «Web»"""
    h = (urllib.parse.urlsplit(url).hostname or "").split(".")
    while len(h) > 2 and h[0] in ("www", "web", "app", "open", "m", "my", "go"):
        h = h[1:]
    return h[0].capitalize()


def clean(name):
    return re.sub(r"[\x00-\x1f\x7f]+|\s+", " ", str(name)).strip()[:40].strip()


KIND = ((b"\x89PNG", "png"), (b"\xff\xd8\xff", "jpg"), (b"GIF8", "gif"), (b"\x00\x00\x01\x00", "ico"))


def kind(b):
    """el formato por su contenido: a magick se le dice cuál es, y nunca lo adivina él"""
    for m, k in KIND:
        if b.startswith(m):
            return k
    if b[:4] == b"RIFF" and b[8:12] == b"WEBP":
        return "webp"
    return "svg" if re.match(rb"\s*(<\?xml[^>]*>\s*)?(<!--.*?-->\s*)*(<!DOCTYPE svg[^>]*>\s*)?<svg[\s>]", b[:4096], re.S) else ""


def picture(b, to):
    """deja en `to` un PNG cuadrado con esa imagen; devuelve su lado de verdad, o 0 si no se puede"""
    k = kind(b)
    if not k or not shutil.which("magick"):
        return 0
    with tempfile.TemporaryDirectory() as d:
        src = f"{d}/icono.{k}"
        with open(src, "wb") as f:
            f.write(b)
        if k == "svg":
            # con rsvg y no con magick, que en un SVG sigue enlaces a otros archivos
            if not shutil.which("rsvg-convert") or subprocess.run(["rsvg-convert", "-w", str(SIZE), "-h", str(SIZE), "-a", "-o", f"{d}/icono.png", src], capture_output=True).returncode:
                return 0
            k, src = "png", f"{d}/icono.png"
        elif k == "ico":        # trae varios: el mayor
            r = subprocess.run(["magick", "identify", "-format", "%w %p\n", "ico:" + src], capture_output=True, text=True).stdout.split("\n")
            n = max((tuple(map(int, x.split())) for x in r if re.fullmatch(r"\d+ \d+", x)), default=(0, 0))[1]
            src += f"[{n}]"
        elif k in ("gif", "webp"):
            src += "[0]"
        # la medida, y si las esquinas están llenas: uno cuadrado se redondea para que haga juego con los demás
        r = subprocess.run(["magick", "identify", "-format", "%w %h %[fx:p{1,1}.a*p{w-2,1}.a*p{1,h-2}.a*p{w-2,h-2}.a]", f"{k}:{src}"], capture_output=True, text=True, timeout=30).stdout.split()
        if len(r) != 3 or not r[0].isdigit() or not r[1].isdigit() or max(int(r[0]), int(r[1])) > 4096:
            return 0
        full = r[2] == "1" and r[0] == r[1]
        cut = ["(", "-size", f"{SIZE}x{SIZE}", "xc:none", "-fill", "white", "-draw", f"roundrectangle 0,0 {SIZE - 1},{SIZE - 1} 56,56", ")", "-compose", "DstIn", "-composite"] if full else []
        done = subprocess.run(["magick", f"{k}:{src}", "-background", "none", "-resize", f"{SIZE}x{SIZE}", "-gravity", "center", "-extent", f"{SIZE}x{SIZE}", *cut, "png32:" + f"{d}/listo.png"], capture_output=True, timeout=30)
        if done.returncode or not os.path.exists(f"{d}/listo.png"):
            return 0
        shutil.copyfile(f"{d}/listo.png", to)
    return min(int(r[0]), int(r[1]))


def letter(name, to):
    """sin icono: su inicial sobre un color suyo, siempre el mismo"""
    hue = hashlib.md5(name.encode()).digest()[0] * 360 // 256
    ch = next((c for c in name if c.isalnum()), "?").upper()
    from .paths import REPO
    subprocess.run(["magick", "-size", f"{SIZE}x{SIZE}", "xc:none", "-fill", f"hsl({hue},45%,42%)", "-draw", f"roundrectangle 0,0 {SIZE - 1},{SIZE - 1} 56,56", "-fill", "white", "-font", f"{REPO}/assets/fonts/GoogleSansFlex.ttf",
                    "-pointsize", "150", "-gravity", "center", "-annotate", "0", ch, "png32:" + to], capture_output=True)


# ---------------------------------------------------------------- crear, quitar y abrir
def slug(name, taken):
    s = re.sub("[^a-z0-9]+", "-", unicodedata.normalize("NFKD", name).encode("ascii", "ignore").decode().lower()).strip("-")[:30].strip("-") or "app"
    n, out = 1, s
    while out in taken:
        n += 1
        out = f"{s}-{n}"
    return out


def kept(p, url):
    """los favicons que Zen ya guardó de ese sitio, el mayor primero: también los de páginas en las que hay que entrar. Se lee una copia"""
    from . import theme
    at, host = theme.zen_profile(p), urllib.parse.urlsplit(url).hostname or ""
    if not at or not os.path.isfile(f"{at}/favicons.sqlite"):
        return []
    with tempfile.TemporaryDirectory() as d:
        try:
            for x in ("", "-wal"):          # con Zen abierto, lo último está en el -wal
                if os.path.isfile(f"{at}/favicons.sqlite{x}"):
                    shutil.copyfile(f"{at}/favicons.sqlite{x}", f"{d}/f.sqlite{x}")
            db = sqlite3.connect(f"{d}/f.sqlite")
            try:
                rows = db.execute("SELECT p.page_url, i.width, i.data FROM moz_icons i JOIN moz_icons_to_pages x ON x.icon_id = i.id JOIN moz_pages_w_icons p ON p.id = x.page_id WHERE p.page_url LIKE ? AND length(i.data) < 4000000 ORDER BY i.width DESC LIMIT 60",
                                  (f"http%://{host}/%",)).fetchall()
            finally:
                db.close()
        except (OSError, sqlite3.Error):
            return []
    out = []
    for page, _, data in rows:
        if isinstance(data, bytes) and data not in out and urllib.parse.urlsplit(page).hostname == host:
            out.append(data)
    return out[:4]


def dress(p, k, app, icons):
    """le pone el mejor icono que encuentre: los del sitio y, si no bastan, los que Zen conoce. Si no mejora el que hay, lo deja"""
    top = f"{p.data}/webapps"
    os.makedirs(top, exist_ok=True)
    best, new = app.get("px", 0), f"{top}/.{k}.nuevo.png"

    def found():
        for i in icons:
            try:
                yield fetch(i, 4 << 20)[0]
            except (OSError, ValueError):
                continue
        yield from kept(p, app["url"])[:2]
    good = ""
    for data in found():
        if best >= 128:         # de sobra para el dock
            break
        try:
            px = picture(data, new)
        except (OSError, subprocess.TimeoutExpired):
            continue
        if px > best and px >= 16:
            best = px
            good = f"{top}/.{k}.mejor.png"
            os.replace(new, good)
    if not good and not (app.get("pic") and os.path.exists(f"{top}/{app['pic']}")):
        good = f"{top}/.{k}.mejor.png"
        letter(app["name"], good)
    if good and os.path.exists(good):
        # con otro nombre cada vez: el lanzador y el dock recuerdan la imagen por su ruta
        with open(good, "rb") as f:
            pic = f"{k}-{hashlib.md5(f.read()).hexdigest()[:6]}.png"
        os.replace(good, f"{top}/{pic}")
        if app.get("pic") and app["pic"] != pic and os.path.exists(f"{top}/{app['pic']}"):
            os.remove(f"{top}/{app['pic']}")
        app["pic"] = pic
    if os.path.exists(new):
        os.remove(new)
    app["px"] = best
    return app


def entry(p, k, app):
    esc = lambda s: s.replace("\\", "\\\\")
    return (f"[Desktop Entry]\nType=Application\nName={esc(app['name'])}\nComment={esc(urllib.parse.urlsplit(app['url']).hostname or '')}\nExec=\"{p.bin}/mosaiku\" webapp open {k}\nIcon={icon(p, app)}\n"
            f"StartupWMClass=mosaiku-{k}\nCategories=Network;WebApp;\nStartupNotify=false\nTerminal=false\n")


def icon(p, app):
    return f"{p.data}/webapps/{app['pic']}"


def desktop(p, k):
    return f"{p.home}/.local/share/applications/mosaiku-{k}.desktop"


def save(p, d):
    from . import theme
    from .journal import Journal
    theme.save_json(book(p), d)
    at = theme.zen_profile(p)
    if at and os.path.isdir(f"{at}/chrome/mosaiku"):        # sin él, lo pondrá el tema la primera vez que Zen tenga perfil
        Journal(p, "runtime").write(f"{at}/chrome/mosaiku/webapps.json", table(p), generated=True)


def add(p, url, name=""):
    from .journal import Journal
    u = address(url)
    if not u:
        raise Bad(T("Eso no es una dirección web"))
    d = load(p)
    for k, a in d.items():
        if a["url"] == u:
            raise Bad(T("Ya la tienes: %1", a["name"]))
    said, icons = about(u)
    name = clean(name) or said or called(u)
    k = slug(name, d)
    d[k] = dress(p, k, {"name": name, "url": u, "px": 0}, icons)
    save(p, d)
    Journal(p, "runtime").write(desktop(p, k), entry(p, k, d[k]), 0o644, generated=True)
    return {"id": k, **d[k], "icon": icon(p, d[k])}


def again(p, k, wait=0):
    """vuelve a buscarle el icono; con `wait`, da tiempo a que Zen abra la página y guarde el suyo"""
    from .journal import Journal
    time.sleep(wait)
    d = load(p)
    if k not in d:
        raise Bad(T("Esa app ya no está"))
    was = dict(d[k])
    new = dress(p, k, d[k], about(d[k]["url"])[1])
    now = load(p)               # entretanto pudo cambiar de nombre o irse
    if k in now and new != was:
        now[k].update(px=new["px"], pic=new["pic"])
        save(p, now)
        Journal(p, "runtime").write(desktop(p, k), entry(p, k, now[k]), 0o644, generated=True)
    return {"id": k, "better": new["pic"] != was["pic"]}


def drop(p, k):
    d = load(p)
    if k not in d:
        raise Bad(T("Esa app ya no está"))
    pic = icon(p, d.pop(k))
    save(p, d)
    for f in (desktop(p, k), pic):
        if os.path.lexists(f):
            os.remove(f)
    return {"id": k}


def rename(p, k, name):
    from .journal import Journal
    d, name = load(p), clean(name)
    if k not in d or not name:
        raise Bad(T("Esa app ya no está") if k not in d else T("Escribe un nombre"))
    d[k]["name"] = name         # el nombre corto no cambia: es el de la ventana y el del dock
    save(p, d)
    Journal(p, "runtime").write(desktop(p, k), entry(p, k, d[k]), 0o644, generated=True)
    return {"id": k, **d[k]}


def zen(p):
    """el programa de Zen, o "" """
    from . import apps
    top = apps.zen_dir(p)
    return next((f for f in ([f"{p.sys(top)}/zen-bin", f"{p.sys(top)}/zen"] if top else []) if os.access(f, os.X_OK)), "") or shutil.which("zen-browser") or ""


def ready(p):
    """si el Zen que va a contestar entiende la orden. Uno abierto desde antes de tener esto, no: hay que reiniciarlo una vez"""
    from . import apps, theme
    from .shellctl import procs
    at, top = theme.zen_profile(p), apps.zen_dir(p)
    if not at or not top or not os.path.exists(f"{at}/chrome/mosaiku/webapps.sys.mjs") or not os.path.exists(f"{p.sys(top)}/mosaiku.js"):
        return False
    running = {str(pid) for n in ("zen-bin", "zen") for pid, _ in procs(n)}
    try:
        with open(f"{at}/chrome/mosaiku/webapps.pid") as f:
            return not running or f.read().strip() in running
    except OSError:
        return not running


def open_(p, k):
    from . import hypr
    from .shellctl import spawn
    app = load(p).get(k)
    if not app:
        raise Bad(T("Esa app ya no está"))
    # ya abierta: se va a ella, como cualquier otra app
    for w in hypr.ask("clients") or []:
        if w.get("class") == f"mosaiku-{k}":
            hypr.hyprctl("dispatch", f"hl.dsp.focus({{ window = \"address:{w['address']}\" }})")
            return {"id": k, "how": "focus"}
    if app["px"] < 48 and os.path.exists(f"{p.bin}/mosaiku"):       # se quedó sin uno bueno: en cuanto Zen la muestre, tendrá el suyo
        spawn([f"{p.bin}/mosaiku", "webapp", "icon", k, "--later"])
    z = zen(p)
    if not z:
        spawn(["xdg-open", app["url"]])
        return {"id": k, "how": "browser"}
    if ready(p):
        spawn([z, "-mosaiku-app", k])
        return {"id": k, "how": "app"}
    spawn([z, "--new-window", app["url"]])
    return {"id": k, "how": "window"}


def main(p, args):
    what, rest = (args[0], args[1:]) if args else ("list", [])
    try:
        if what == "list":
            r = {"apps": [{"id": k, **a, "icon": icon(p, a)} for k, a in load(p).items()], "zen": bool(zen(p)), "ready": ready(p)}
        elif what == "add" and rest:
            r = add(p, rest[0], " ".join(rest[1:]))
        elif what == "remove" and len(rest) == 1:
            r = drop(p, rest[0])
        elif what == "icon" and rest:
            r = again(p, rest[0], 25 if rest[1:] == ["--later"] else 0)
        elif what == "rename" and len(rest) > 1:
            r = rename(p, rest[0], " ".join(rest[1:]))
        elif what == "open" and len(rest) == 1:
            r = open_(p, rest[0])
            if r["how"] == "window":
                from .tools import notify
                notify(T("Reinicia Zen una vez"), T("Está abierto desde antes de tener las apps web: por ahora se abre como una ventana normal"))
        else:
            return 2
    except Bad as e:
        r = {"error": str(e)}
    print(json.dumps(r, ensure_ascii=False))
    return 1 if "error" in r else 0
