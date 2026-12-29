"""Paquetes desde el lanzador: buscar (repositorios oficiales y luego AUR), mirar e instalar.

Quien instala es un proceso suelto con su propia terminal: ni cerrar el lanzador ni reiniciar la interfaz corta a pacman a medias.
Habla por un zócalo que solo abre la persona. La contraseña la pide sudo con su propio mecanismo (sudo -A): pasa del zócalo
a sudo, no va en ninguna orden y no se guarda ni se anota.
"""
import http.client
import json
import os
import pty
import re
import selectors
import signal
import socket
import subprocess
import sys
import threading
import time
import urllib.parse

from .i18n import T
from .paths import REPO
from .tools import desktop_exec, have, notify, read

NAME = r"[A-Za-z0-9_@+][A-Za-z0-9_@+.\-]*"
MOST = 25
C = {**os.environ, "LC_ALL": "C"}


def out(*cmd, env=C):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, env=env, stdin=subprocess.DEVNULL, timeout=20).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


def say(d):
    print(json.dumps(d), flush=True)


# ---------------------------------------------------------------- buscar
def rank(rows, words):
    """primero el que se llama así, luego los que empiezan así, los que lo llevan en el nombre y los que solo lo mencionan"""
    q = "-".join(words)

    def key(x):
        n = x["name"].lower()
        return (0 if n == q else 1 if n.startswith(q) else 2 if all(w in n for w in words) else 3, -x.get("pop", 0), len(n), n)
    return sorted(rows, key=key)[:MOST]


def official(words):
    rows, lines = [], out("pacman", "-Ss", "--", *map(re.escape, words)).splitlines()
    for head, desc in zip(lines[::2], lines[1::2]):
        m = re.match(rf"(\S+)/({NAME}) (\S+)(.*)", head)
        if m:
            rows.append({"name": m[2], "ver": m[3], "desc": desc.strip(), "src": m[1], "got": "[installed" in m[4]})
    return rank(rows, words)


def aur(words):
    from .wallhaven import fetch
    r = fetch("https://aur.archlinux.org/rpc/v5/search/" + urllib.parse.quote(max(words, key=len), safe="") + "?by=name-desc")
    if r.get("type") == "error":
        raise ValueError(r.get("error"))
    mine = {x.split()[0] for x in out("pacman", "-Qm").splitlines() if x}
    rows = [{"name": x["Name"], "ver": x["Version"], "desc": x.get("Description") or "", "src": "aur", "got": x["Name"] in mine, "votes": x["NumVotes"], "pop": x["Popularity"],
             "who": x.get("Maintainer") or "", "old": bool(x.get("OutOfDate")), "base": x["PackageBase"]} for x in r["results"] if re.fullmatch(NAME, x["Name"])]
    return rank([x for x in rows if all(w in (x["name"] + " " + x["desc"]).lower() for w in words)], words)


def search(text, with_aur=True):
    """una línea con los oficiales, que son inmediatos, y otra con los de AUR cuando contesta"""
    words = text.lower().split()
    if not words:
        return 0
    say({"repo": official(words)})
    if not with_aur:
        return 0
    if not have("paru"):
        say({"aur": [], "note": T("Para instalar desde AUR hace falta paru")})
    elif max(map(len, words)) < 2:
        say({"aur": []})
    else:
        try:
            say({"aur": aur(words)})
        except (OSError, ValueError, KeyError, TypeError, http.client.HTTPException):
            say({"aur": [], "note": T("AUR no responde ahora")})
    return 0


def info(name):
    """lo que habría que bajar, contando lo que arrastra"""
    rows = [x.split() for x in out("pacman", "-Sp", "--print-format", "%n %s", "--", name).splitlines()]
    rows = [r for r in rows if len(r) == 2 and r[1].isdigit()]
    say({"count": len(rows), "size": sum(int(r[1]) for r in rows)})
    return 0


