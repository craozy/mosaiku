"""Fondos de wallhaven.cc: buscar los que llenan una pantalla y traer el elegido. Solo contenido apto para todos (purity=100), sin cuenta."""
import http.client
import json
import os
import queue
import re
import shutil
import socket
import ssl
import threading
import urllib.error
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor

from . import hypr
from .i18n import T
from .theme import prune
from .tools import UA, emit, out

API = "https://wallhaven.cc/api/v1/search?"
RATIOS = ("16x9", "16x10", "21x9", "32x9", "48x9", "3x2", "4x3", "5x4", "1x1", "9x16", "10x16", "9x18")
BIG = 150 << 20


def screen(name=""):
    """los píxeles de verdad de una pantalla, ya girada"""
    ms = [m for m in hypr.monitors() if m["enabled"]]
    m = next((m for m in ms if m["name"] == name), None) or max(ms, key=lambda m: m["width"] * m["height"], default=None)
    if not m:
        return 1920, 1080
    return (m["height"], m["width"]) if m["transform"] % 2 else (m["width"], m["height"])


def ratio(w, h):
    """la proporción de la web que más se parece; "" si ninguna: entonces manda solo el tamaño"""
    far = lambda r: abs(int(r.split("x")[0]) / int(r.split("x")[1]) / (w / h) - 1)
    best = min(RATIOS, key=far)
    return best if far(best) < .05 else ""


def query(text, page, w, h):
    q = {"purity": "100", "categories": "111", "atleast": f"{w}x{h}", "page": page, "sorting": "relevance" if text else "toplist"}
    if text:
        q["q"] = text
    else:
        q["topRange"] = "1M"
    if ratio(w, h):
        q["ratios"] = ratio(w, h)
    return API + urllib.parse.urlencode(q)


def ours(url, host):
    """solo se descarga de la propia web, venga lo que venga en la respuesta"""
    u = urllib.parse.urlsplit(url or "")
    return u.scheme == "https" and u.hostname == host


# ---- red. Hay DNS que pierden consultas, sobre todo si van varias a la vez, y cada pérdida son cinco segundos parados:
# se pregunta una vez por servidor (con otra de repuesto si calla) y las conexiones se reutilizan
def address(host, patience=.35, tries=4, ask=socket.getaddrinfo):
    got = queue.Queue()

    def one():
        try:
            got.put(ask(host, 443, 0, socket.SOCK_STREAM))
        except OSError as e:
            got.put(e)
    for i in range(tries):
        threading.Thread(target=one, daemon=True).start()
        try:
            r = got.get(timeout=patience if i < tries - 1 else 10)
        except queue.Empty:
            continue
        if isinstance(r, OSError):
            raise r
        return [x[4][:2] for x in r]
    raise TimeoutError(host)


class Line(http.client.HTTPSConnection):
    """una conexión con las direcciones ya sabidas"""
    def __init__(self, host, spots, ctx):
        super().__init__(host, timeout=15, context=ctx)
        self.spots, self.ctx = spots, ctx

    def connect(self):
        for i, at in enumerate(self.spots):
            try:
                s = socket.create_connection(at, 4)
                break
            except OSError:
                if i == len(self.spots) - 1:
                    raise
        s.settimeout(self.timeout)
        self.sock = self.ctx.wrap_socket(s, server_hostname=self.host)


class Web:
    """las conexiones abiertas con un servidor; con un proxy de por medio, lo de siempre (urllib)"""
    def __init__(self, host):
        self.host, self.free, self.ctx = host, queue.LifoQueue(), ssl.create_default_context()
        self.spots = None if urllib.request.getproxies().get("https") else address(host)

    def open(self, url):
        """(respuesta, soltar)"""
        if self.spots is None:
            r = urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=20)
            return r, r.close
        u = urllib.parse.urlsplit(url)
        for again in (True, False):
            try:
                c, old = self.free.get_nowait(), True
            except queue.Empty:
                c, old = Line(self.host, self.spots, self.ctx), False
            try:
                c.request("GET", u.path + ("?" + u.query if u.query else ""), headers=UA)
                r = c.getresponse()
                break
            except (OSError, http.client.HTTPException):
                c.close()           # la había cerrado el servidor: otra nueva
                if not (old and again):
                    raise
        if r.status != 200:
            c.close()
            raise urllib.error.HTTPError(url, r.status, r.reason, r.headers, None)
        return r, lambda: self.free.put(c) if r.isclosed() else c.close()


