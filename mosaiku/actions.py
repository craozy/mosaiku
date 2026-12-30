"""Hace lo que dice el plan. Un paso esencial que falla para la instalación; uno opcional se anota y se sigue."""
import json
import os
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

from . import apps, greeter, hypr, journal, settings, shellctl, system, theme, tools
from . import i18n
from .i18n import T
from .journal import Journal
from .paths import REPO

SHIP = ("mosaiku", "shell", "config", "assets", "greeter", "LICENSE", "LICENSES", "VERSION", "README.md", "install.sh")


# makepkg -i olvida la contraseña y la vuelve a pedir: lo instala pacman aparte
GET_PARU = 'cd "$1" && makepkg -s --noconfirm --needed && makepkg --packagelist | grep -v -- "-debug-" | xargs -d "\\n" sudo pacman -U --noconfirm --needed --'


class Failed(Exception):
    pass


def version(top=REPO):
    try:
        with open(f"{top}/VERSION") as f:
            return f.read().strip()
    except OSError:
        return ""


def installed_version(paths):
    return version(paths.app) if os.path.isdir(paths.app) else ""


class Install:
    def __init__(self, opts, say=print, sudo=journal.sudo, run=None, skip_packages=False, ask=None):
        self.ask = ask or (lambda q: False)     # sin nadie delante, la respuesta es no
        self.o, self.p, self.say, self.skip_packages = opts, opts.p, say, skip_packages
        self.root_run = sudo
        self.run = run or (lambda cmd: subprocess.run(cmd).returncode == 0)
        self.failed, self.todo, self.edited = [], [], []
        self.j = None

    def go(self, on_step=lambda *a: None):
        """True si lo esencial salió bien"""
        steps = self.o.steps()
        for i, (sid, name, core) in enumerate(steps):
            on_step(i, len(steps), name)
            try:
                getattr(self, "do_" + sid)()
            except Exception as e:      # sea lo que sea, hay que poder ofrecer la vuelta atrás
                self.failed.append((name, core, str(e)))
                self.say(f"  ! {name}: {e}")
                if core:
                    return False
        return True

    # ---- pasos
    def do_packages(self):
        miss = self.o.missing()
        if self.skip_packages or not miss:
            self.say("  " + T("Todos los paquetes están"))
            return
        repo = [p for p, a in miss if not a and (p in self.o.repo or not self.o.repo)]
        aur = [p for p, a in miss if a]
        lost = [p for p, a in miss if not a and p not in repo]
        if lost:
            raise Failed(T("No están en tus repositorios: %1. Actualiza el sistema y vuelve a probar.", ", ".join(lost)))
        get = ["sudo", "pacman", "-S", "--needed", "--noconfirm", *repo]
        if repo and not self.run(get):
            # lo normal: la lista de paquetes es vieja y pide versiones que ya no están. En Arch eso se arregla actualizando todo, y eso lo decide la persona
            self.say("  " + T("Suele pasar cuando el sistema lleva días sin actualizarse."))
            if not self.ask(T("¿Actualizar el sistema entero (sudo pacman -Syu) y seguir?")):
                raise Failed(T("pacman no pudo instalar los paquetes. Actualiza con «%1» y vuelve a probar", "sudo pacman -Syu"))
            if not self.run(["sudo", "pacman", "-Syu", "--noconfirm"]) or not self.run(get):
                raise Failed(T("pacman no pudo instalar los paquetes; el motivo está más arriba"))
        if aur and not (self.o.paru or self.get_paru()):
            self.failed.append(("AUR", False, T("no se pudo instalar paru-bin; faltan %1", ", ".join(aur))))
        elif aur:
            # de uno en uno: que falle uno no deja fuera a los demás
            bad = [x for x in aur if not self.run(["paru", "-S", "--needed", "--noconfirm", "--skipreview", x])]
            if bad:
                self.failed.append(("AUR", False, ", ".join(bad)))
        self.o.have = system.packages()
        added = [p for p, _ in miss if p in self.o.have]
        if added:
            # para decir al deshacer cuáles trajo Mosaiku; los que ya estaban no se nombran
            os.makedirs(self.p.data, exist_ok=True)
            every = sorted({*brought(self.p), *added})      # antes de abrirlo: abrirlo lo vacía
            with open(f"{self.p.data}/packages.json", "w") as f:
                json.dump(every, f)
        if "xdg-desktop-portal-gtk" in added:
            # el portal solo busca quién le dice si el modo es claro u oscuro al arrancar
            self.run(["systemctl", "--user", "try-restart", "xdg-desktop-portal.service"])
        still = [p for p, a in self.o.missing() if not a]
        if still:
            raise Failed(T("Siguen faltando: %1", ", ".join(still)))

    def get_paru(self):
        """paru-bin se trae de AUR a mano la primera vez; desde ahí, paru se ocupa de lo demás y de sí mismo"""
        d = f"{self.p.cache}/paru-bin"
        shutil.rmtree(d, ignore_errors=True)
        os.makedirs(self.p.cache, exist_ok=True)
        ok = self.run(["git", "clone", "-q", "--depth", "1", "https://aur.archlinux.org/paru-bin.git", d]) and self.run(["sh", "-c", GET_PARU, "sh", d])
        shutil.rmtree(d, ignore_errors=True)
        return ok

    def do_apps(self):
        ready = {a for a in self.o.apps if self.skip_packages or apps.there(self.p, a)}
        apps.setup(self.p, self.j, ready)
        with open(f"{self.p.data}/apps.json", "w") as f:
            json.dump(sorted({*(chosen(self.p) or ()), *ready}), f)
        self.say("  " + ", ".join(k for k in apps.APPS if k in ready))
        if "zsh" in ready:
            self.todo.append(T("Abre una terminal nueva para ver el prompt y las sugerencias."))
        if "zen" in ready and not self.skip_packages and not apps.zen_birth(self.p, self.run):
            self.todo.append(T("Zen aún no tiene perfil: ábrelo una vez y ejecuta «mosaiku update» para sus colores y las apps web."))
        lost = [k for k in apps.APPS if k in self.o.apps - ready]
        if lost:
            raise Failed(", ".join(lost))

    def do_files(self):
        p = self.p
        self.j = self.j or Journal(p, "install", root_run=self.root_run)
        # el programa entero va a una carpeta nueva y se cambia de golpe: nunca queda a medias
        new, old = p.app + ".nuevo", p.app + ".viejo"
        for d in (new, old):
            shutil.rmtree(d, ignore_errors=True)
        os.makedirs(new)
        for n in SHIP:
            src = f"{REPO}/{n}"
            if os.path.isdir(src):
                shutil.copytree(src, f"{new}/{n}", ignore=shutil.ignore_patterns("__pycache__", "*.pyc"))
            elif os.path.exists(src):
                shutil.copy2(src, f"{new}/{n}")
        origin = source(p) if os.path.realpath(REPO) == os.path.realpath(p.app) else REPO
        if origin:
            with open(f"{new}/SOURCE", "w") as f:
                f.write(origin)
        if os.path.isdir(p.app):
            os.rename(p.app, old)
        os.rename(new, p.app)
        shutil.rmtree(old, ignore_errors=True)
        self.j.write(f"{p.bin}/mosaiku", f"#!/bin/sh\n# Mosaiku\nPYTHONPATH=\"{p.app}\" exec python3 -P -m mosaiku \"$@\"\n", 0o755)
        fonts = [n for n in ("GoogleSansFlex.ttf", "Rubik.ttf") if os.path.exists(f"{REPO}/assets/fonts/{n}")]
        for n in fonts:
            self.j.copy(f"{REPO}/assets/fonts/{n}", f"{p.home}/.local/share/fonts/mosaiku/{n}", 0o644)
        if fonts:
            font_cache(f"{p.home}/.local/share/fonts/mosaiku")
        journal.tidy(p)         # lo que guardaron de más las versiones anteriores
        fresh = not os.path.exists(p.settings)
        ch = {}
        if fresh:
            ch = {"lang": i18n.LANG, "light": self.o.light, "news_seen": version()}
        if not self.o.terminal:
            ch["apps_off"] = sorted({*settings.load(p)["apps_off"], "kitty", "alacritty", "foot"})
        if ch:
            settings.update(p, **ch)
        self.say("  ~/.local/share/mosaiku")

    def do_hypr(self):
        p, new = self.p, f"{self.p.data}/hypr.nuevo"
        # se monta aparte, entera, y se cambia de golpe: un corte no puede dejarla sin lo de la persona
        journal.mend(p.hypr)
        journal.wipe(new)
        shutil.copytree(f"{REPO}/config/hypr", new, ignore=shutil.ignore_patterns("__pycache__"))
        sums = journal.tree_sums(new)
        if hypr.ours(p):
            self.keep_mine(new, sums)
        else:
            text, _, apps = hypr.carry(p)
            with open(f"{new}/config/carried.lua", "w") as f:
                f.write(text)
            sums["config/carried.lua"] = journal.sha(f"{new}/config/carried.lua")
            now = settings.load(p)["apps"]
            settings.update(p, **{f"apps.{k}": v for k, v in apps.items() if not now.get(k)})
        self.j.replace_tree(new, p.hypr, sums)
        journal.wipe(new)
        self.say("  ~/.config/hypr")

    def keep_mine(self, new, sums):
        """al actualizar: lo trasladado, lo editado y lo que la persona añadió se queda. De un archivo nuestro que
        editó, la versión nueva queda al lado como .nuevo. En `sums` solo queda lo que es de Mosaiku"""
        top = self.p.hypr
        was = next((e["sums"] for _, _, es in reversed(journal.journals(self.p)) for e in es if e.get("path") == top and "sums" in e and not e.get("undone")), None)
        for d, dirs, files in os.walk(top):
            for n in files + [x for x in dirs if os.path.islink(f"{d}/{x}")]:
                src = f"{d}/{n}"
                rel = os.path.relpath(src, top)
                dst, link = f"{new}/{rel}", os.path.islink(src)
                if not link and was and rel in was and rel != "config/carried.lua" and journal.sha(src) == was[rel]:
                    continue        # nuestro y sin tocar
                if os.path.lexists(dst) and rel != "config/user.lua":
                    if not link and (was is None or journal.sha(src) == journal.sha(dst)):
                        continue
                    os.rename(dst, dst + ".nuevo")
                    sums[rel + ".nuevo"] = sums[rel]
                    self.edited.append(rel)
                journal.wipe(dst)
                os.makedirs(os.path.dirname(dst), exist_ok=True)
                shutil.copy2(src, dst, follow_symlinks=False)
                if was and rel in was:
                    sums[rel] = was[rel]

    def do_walls(self):
        p = self.p
        os.makedirs(p.walls, exist_ok=True)
        src = f"{REPO}/assets/wallpapers"
        for n in sorted(os.listdir(src)) if os.path.isdir(src) else []:
            if not os.path.exists(f"{p.walls}/{n}"):
                shutil.copy2(f"{src}/{n}", f"{p.walls}/{n}")
        if self.o.wall == "all" and self.o.classics:
            bad = classics(p, self.say)
            if bad:
                raise Failed(T("%1 cuadros no se pudieron descargar; se puede repetir con «mosaiku walls»", bad))

    def do_colors(self):
        p, wall = self.p, None
        if not settings.load(p)["wall"]:
            wall = current_wallpaper(p) if self.o.wall == "mine" else None
            if not wall:
                names = sorted(os.listdir(p.walls)) if os.path.isdir(p.walls) else []
                pick = [n for n in names if "starry" in n] or [n for n in names if "mosaiku" in n] or [n for n in names if n.endswith((".jpg", ".png", ".webp"))]
                wall = f"{p.walls}/{pick[0]}" if pick else None
        r = theme.apply(p, wall)
        hypr.write(p, settings.load(p))
        self.say("  " + T("Paleta sacada de %1", os.path.basename(r["source"])))
        self.failed += [(T("Colores de %1", n), False, why) for n, why in r["failed"]]

    def do_extras(self):
        p = self.p
        bad = []
        if "noise" in self.o.extras and (tools.noise_ready() or self.skip_packages):
            if not self.skip_packages and tools.noise(p, "on"):
                bad.append(T("Micrófono sin ruido"))
        if "camera" in self.o.extras:
            self.j.root_write("/etc/modules-load.d/mosaiku-camera.conf", "# Mosaiku: cámara virtual\nv4l2loopback\n")
            self.j.root_write("/etc/modprobe.d/mosaiku-camera.conf", '# Mosaiku: cámara virtual\noptions v4l2loopback exclusive_caps=1 card_label="Mosaiku"\n')
            if not self.skip_packages:
                self.run(["sudo", "modprobe", "v4l2loopback", "exclusive_caps=1", "card_label=Mosaiku"])
                r = tools.camera_ready()
                if not (r["obs"] and r["module"]):
                    bad.append(T("Efectos de cámara"))
        if bad:
            raise Failed(", ".join(bad))

    def do_bluetooth(self):
        """en Arch, bluez se instala apagado"""
        ok = []
        self.j.service("bluetooth.service", True, False, run=lambda c: ok.append(self.run(["sudo", *c])), system=True)
        if not all(ok):
            raise Failed(T("no se pudo encender el servicio: %1", "sudo systemctl enable --now bluetooth"))

    def do_network(self):
        """NetworkManager también llega apagado. Si la red ya la lleva otro, encender los dos la rompería"""
        other = system.network(self.p)
        if other:
            self.todo.append(T("La red la lleva %1 y se queda así. Para elegir el wifi desde Mosaiku hace falta NetworkManager.", other))
            return
        ok = []
        self.j.service("NetworkManager.service", True, False, run=lambda c: ok.append(self.run(["sudo", *c])), system=True)
        if not all(ok):
            raise Failed(T("no se pudo encender el servicio: %1", "sudo systemctl enable --now NetworkManager"))

    def do_greeter(self):
        import getpass
        s = settings.load(self.p)
        greeter.install(self.p, self.j, getpass.getuser(), s["lock"]["boot"])
        with open(self.p.colors) as f:
            c = json.load(f)
        with open(f"{self.p.state}/wall.json") as f:
            theme.sync_greeter(self.p, c, s, json.load(f)["image"])
        if not self.p.root and subprocess.run(["systemctl", "is-enabled", "-q", "greetd"]).returncode:
            self.todo.append(T("Activa la pantalla de acceso cuando quieras: %1", "sudo systemctl enable greetd"))

    def do_verify(self):
        p, bad = self.p, []
        for n in ("quickshell", "matugen", "Hyprland", "magick"):
            if not shutil.which(n) and not self.skip_packages:
                bad.append(T("no se encuentra %1", n))
        if self.o.hypr == "new" and shutil.which("Hyprland"):
            res = hypr.verify(f"{p.hypr}/hyprland.lua")
            if res != "config ok":
                bad.append(T("Hyprland no acepta la configuración: %1", res[:200]))
        try:
            with open(p.colors) as f:
                if "primary" not in json.load(f):
                    raise ValueError
        except (OSError, ValueError):
            bad.append(T("falta la paleta"))
        if not os.path.exists(f"{p.app}/shell/shell.qml"):
            bad.append(T("falta la interfaz"))
        if bad:
            raise Failed("; ".join(bad))
        if self.o.hypr == "keep":
            self.todo += [T("Tu Hyprland no cambia. Arranca Mosaiku con «mosaiku start» y vuelve con «mosaiku stop»."),
                          T("Para que arranque solo, añade a tu configuración: %1", 'hl.on("hyprland.start", function() hl.exec_cmd("~/.local/bin/mosaiku session") end)')]
        for rel in self.edited:
            self.todo.append(T("%1 lo habías editado y se queda como estaba; la versión nueva es %1.nuevo", "~/.config/hypr/" + rel))