def source(base):
    from .wallhaven import Web
    try:
        if not re.fullmatch(NAME, base):
            raise ValueError
        r, done = Web("aur.archlinux.org").open("https://aur.archlinux.org/cgit/aur.git/plain/PKGBUILD?" + urllib.parse.urlencode({"h": base}))
        try:
            say({"text": r.read(200_000).decode(errors="replace")})
        finally:
            done()
    except (OSError, ValueError, http.client.HTTPException):
        say({"text": T("No se pudo traer el PKGBUILD")})
    return 0


# ---------------------------------------------------------------- intentos de contraseña (pam_faillock)
def attempts(text=None, conf=None, now=None):
    """(los que quedan antes de que se bloquee la cuenta, segundos que lleva bloqueada); None si este equipo no los cuenta"""
    text = out("faillock", "--user", os.environ.get("USER", "")) if text is None else text
    conf = read("/etc/security/faillock.conf") if conf is None else conf
    if "When" not in text:
        return None, 0
    opt = lambda k, d: int(m[1]) if (m := re.search(rf"(?m)^\s*{k}\s*=\s*(\d+)", conf)) else d
    now = time.time() if now is None else now
    at = [time.mktime(time.strptime(x, "%Y-%m-%d %H:%M:%S")) for x in re.findall(r"(?m)^(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d) .*\bV\s*$", text)]
    at = [t for t in at if now - t < opt("fail_interval", 900)]
    deny, wait = opt("deny", 3), opt("unlock_time", 600)
    if deny and len(at) >= deny:
        left = max(at) + wait - now
        if left > 0:
            return 0, int(left) + 1
    return (max(1, deny - len(at)) if deny else None), 0


# ---------------------------------------------------------------- instalar
def spot():
    d = (os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}") + "/mosaiku"
    os.makedirs(d, 0o700, exist_ok=True)
    return d


ASKPASS = """#!/usr/bin/python3 -I
# lo llama sudo: pide la contraseña al lanzador y se la da
import json, os, socket, sys
s = socket.socket(socket.AF_UNIX)
s.connect({sock!r})
s.sendall(json.dumps({{"askpass": os.getppid()}}).encode() + b"\\n")
r = s.makefile().readline()
if not r:
    sys.exit(1)
print(json.loads(r))
"""
ANSI = re.compile(r"\x1b(?:\[[0-9;?]*[ -/]*[@-~]|\][^\x07]*\x07|[@-Z\\-_])")
PUT = re.compile(r"^\(\s*(\d+)/(\d+)\) (?:installing|upgrading|reinstalling|downgrading|instalando|actualizando|reinstalando|desactualizando)\b")
STEP = re.compile(r"^\(\s*\d+/\d+\) ")
MAKE = re.compile(r"^==> (?:Starting|Iniciando|Extracting|Extrayendo)")
COLS = 74           # las letras que caben en el panel del lanzador
# la tabla de curl, que usa makepkg para bajar las fuentes: % total % recibido % enviado, velocidades, tiempos y velocidad de ahora
# (los tiempos que aún no sabe salen con guiones o, desde hace poco, en blanco)
NUM = r"[\d.]+[kKMGTP]?"
CURL = re.compile(rf"^\s*(\d{{1,3}})\s+({NUM})\s+\d{{1,3}}\s+({NUM})\s+\d{{1,3}}\s+{NUM}\s+{NUM}\s+{NUM}\s+(.*?)\s*({NUM})\s*$")
CURL_HEAD = re.compile(r"^\s*(?:% Total\s+% Received|Dload\s+Upload\s+Total)")
PERCENT = re.compile(r"\b(\d{1,3})(?:\.\d+)?\s?%")