def fetch(url):
    r, done = Web(urllib.parse.urlsplit(url).hostname).open(url)
    try:
        return json.load(r)
    finally:
        done()


def save(url, path, limit=BIG, web=None):
    """a un lado y de golpe: a medias no queda nada"""
    tmp = f"{path}.{os.getpid()}.parte"
    r, done = (web or Web(urllib.parse.urlsplit(url).hostname)).open(url)
    try:
        with open(tmp, "wb") as f:
            if int(r.headers.get("Content-Length") or 0) > limit or not r.headers.get("Content-Type", "").startswith("image/"):
                raise ValueError(url)
            shutil.copyfileobj(r, f, 1 << 18)
        os.replace(tmp, path)
    finally:
        done()
        if os.path.exists(tmp):
            os.remove(tmp)


def why(e):
    if isinstance(e, urllib.error.HTTPError) and e.code == 429:
        return T("Demasiadas búsquedas seguidas. Espera un minuto")
    return T("No se pudo llegar a wallhaven.cc")


def search(p, text="", page="1", name=""):
    """una página de resultados. Primero la lista, en cuanto se sabe; luego una línea por miniatura según llega ({"got": id})"""
    w, h = screen(name)
    d = f"{p.cache}/wallhaven"
    say = emit
    warm = {}       # mientras la web busca, se va preguntando por el servidor de las miniaturas

    def ahead():
        try:
            warm["web"] = Web("th.wallhaven.cc")
        except OSError as e:
            warm["bad"] = e
    t = threading.Thread(target=ahead, daemon=True)
    t.start()
    try:
        r = fetch(query(text.strip(), max(1, int(page)), w, h))
        rows = [x for x in r["data"] if re.fullmatch(r"\w+", x["id"]) and ours(x["path"], "w.wallhaven.cc") and ours(x["thumbs"]["large"], "th.wallhaven.cc")]
        last = int(r["meta"]["last_page"])
    except (OSError, ValueError, KeyError, TypeError, http.client.HTTPException) as e:
        say({"error": why(e)})
        return 1
    os.makedirs(d, exist_ok=True)
    file = lambda x: f"{d}/{x['id']}.jpg"
    here = {x["id"] for x in rows if os.path.exists(file(x))}
    say({"list": [{"path": file(x), "id": x["id"], "url": x["path"], "res": x["resolution"].replace("x", " × "), "size": x["file_size"], "got": x["id"] in here} for x in rows],
         "more": int(page) < last, "screen": f"{w} × {h}"})
    for x in rows:
        if x["id"] in here:
            os.utime(file(x))

    def thumb(x):
        try:
            save(x["thumbs"]["large"], file(x), web=warm["web"])
            say({"got": x["id"]})
        except (OSError, ValueError, KeyError, http.client.HTTPException):
            say({"lost": x["id"]})
    t.join()
    with ThreadPoolExecutor(6) as pool:
        list(pool.map(thumb, [x for x in rows if x["id"] not in here]))
    prune(d, 240)
    return 0


def folder():
    base = out("xdg-user-dir", "PICTURES").strip()
    return os.path.join(base if base and base != os.path.expanduser("~") else os.path.expanduser("~/Pictures"), "Wallhaven")


def get(p, id_, url):
    """el fondo entero, a Imágenes/Wallhaven: desde ahí sale también en «Míos»"""
    ext = os.path.splitext(urllib.parse.urlsplit(url).path)[1].lower()
    if not re.fullmatch(r"\w+", id_) or not ours(url, "w.wallhaven.cc") or ext not in (".jpg", ".jpeg", ".png", ".webp"):
        print(json.dumps({"error": why(None)}))
        return 1
    f = f"{folder()}/wallhaven-{id_}{ext}"
    try:
        if not os.path.exists(f):
            os.makedirs(os.path.dirname(f), exist_ok=True)
            save(url, f)
    except (OSError, ValueError, http.client.HTTPException) as e:
        print(json.dumps({"error": why(e)}))
        return 1
    print(json.dumps({"path": f}))
    return 0