def chosen(p):
    """las apps elegidas al instalar; None si esa pregunta nunca se hizo"""
    try:
        with open(f"{p.data}/apps.json") as f:
            return {x for x in json.load(f) if x in apps.APPS}
    except (OSError, ValueError):
        return None


def source(p):
    """la carpeta desde la que se instaló, si sigue ahí"""
    try:
        with open(f"{p.app}/SOURCE") as f:
            d = f.read()
    except (OSError, ValueError):
        return ""
    return d if os.path.isfile(f"{d}/mosaiku/cli.py") else ""


def brought(p):
    """los paquetes que instaló Mosaiku"""
    try:
        with open(f"{p.data}/packages.json") as f:
            return [x for x in json.load(f) if isinstance(x, str)]
    except (OSError, ValueError):
        return []


def font_cache(d):
    subprocess.run(["fc-cache", "-f", d], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def current_wallpaper(p):
    """el fondo que hay puesto con Noctalia, swww, awww o hyprpaper"""
    for c in ("swww", "awww"):
        if shutil.which(c):
            t = tools.out(c, "query")
            if "image: " in t:
                f = t.split("image: ")[1].split("\n")[0].strip()
                if os.path.isfile(f):
                    return f
    import re
    for f in (f"{p.home}/.local/state/noctalia/settings.toml", f"{p.xdg}/noctalia/config.toml", f"{p.home}/.local/state/noctalia/state.toml", f"{p.xdg}/hypr/hyprpaper.conf", f"{p.home}/.cache/noctalia/wallpapers.json"):
        for m in re.finditer(r"(~?/[^\"'\n=,]+\.(?:jpe?g|png|webp))", hypr.read(f)):
            w = os.path.expanduser(m[1])
            if os.path.isfile(w):
                return w
    return None


def commons(url, tries=3):
    """abre una dirección de Wikimedia; si pide calma (429), se le hace caso y se vuelve a intentar"""
    for left in reversed(range(tries)):
        try:
            return urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "Mosaiku/1.0 (wallpaper downloader)"}), timeout=60)
        except urllib.error.HTTPError as e:
            if e.code not in (429, 503) or not left:
                raise
            wait = e.headers.get("Retry-After", "")
            time.sleep(min(30, int(wait) if wait.isdigit() else 8))