def progress(x):
    """(lo que se enseña, parte hecha o None) de una línea que se redibuja; None si no merece verse"""
    m = CURL.match(x)
    if m:
        pct, whole, got, times, speed = m.groups()
        times = times.split()
        left = times[2] if len(times) == 3 else ""
        if whole == "0":
            return None
        unit = lambda v: v + "B" if v[-1].isalpha() else v + " B"
        time_ = "" if "-" in left or not re.search(r"[1-9]", left) else " · " + T("quedan %1", left)
        return f"     {pct} % · " + T("%1 de %2", unit(got), unit(whole)) + f" · {unit(speed)}/s{time_}", int(pct) / 100
    if CURL_HEAD.match(x) or not x.strip():
        return None
    p = PERCENT.search(x)
    return x, min(1, int(p[1]) / 100) if p else None


def command(name, src):
    if src == "aur":
        return ["paru", "-S", "--aur", "--needed", "--noconfirm", "--skipreview", "--noprogressbar", "--color", "never", "--sudoflags", "-A", "--", name]
    return ["sudo", "-A", "pacman", "-S", "--needed", "--noconfirm", "--noprogressbar", "--color", "never", "--", name]


def reason(text, code):
    """qué pasó, en una línea; lo demás está en la salida"""
    for pat, why in ((r"db\.lck|unable to lock database|no se pudo bloquear", T("Otro programa está instalando algo. Espera a que acabe")),
                     (r"\b404\b", T("Tu lista de paquetes es antigua. Actualiza el sistema y vuelve a probar")),
                     (r"are in conflict|están en conflicto|conflicting files|archivos en conflicto", T("Choca con algo que ya tienes instalado")),
                     (r"incorrect password attempt|contraseña incorrect|no password was provided|a password is required", T("Sin la contraseña no se puede instalar")),
                     (r"could not resolve host|failed retrieving file|no se pudo obtener", T("No se pudo descargar. Revisa la conexión")),
                     (r"No space left|not enough free disk space|espacio (?:libre )?insuficiente", T("No queda espacio en el disco"))):
        if re.search(pat, text, re.I):
            return why
    return T("El motivo está en la salida")


def app_of(name):
    """la app que trae el paquete, para poder abrirla: su orden, o "" """
    for f in out("pacman", "-Qlq", "--", name).splitlines():
        if re.fullmatch(r"/usr/share/applications/[^/]+\.desktop", f) and not re.search(r"(?m)^(NoDisplay|Hidden)=true", read(f)):
            return desktop_exec(os.path.basename(f)) or ""
    return ""


class Worker:
    def __init__(self, name, src, sock):
        self.name, self.src, self.path = name, src, sock
        self.sel, self.log, self.clients, self.text = selectors.DefaultSelector(), [], {}, []
        self.wait = None            # quien espera la contraseña: la conexión de sudo
        self.asked = None           # el último sudo que la pidió: si repite, es que la anterior no valía
        self.stage, self.cancelled, self.tail, self.put = 0, 0, "", False
        self.part, self.drawn, self.live = 0, 0, ""

    def tell(self, d, keep=True):
        if keep:
            self.log.append(d)
        raw = json.dumps(d).encode() + b"\n"
        for c, m in list(self.clients.items()):
            if m["on"]:
                try:
                    c.sendall(raw)
                except OSError:
                    self.drop(c)

    def drop(self, c):
        self.clients.pop(c, None)
        try:
            self.sel.unregister(c)
        except (KeyError, ValueError):
            pass
        c.close()
        if c is self.wait:
            self.wait = None

    def ask(self, c, who):
        bad, self.asked = who == self.asked, who
        self.wait = c
        left, shut = attempts()
        d = {"ask": True, "bad": bad, "left": left, "shut": shut}
        self.log = [x for x in self.log if "ask" not in x]
        self.tell(d)
        if not any(m["on"] for m in self.clients.values()):
            notify(T("Falta tu contraseña"), T("Abre el lanzador para seguir instalando %1", self.name), "dialog-password")

    def heard(self, c, d):
        if "askpass" in d:
            self.ask(c, d["askpass"])
        elif d.get("watch"):
            c.sendall(b"".join(json.dumps(x).encode() + b"\n" for x in self.log))
            self.clients[c]["on"] = True
        elif "pass" in d and self.wait:
            w, self.wait = self.wait, None
            self.log = [x for x in self.log if "ask" not in x]
            try:
                w.sendall(json.dumps(d["pass"]).encode() + b"\n")
            except OSError:
                pass
            self.drop(w)
            self.tell({"work": True}, keep=False)
        elif d.get("cancel") and self.stage < 2 and not self.cancelled:
            self.cancelled = time.time()
            if self.wait:
                self.drop(self.wait)
            try:
                os.write(self.tty, b"\x03")
            except OSError:
                pass

    def lines(self, raw):
        *whole, self.tail = (self.tail + raw).split("\n")
        for x in whole:
            x = ANSI.sub("", x.rstrip("\r").split("\r")[-1]).replace("\x08", "").rstrip()
            if not x or CURL_HEAD.match(x):
                continue
            if CURL.match(x):       # cómo acabó la descarga
                done = progress(x)
                self.redraw("", None)
                if done:
                    self.tell({"line": done[0]})
                continue
            if self.live or self.part and self.stage < 2:
                self.redraw("", 0)
            self.text.append(x)
            put = PUT.match(x)
            stage = 2 if put else 1 if MAKE.match(x) else max(self.stage, 1) if STEP.match(x) else self.stage      # AUR instala dependencias y luego vuelve a compilar
            self.put = self.put or bool(put)
            if stage != self.stage or put:
                self.stage, self.part = stage, 0
                self.log = [e for e in self.log if "stage" not in e]
                self.tell({"stage": stage, "part": int(put[1]) / int(put[2]) if put else 0})
            self.tell({"line": x})
        self.log = self.log[-3000:]
        # lo que se va redibujando en la misma línea: se enseña aparte y con calma
        parts = [p for p in self.tail.split("\r") if p.strip()]
        self.tail = self.tail[-4000:]
        if "\r" in self.tail and parts and time.time() - self.drawn > .25:
            p = progress(ANSI.sub("", parts[-1]).replace("\x08", "").rstrip()[:200])
            if p:
                self.redraw(*p)

    def redraw(self, text, part):
        self.drawn = time.time()
        if text != self.live:
            self.live = text
            self.log = [e for e in self.log if "live" not in e]
            self.tell({"live": text})
        if part is not None and self.stage < 2 and part != self.part:
            self.part = part
            self.log = [e for e in self.log if "stage" not in e]
            self.tell({"stage": self.stage, "part": part})

    def run(self):
        srv = socket.socket(socket.AF_UNIX)
        srv.bind(self.path)
        os.chmod(self.path, 0o600)
        srv.listen(8)
        srv.setblocking(False)
        ask = os.path.dirname(self.path) + "/askpass"
        with open(ask, "w") as f:
            f.write(ASKPASS.format(sock=self.path))
        os.chmod(ask, 0o700)
        self.tell({"name": self.name, "src": self.src})
        pid, self.tty = pty.fork()
        if not pid:
            os.environ.update({"SUDO_ASKPASS": ask, "TERM": "dumb", "COLUMNS": str(COLS), "PAGER": "cat"})
            try:
                cmd = command(self.name, self.src)
                os.execvp(cmd[0], cmd)
            except OSError as e:
                print(e)
            os._exit(127)
        import fcntl
        import struct
        import termios
        fcntl.ioctl(self.tty, termios.TIOCSWINSZ, struct.pack("HHHH", 40, COLS, 0, 0))
        self.sel.register(srv, selectors.EVENT_READ, "srv")
        self.sel.register(self.tty, selectors.EVENT_READ, "tty")
        import codecs
        dec, live, code = codecs.getincrementaldecoder("utf-8")("replace"), True, None
        while live:
            for k, _ in self.sel.select(1):
                if k.data == "srv":
                    c = srv.accept()[0]
                    self.clients[c] = {"on": False, "buf": b""}
                    self.sel.register(c, selectors.EVENT_READ, "c")
                elif k.data == "tty":
                    try:
                        b = os.read(self.tty, 65536)
                    except OSError:
                        b = b""
                    if not b:
                        live = False
                        break
                    self.lines(dec.decode(b))
                elif k.fileobj in self.clients:
                    m = self.clients[k.fileobj]
                    try:
                        b = k.fileobj.recv(65536)
                    except OSError:
                        b = b""
                    if not b:
                        self.drop(k.fileobj)
                        continue
                    *got, m["buf"] = (m["buf"] + b).split(b"\n")
                    for x in got:
                        try:
                            self.heard(k.fileobj, json.loads(x))
                        except (ValueError, TypeError, OSError):
                            pass
            if self.cancelled and time.time() - self.cancelled > 4:
                self.cancelled = time.time()
                try:
                    os.killpg(pid, signal.SIGTERM)
                except OSError:
                    pass
        if self.tail:
            self.lines("\n")
        code = os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1])
        good = code == 0 and bool(out("pacman", "-Q", "--", self.name))
        end = {"end": "ok", "app": app_of(self.name)} if good else {"end": "cancel"} if self.cancelled else {"end": "fail", "why": reason("\n".join(self.text[-60:]), code), "safe": not self.put}
        self.tell(end)
        if not any(m["on"] for m in self.clients.values()) and end["end"] != "cancel":
            notify(T("%1 está listo", self.name) if good else T("No se pudo instalar %1", self.name), "" if good else end["why"], "package-x-generic")
        return end