def classics(p, say):
    """los cuadros de dominio público que falten, de Wikimedia Commons. Devuelve cuántos no se pudieron traer"""
    with open(f"{REPO}/assets/classics.json") as f:
        works = {k: v for k, v in json.load(f)["obras"].items() if not os.path.exists(f"{p.walls}/{k}.jpg")}
    width = 3840 if max([m["width"] for m in hypr.monitors()] or [0]) > 2560 else 2560
    ask = "https://commons.wikimedia.org/w/api.php?format=json&action=query&prop=imageinfo&iiprop=url%7Cextmetadata&iiurlwidth=" + str(width) + "&titles="
    left, line, again = len(works), list(works.items()), set()
    for name, work in line:
        title, path = work[i18n.LANG], f"{p.walls}/{name}.jpg"
        try:
            with commons(ask + urllib.parse.quote("File:" + work["commons"])) as r:
                info = next(iter(json.load(r)["query"]["pages"].values()))["imageinfo"][0]
            # la licencia se vuelve a mirar cada vez: en Commons puede cambiar
            if info["extmetadata"]["LicenseShortName"]["value"] in ("Public domain", "CC0"):
                with commons(info.get("thumburl", info["url"])) as r, open(path + ".parte", "wb") as f:
                    shutil.copyfileobj(r, f)
                os.replace(path + ".parte", path)
                say(f"  {title} · {work['autor']}")
                left -= 1
            time.sleep(1)
        except (OSError, ValueError, KeyError, IndexError, StopIteration) as e:
            if isinstance(e, urllib.error.HTTPError) and e.code in (429, 503) and name not in again:
                again.add(name)
                line.append((name, work))       # otra vez, al final: para entonces suele haber pasado
                continue
            say(f"  ! {title}: {e}")
            if isinstance(e, urllib.error.URLError) and not isinstance(e, urllib.error.HTTPError):
                break       # sin red: el resto tampoco
    return left