def alive(sock):
    s = socket.socket(socket.AF_UNIX)
    try:
        s.connect(sock)
        return s
    except OSError:
        s.close()
        return None


def worker(name, src):
    """el proceso suelto"""
    for g in (signal.SIGHUP, signal.SIGTERM, signal.SIGINT):
        signal.signal(g, signal.SIG_IGN)
    sock = spot() + "/pkg.sock"
    if alive(sock) or not re.fullmatch(NAME, name) or src not in ("repo", "aur"):
        return 1
    try:
        os.remove(sock)
    except OSError:
        pass
    # lo que se lanza no hereda las señales ignoradas: Ctrl+C tiene que llegarle
    for g in (signal.SIGHUP, signal.SIGINT):
        signal.signal(g, lambda *a: None)
    signal.signal(signal.SIGTERM, lambda *a: None)
    try:
        Worker(name, src, sock).run()
    finally:
        for f in (sock, os.path.dirname(sock) + "/askpass"):
            try:
                os.remove(f)
            except OSError:
                pass
    return 0


def watch(sock=None):
    """une esta entrada y esta salida con quien instala: por aquí habla la interfaz"""
    s = alive(sock or spot() + "/pkg.sock")
    if not s:
        return 1
    s.sendall(b'{"watch": 1}\n')

    def up():
        for x in sys.stdin:
            try:
                s.sendall(x.encode())
            except OSError:
                return
    threading.Thread(target=up, daemon=True).start()
    ok = False
    for x in s.makefile():
        sys.stdout.write(x)
        sys.stdout.flush()
        ok = ok or '"end"' in x
    if not ok:
        say({"end": "fail", "why": T("La instalación se interrumpió"), "safe": False})
    sys.stdout.flush()
    os._exit(0)         # el hilo sigue parado en la entrada


def install(name, src):
    sock = spot() + "/pkg.sock"
    if not alive(sock):
        subprocess.Popen([sys.executable, "-P", "-B", "-m", "mosaiku", "pkg", "worker", name, src], env={**os.environ, "PYTHONPATH": REPO},
                         stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        for _ in range(100):
            time.sleep(.03)
            if alive(sock):
                break
    if watch(sock):
        say({"end": "fail", "why": T("La instalación se interrumpió"), "safe": False})
    return 0


def main(args):
    do, *a = args or [""]
    if do == "search":
        return search(a[0], a[1:2] != ["no"])
    if do == "info":
        return info(a[0])
    if do == "source":
        return source(a[0])
    if do == "install":
        return install(a[0], a[1])
    if do == "worker":
        return worker(a[0], a[1])
    if do == "watch":
        return watch()
    return 2