# ---------------------------------------------------------------- volver atrás
def restore(p, say=print, sudo=journal.sudo, run=journal.user_run, forget=False):
    """todo como antes de la primera instalación; forget = además borra ajustes, copias y estado"""
    was_on = bool(shellctl.pids(p))
    notes = ("desk.json", "agenda.json")        # lo que la persona escribió: notas, recordatorios y tareas
    shellctl.stop(p, back=False)
    shellctl.end([x for x, _ in shellctl.procs("hyprsunset")])
    rep = journal.restore(p, root_run=sudo, run=run)
    if not rep.failed and os.path.exists(f"{p.data}/apps.json"):
        os.remove(f"{p.data}/apps.json")        # la próxima instalación vuelve a preguntar
    if rep.failed:
        for path, why in rep.failed:
            say(f"  ! {path}: {why}")
        return rep
    if os.path.isdir(p.sys(theme.GREETER)):
        try:
            greeter.remove_state(p, sudo)
        except (OSError, subprocess.CalledProcessError) as e:
            rep.failed.append((theme.GREETER, str(e)))
            say(f"  ! {theme.GREETER}: {e}")
            return rep          # queda lo demás para el siguiente intento
    shutil.rmtree(p.app, ignore_errors=True)
    shutil.rmtree(p.cache, ignore_errors=True)
    for n in os.listdir(p.state) if os.path.isdir(p.state) and not forget else []:
        if n not in notes:
            journal.wipe(f"{p.state}/{n}")
    if forget:
        save_edited(p, rep)
        for d in (p.state, p.conf, p.data):
            shutil.rmtree(d, ignore_errors=True)
    elif os.path.isdir(p.state) and not os.listdir(p.state):
        os.rmdir(p.state)
    if was_on and hypr.running():
        hypr.hyprctl("reload")
        # la configuración anterior arranca su barra al iniciar sesión; ahora hay que hacerlo a mano
        t = "".join(hypr.read(x) for x in hypr.sources(p.hypr))
        for n in shellctl.OTHER:
            if f'"{n}"' in t or f"exec-once = {n}" in t:
                shellctl.spawn([n])
                break
    return rep


def save_edited(p, rep):
    """antes de borrar las copias, lo que la persona había editado sale a su carpeta"""
    top, n = f"{p.home}/mosaiku-editado", 1
    while os.path.lexists(top):
        n += 1
        top = f"{p.home}/mosaiku-editado-{n}"
    for d in sorted(os.listdir(p.installs)) if os.path.isdir(p.installs) else []:
        src = f"{p.installs}/{d}/edited"
        if os.path.isdir(src):
            os.makedirs(top, exist_ok=True)
            shutil.move(src, f"{top}/{d}")
            rep.edited = [(a, b.replace(src + "/", f"{top}/{d}/", 1)) for a, b in rep.edited]


def main_python():
    return sys.executable or "python3"
