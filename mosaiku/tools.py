"""Capturas, grabación, volumen, brillo, luz nocturna, micrófono sin ruido, cámara, letras y demás órdenes sueltas."""
import hashlib
import json
import os
import re
import shlex
import shutil
import signal
import subprocess
import tempfile
import time
import sys
import threading
from concurrent.futures import ThreadPoolExecutor
import urllib.parse
import urllib.request

from . import hypr, settings, theme, walls
from .apps import EDIT
from .i18n import T
from .journal import Journal
from .paths import REPO
from .shellctl import end, ipc, procs, spawn


def out(*cmd, **kw):
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, stdin=subprocess.DEVNULL, timeout=kw.pop("timeout", 20), **kw)
        return r.stdout if r.returncode == 0 else ""
    except (OSError, subprocess.TimeoutExpired):
        return ""


LINE = threading.Lock()


def emit(d):
    """una línea de JSON para la interfaz, entera aunque hablen varios hilos a la vez"""
    with LINE:
        sys.stdout.write(json.dumps(d, ensure_ascii=False) + "\n")
        sys.stdout.flush()


def have(*names):
    return all(shutil.which(n) for n in names)


def notify(title, body="", icon="", urgent=False):
    if have("notify-send"):
        subprocess.run(["notify-send", "-a", "Mosaiku", *(["-i", icon] if icon else []), *(["-u", "critical"] if urgent else []), "--", title, body], stderr=subprocess.DEVNULL)


def need(pkg, *names):
    if have(*names):
        return True
    notify(T("Falta un programa"), T("Instala %1 para usar esto", pkg))
    return False


def pictures(sub):
    base = out("xdg-user-dir", "PICTURES" if sub != "rec" else "VIDEOS").strip() or os.path.expanduser("~/Pictures" if sub != "rec" else "~/Videos")
    d = os.path.join(base, {"shot": "Screenshots", "rec": "Recordings"}[sub])
    os.makedirs(d, exist_ok=True)
    return os.path.join(d, time.strftime("%Y-%m-%d_%H-%M-%S"))


# ---------------------------------------------------------------- fondos de un repositorio
WALLS_FROM = r"https://(?:www\.)?github\.com/([\w.-]+)/([\w.-]+?)(?:\.git)?/?"
PICS, FILM = (".jpg", ".jpeg", ".png", ".webp"), (".mp4", ".webm", ".mkv", ".mov")


def add_walls(p, url=""):
    """trae los fondos de un repositorio de GitHub, con sus vídeos de entrada, a Imágenes. No ejecuta nada de lo que traiga"""
    m = re.fullmatch(WALLS_FROM, url.strip())
    if not m or not have("git"):
        emit({"error": T("Pega la dirección de un repositorio de GitHub") if not m else T("Instala %1 para usar esto", "git")})
        return 1
    base = out("xdg-user-dir", "PICTURES").strip()
    to = os.path.join(base if base and base != os.path.expanduser("~") else os.path.expanduser("~/Pictures"), m[2])
    with tempfile.TemporaryDirectory() as d:
        r = subprocess.run(["git", "-c", "core.symlinks=false", "clone", "-q", "--depth", "1", "--single-branch", "--no-tags", "--", f"https://github.com/{m[1]}/{m[2]}", d + "/r"],
                           stdin=subprocess.DEVNULL, capture_output=True, env={**os.environ, "GIT_TERMINAL_PROMPT": "0"})
        if r.returncode:
            emit({"error": T("No se pudo descargar ese repositorio")})
            return 1
        top = next((f"{d}/r/{x}" for x in ("backgrounds", "wallpapers", "Wallpapers", "walls") if os.path.isdir(f"{d}/r/{x}")), d + "/r")
        kept = lambda where, ends: [f for f in sorted(os.listdir(where)) if f.lower().endswith(ends) and os.path.isfile(f"{where}/{f}") and not os.path.islink(f"{where}/{f}")
                                    and not re.match(r"(?i)(preview|screenshot|readme)", f)] if os.path.isdir(where) else []
        pics, films = kept(top, (*PICS, *FILM, ".gif")), kept(top + "/intros", FILM)
        pics = [f for f in pics if os.path.getsize(f"{top}/{f}") > 20 << 10]        # los más pequeños no son fondos
        if not pics:
            emit({"error": T("Ese repositorio no tiene fondos")})
            return 1
        os.makedirs(to + ("/intros" if films else ""), exist_ok=True)
        for f in pics:
            shutil.copyfile(f"{top}/{f}", f"{to}/{f}")
        for f in films:
            shutil.copyfile(f"{top}/intros/{f}", f"{to}/intros/{f}")
    emit({"ok": len(pics), "intros": len(films), "first": f"{to}/{pics[0]}"})
    return 0


def recipe_of(src):
    """la receta limpia de un fondo hecho con lo que trae Mosaiku, de un archivo o de su contenido; None si no lo es"""
    try:
        if isinstance(src, str):
            with open(src) as f:
                src = f.read(1 << 16)
        r = json.loads(src)
        out = {"style": r["style"], "seed": int(r["seed"]), "size": int(r["size"]), "colors": [str(c) for c in r["colors"]], "light": bool(r.get("light")), "w": int(r["w"]), "h": int(r["h"]), "live": bool(r.get("live"))}
        out["material"] = next((k for k, l in walls.STYLES.items() if out["style"] in l), "flat")
    except (OSError, ValueError, KeyError, TypeError, OverflowError):
        return None
    good = out["style"] in walls.MADE and 0 <= out["seed"] <= 99999 and 0 <= out["size"] <= 100 and 0 < out["w"] < 20000 and 0 < out["h"] < 20000 and len(out["colors"]) == 6 and all(re.fullmatch("#[0-9a-f]{6}", c) for c in out["colors"])
    return out if good else None


def keep_wall(p, shot, recipe):
    """guarda un fondo hecho en el selector: su imagen quieta y la receta con la que la interfaz lo vuelve a montar"""
    try:
        r = json.loads(recipe)
        style, pal, seed, size = r["style"], r["pal"], int(r["seed"]), int(r["size"])
        cols, w, h = [str(c) for c in r["colors"]], int(r["w"]), int(r["h"])
        own = "" if style in walls.MADE else f"{p.walls}/creados/escenas/{style}.qsb"        # una escena de la persona
        if own and not (re.fullmatch("[a-z0-9_]{1,48}", style) and os.path.isfile(own)) or not re.fullmatch("[a-z]{1,20}", pal) or not (0 <= seed <= 99999 and 0 <= size <= 100 and 0 < w < 20000 and 0 < h < 20000) or len(cols) != 6 or not all(re.fullmatch("#[0-9a-f]{6}", c) for c in cols):
            raise ValueError
        kind = next((k for k, l in walls.STYLES.items() if style in l), "") or r.get("material", "flat")       # una escena de la persona es del material con que se hizo
        if kind not in walls.STYLES:
            raise ValueError
    except (ValueError, KeyError, TypeError):
        emit({"error": T("No se pudo guardar el fondo")})
        return 1
    name = "-".join([style, pal, str(seed), str(size), "claro" if r.get("light") else "oscuro"])
    if pal == "tema":       # los mismos números con otro tema son otro fondo
        name += "-" + hashlib.md5("".join(cols).encode()).hexdigest()[:4]
    to = f"{p.walls}/creados"
    os.makedirs(to + "/intros", exist_ok=True)
    tmp = f"{to}/.{name}.part.jpg"
    done = subprocess.run(["magick", shot, "-quality", "95", tmp], stdin=subprocess.DEVNULL, capture_output=True).returncode == 0 and os.path.exists(tmp)
    if os.path.basename(shot) == "mosaiku-made.bmp" and os.path.exists(shot):
        os.remove(shot)
    if not done:
        emit({"error": T("No se pudo guardar el fondo")})
        return 1
    if own:         # con su copia: sigue montándose aunque se borre la escena
        shutil.copyfile(own, f"{to}/intros/{name}.qsb")
    # la receta, antes que la imagen: cuando se ve el fondo ya se sabe cómo entra
    theme.save_json(f"{to}/intros/{name}.json", {"style": style, "seed": seed, "size": size, "colors": cols, "light": bool(r.get("light")), "w": w, "h": h, "live": bool(r.get("live")), "material": kind})
    os.replace(tmp, f"{to}/{name}.jpg")
    emit({"path": f"{to}/{name}.jpg"})
    return 0


# una foto en capas, de lo oscuro a lo claro: de día y de noche. «*» es el acento de la foto
LAYERS = {"relief": {True: ("#4b4b4c", "*", "#b9a58e", "#e2d2c0", "#f7ebde"), False: ("#1d1d1e", "#2f2f30", "#4b4b4c", "*", "#d8cbbd")},
          "brutal": {True: ("#151217", "#a78bf5", "*", "#ffd93d", "#fffdf6"), False: ("#151217", "#33246b", "#7d2a6c", "*", "#ffd93d")}}


def adapted(src, kind, light, out):
    """la foto con el estilo del material: papeles recortados con su sombra (relieve) o tintas planas con contorno y trama (brutal)"""
    w, h = theme.probe(src)
    if not w or not h:
        raise theme.ThemeError(T("No se pudo leer esa imagen"))
    high = max(1, min(1440, round(h * 1920 / w)))        # se trabaja a la mitad y se dibuja en 4K: los bordes salen lisos. De una foto alta, el centro
    size, big = f"1920x{high}", f"3840x{high * 2}!"
    ink = theme.accent(src) or ("#5cc07e" if kind == "relief" else "#ff6b57")
    ink = theme.dress({"primary": ink}, {"material": kind, "light": light})["primary"]
    cols = [ink if c == "*" else c for c in LAYERS[kind][light]]
    if kind == "brutal" and abs((theme.hue(ink) - theme.hue("#ffd93d") + .5) % 1 - .5) < .06:       # dos amarillos seguidos no se distinguen
        cols = [("#7fd0fa" if light else "#fff4dc") if c == "#ffd93d" else c for c in cols]
    with tempfile.TemporaryDirectory() as d:
        run = lambda *a: subprocess.run(["magick", *a], check=True, stdin=subprocess.DEVNULL, capture_output=True, timeout=90)
        # la luz de la foto, sin el detalle menudo y repartida para que cada capa tenga su parte
        run(src + "[0]", "-auto-orient", "-resize", size + "^", "-gravity", "center", "-extent", size, "-colorspace", "Gray", "-statistic", "Median", "9x9", "-kuwahara", "7", "-equalize", "-blur", "0x4", d + "/luz.png")
        cmd = ["-size", big[:-1], "xc:" + cols[0]]
        for i, c in enumerate(cols[1:], 1):
            cut = f"{i * 20}%"
            mask = d + f"/m{i}.png"
            run(d + "/luz.png", "-threshold", cut, "-morphology", "Open", "Disk:4", "-morphology", "Close", "Disk:4", "-define", "connected-components:area-threshold=1600", "-define", "connected-components:mean-color=true", "-connected-components", "4", "-threshold", "50%", "-blur", "0x3", "-resize", big, "-level", "42%,58%", mask)
            one = ["(", "-size", big[:-1], "xc:" + c, mask, "-alpha", "off", "-compose", "CopyOpacity", "-composite", ")"]
            if kind == "relief":
                # sombra larga, canto y filo: cada papel se apoya en el de abajo
                edge, shine = theme.tint(*theme.shift(c, .72)), theme.tint(*theme.shift(c, 1.18))
                cmd += ["(", mask, "-background", "black", "-alpha", "copy", "-channel", "RGB", "-evaluate", "set", "0", "+channel", "-channel", "A", "-blur", "0x16", "-evaluate", "multiply", ".42", "+channel", ")", "-geometry", "+10+20", "-compose", "Over", "-composite"]
                for col, dy in ((edge, "+0+8"), (shine, "+0-3")):
                    cmd += ["(", "-size", big[:-1], "xc:" + col, mask, "-alpha", "off", "-compose", "CopyOpacity", "-composite", ")", "-geometry", dy, "-compose", "Over", "-composite"]
                cmd += [*one, "-geometry", "+0+0", "-compose", "Over", "-composite"]
            else:
                line = d + f"/l{i}.png"
                run(mask, "-morphology", "Dilate", "Disk:5.5", line)
                cmd += ["(", "-size", big[:-1], "xc:#151217", line, "-alpha", "off", "-compose", "CopyOpacity", "-composite", ")", "-geometry", "+0+0", "-compose", "Over", "-composite", *one, "-geometry", "+0+0", "-compose", "Over", "-composite"]
                if i in (2, 3):         # trama de puntos, como en una historieta
                    dots = d + "/puntos.png"
                    run("-size", "36x36", "xc:black", "-fill", "white", "-draw", "circle 9,9 9,14.5", "-draw", "circle 27,27 27,32.5", dots)
                    run("-size", big[:-1], "tile:" + dots, mask, "-compose", "Multiply", "-composite", "-evaluate", "multiply", ".20", d + f"/t{i}.png")
                    cmd += ["(", "-size", big[:-1], "xc:#151217", d + f"/t{i}.png", "-alpha", "off", "-compose", "CopyOpacity", "-composite", ")", "-geometry", "+0+0", "-compose", "Over", "-composite"]
        run(*cmd, "-alpha", "off", "-quality", "93", out)


def adapt_wall(p, path, kind=""):
    """una copia de una foto con el estilo del material, de día y de noche; la original no se toca"""
    kind = kind or settings.load(p)["material"]
    path = os.path.realpath(os.path.expanduser(path))
    if kind not in LAYERS or not os.path.isfile(path) or walls.material(p, path):
        emit({"error": T("Solo se adaptan tus fotos, en relieve o en brutal")})
        return 1
    stem = re.sub(r"[^\w-]+", "-", os.path.splitext(os.path.basename(path))[0]).strip("-")[:40] or "foto"
    to = f"{p.walls}/creados"
    name = f"adaptado-{'relieve' if kind == 'relief' else kind}-{stem}-{hashlib.md5(path.encode()).hexdigest()[:4]}"
    os.makedirs(to, exist_ok=True)
    try:
        src = theme.still(p, path)
        with ThreadPoolExecutor() as many:
            list(many.map(lambda x: adapted(src, kind, x[0], f"{to}/.{name}{x[1]}.jpg"), ((False, "-noche"), (True, ""))))
        for end_ in ("-noche", ""):       # la de día, la última: cuando se ve ya está su noche
            os.replace(f"{to}/.{name}{end_}.jpg", f"{to}/{name}{end_}.jpg")
    except (OSError, subprocess.SubprocessError, theme.ThemeError) as e:
        for end_ in ("-noche", ""):
            if os.path.exists(f"{to}/.{name}{end_}.jpg"):
                os.remove(f"{to}/.{name}{end_}.jpg")
        emit({"error": str(e) if isinstance(e, theme.ThemeError) else T("No se pudo adaptar esa imagen")})
        return 1
    emit({"path": f"{to}/{name}.jpg"})
    return 0


def drop_wall(p, path):
    """borra un fondo hecho aquí; ninguno más"""
    top, name = os.path.split(os.path.realpath(path))
    if top != os.path.realpath(f"{p.walls}/creados") or not name.endswith(".jpg"):
        return 1
    for f in (f"{top}/{name}", f"{top}/{name[:-4]}-noche.jpg", f"{top}/intros/{name[:-4]}.json", f"{top}/intros/{name[:-4]}.qsb"):
        if os.path.exists(f):
            os.remove(f)
    return 0


def region(windows=False):
    """una zona elegida con el ratón, o solo ventanas enteras; "" si se cancela"""
    old = [p for p, _ in procs("slurp")]
    if old:         # pulsado dos veces: el segundo lo quita, en vez de poner otra capa encima
        end(old)
        return ""
    try:
        with open(os.path.expanduser("~/.local/state/mosaiku/colors.json")) as f:
            ink = json.load(f)["primary"][:7]
    except (OSError, ValueError, KeyError):
        ink = "#ffffff"
    # con las ventanas de guía, la que hay bajo el ratón se ilumina de golpe: solo cuando se trata de elegir una
    wins = [f"{w['at'][0]},{w['at'][1]} {w['size'][0]}x{w['size'][1]}" for w in hypr.ask("clients") or [] if w.get("mapped") and not w.get("hidden") and visible(w)] if windows else []
    r = subprocess.run(["slurp", *(["-r"] if windows else ["-d"]), "-b", "#00000066", "-c", ink + "ff", "-s", "#00000000", "-B", "#00000000", "-w", "2"], input="\n".join(wins), capture_output=True, text=True)
    if r.returncode:
        return ""
    time.sleep(.06)     # que la pantalla se pinte ya sin la capa
    return r.stdout.strip()


def visible(w):
    on = {m["activeWorkspace"]["id"] for m in hypr.ask("monitors") or []}
    return w["workspace"]["id"] in on


def output():
    return next((m["name"] for m in hypr.ask("monitors") or [] if m.get("focused")), "")


# ---------------------------------------------------------------- capturas
def shot(p, how="area"):
    if not need("grim, slurp", "grim", "slurp"):
        return 1
    f = pictures("shot") + ".png"
    if how == "full":
        o = output()
        cmd = ["grim", *(["-o", o] if o else []), f]
    else:
        g = region(how == "window")
        if not g:
            return 0
        cmd = ["grim", "-g", g, f]
    if subprocess.run(cmd).returncode:
        notify(T("No se pudo capturar"))
        return 1
    copy_image(f)
    if not ipc(p, "shotEdit" if how == "edit" else "shot", f)[0]:
        notify(T("Captura copiada"), os.path.basename(f), f)
    return 0


def copy_image(f):
    if have("wl-copy"):
        with open(f, "rb") as h:
            subprocess.run(["wl-copy", "--type", "image/png"], stdin=h, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def copy_text(t):
    if have("wl-copy"):
        subprocess.run(["wl-copy"], input=t, text=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def grab():
    g = region()
    if not g:
        return ""
    f = tempfile.mktemp(suffix=".png", prefix="mosaiku-")
    return f if subprocess.run(["grim", "-g", g, f]).returncode == 0 else ""


def ocr_file(f):
    langs = [x for x in out("tesseract", "--list-langs").split()[5:] if x in ("spa", "eng")] or ["eng"]
    big = f + ".big.png"
    # ampliar y pasar a gris ayuda mucho con letra pequeña
    src = big if have("magick") and subprocess.run(["magick", f, "-colorspace", "gray", "-resize", "250%", "-normalize", big], stderr=subprocess.DEVNULL).returncode == 0 else f
    t = out("tesseract", src, "-", "-l", "+".join(langs), "--psm", "6", timeout=60)
    if src == big:
        os.remove(big)
    return re.sub(r"\n{3,}", "\n\n", t).strip()


def ocr(p, f=None):
    if not need("tesseract", "tesseract"):
        return 1
    mine = not f
    f = f or grab()
    if not f:
        return 0
    t = ocr_file(f)
    if mine:
        os.remove(f)
    if t:
        copy_text(t)
        notify(T("Texto copiado"), t[:200])
    else:
        notify(T("No se encontró texto"))
    return 0


def qr_file(f):
    return out("zbarimg", "-q", "--raw", f).strip()


def qr(p, f=None):
    if not need("zbar", "zbarimg"):
        return 1
    mine = not f
    f = f or grab()
    if not f:
        return 0
    t = qr_file(f)
    if mine:
        os.remove(f)
    if t:
        copy_text(t)
        notify(T("Código QR copiado"), t[:200])
    else:
        notify(T("No hay ningún código QR"))
    return 0


def pick(p):
    if not need("hyprpicker", "hyprpicker"):
        return 1
    c = out("hyprpicker", "-f", "hex", "-r", timeout=120).strip()
    if re.fullmatch(r"#?[0-9a-fA-F]{6}", c):
        copy_text(c)
        notify(T("Color copiado"), c)
    return 0


# ---------------------------------------------------------------- grabación
def recording():
    return [x for x, _ in procs("wf-recorder")]


def rec(p, how="area", sound="on"):
    ps = recording()
    if ps:
        for x in ps:
            os.kill(x, signal.SIGINT)
        t = time.time() + 10
        while recording() and time.time() < t:
            time.sleep(.1)
        try:
            with open(f"{p.state}/rec") as h:
                f = h.read().strip()
            os.remove(f"{p.state}/rec")
        except OSError:
            f = ""
        ipc(p, "recording", "")
        if f and os.path.exists(f):
            ipc(p, "shot", f)
        return 0
    if not need("wf-recorder", "wf-recorder", "slurp"):
        return 1
    f = pictures("rec") + ".mp4"
    cmd = ["wf-recorder", "-f", f, "-x", "yuv420p"]
    if how == "full":
        o = output()
        cmd += ["-o", o] if o else []
    else:
        g = region()
        if not g:
            return 0
        cmd += ["-g", g]
    sink = out("pactl", "get-default-sink").strip() if have("pactl") and sound != "mute" else ""
    if sink:
        cmd.append(f"--audio={sink}.monitor")
    os.makedirs(p.state, exist_ok=True)
    with open(f"{p.state}/rec", "w") as h:
        h.write(f)
    spawn(cmd)
    time.sleep(.6)
    if not recording():
        notify(T("No se pudo grabar"), T("wf-recorder se cerró al empezar"))
        return 1
    ipc(p, "recording", str(int(time.time())))
    return 0


# ---------------------------------------------------------------- volumen y brillo
def vol(p, what):
    if what == "mute":
        subprocess.run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])
    elif what == "micmute":
        subprocess.run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"])
    elif re.fullmatch(r"[+-]\d+", what):
        subprocess.run(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", f"{what[1:]}%{what[0]}"])
    else:
        return 2
    ipc(p, "osd", "mic" if what == "micmute" else "vol")
    return 0


def screens(p, fresh=False):
    """[{id, name, value}] de las pantallas con brillo que se puede cambiar; ddcutil tarda, así que se recuerda"""
    cache = f"{p.cache}/bright.json"
    try:
        if not fresh and time.time() - os.path.getmtime(cache) < 86400:
            with open(cache) as f:
                return json.load(f)
    except (OSError, ValueError):
        pass
    found = []
    for ln in out("brightnessctl", "-l", "-m", "-c", "backlight").splitlines():
        x = ln.split(",")
        if len(x) >= 4:
            found.append({"id": "bl:" + x[0], "name": T("Pantalla del portátil"), "value": int(x[3].rstrip("%") or 0)})
    if have("ddcutil"):
        for b in out("ddcutil", "detect", "--brief", timeout=40).split("\n\n"):
            bus, con = re.search(r"/dev/i2c-(\d+)", b), re.search(r"DRM.connector:\s*card\d+-(\S+)", b)
            if b.strip().startswith("Display") and bus:
                v = re.search(r"C\s+(\d+)\s+(\d+)", out("ddcutil", "--bus", bus[1], "getvcp", "10", "--brief"))
                if v:
                    found.append({"id": "ddc:" + bus[1], "name": con[1] if con else "Monitor", "value": round(100 * int(v[1]) / max(1, int(v[2])))})
    os.makedirs(p.cache, exist_ok=True)
    with open(cache, "w") as f:
        json.dump(found, f)
    return found


def bright(p, what="get", which=""):
    ss = screens(p, what == "scan")
    if what in ("get", "scan"):
        print(json.dumps(ss))
        return 0
    m = re.fullmatch(r"([+-]?)(\d+)", what)
    if not m:
        return 2
    last = None
    for s in ss:
        if which and s["id"] != which:
            continue
        v = max(1, min(100, {"+": s["value"] + int(m[2]), "-": s["value"] - int(m[2])}.get(m[1], int(m[2]))))
        kind, n = s["id"].split(":", 1)
        subprocess.run(["brightnessctl", "-d", n, "s", f"{v}%"] if kind == "bl" else ["ddcutil", "--bus", n, "--noverify", "setvcp", "10", str(v)],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        s["value"] = last = v
    with open(f"{p.cache}/bright.json", "w") as f:
        json.dump(ss, f)
    if last is not None and m[1]:
        ipc(p, "osdBright", last)
    return 0


def night(p, what="toggle"):
    s = settings.load(p)["night"]
    on, temp = s["on"], s["temp"]
    if what.isdigit():
        on, temp = True, max(1500, min(6500, int(what)))
    elif what != "apply":
        on = {"on": True, "off": False}.get(what, not on)
    if what != "apply":
        settings.update(p, **{"night.on": on, "night.temp": temp})
    if on and not need("hyprsunset", "hyprsunset"):
        return 1
    if on:
        if not procs("hyprsunset"):
            spawn(["hyprsunset", "-t", str(temp)])
        else:
            hypr.hyprctl("hyprsunset", "temperature", str(temp))
    else:
        end([x for x, _ in procs("hyprsunset")])
    return 0


# ---------------------------------------------------------------- micrófono sin ruido
NOISE = """# Mosaiku: micrófono sin ruido (RNNoise)
context.modules = [
  {{ name = libpipewire-module-filter-chain
    flags = [ nofail ]
    args = {{
      node.description = "{name}"
      media.name = "{name}"
      filter.graph = {{ nodes = [ {{ type = ladspa name = rnnoise plugin = librnnoise_ladspa label = noise_suppressor_mono
        control = {{ "VAD Threshold (%)" = {vad:.1f} "VAD Grace Period (ms)" = 200 "Retroactive VAD Grace (ms)" = 0 }} }} ] }}
      audio.rate = 48000
      capture.props = {{ node.name = "capture.mosaiku_mic" node.passive = true audio.rate = 48000 audio.channels = 1 audio.position = [ MONO ] }}
      playback.props = {{ node.name = "mosaiku_mic" media.class = Audio/Source audio.rate = 48000 audio.channels = 1 audio.position = [ MONO ] }}
    }}
  }}
]
"""
CHAIN = "filter-chain.service"


def noise_ready():
    return any(os.path.exists(f"{d}/ladspa/librnnoise_ladspa.so") for d in ("/usr/lib", "/usr/lib64"))


def noise(p, what="toggle"):
    s = settings.load(p)["noise"]
    if what == "status":
        print(json.dumps({"ready": noise_ready(), "on": s["on"]}))
        return 0
    on = {"on": True, "off": False, "apply": s["on"]}.get(what, not s["on"])
    if on and not noise_ready():
        notify(T("Falta un programa"), T("Instala %1 para usar esto", "noise-suppression-for-voice"))
        return 1
    settings.update(p, **{"noise.on": on})
    path = f"{p.xdg}/pipewire/filter-chain.conf.d/mosaiku-mic.conf"
    j = Journal(p, "runtime")
    was = subprocess.run(["systemctl", "--user", "is-enabled", "-q", CHAIN], stderr=subprocess.DEVNULL).returncode == 0
    if on:
        j.write(path, NOISE.format(name=T("Micrófono sin ruido"), vad=float(s["vad"])), generated=True)
        j.service(CHAIN, True, was)
        subprocess.run(["systemctl", "--user", "restart", CHAIN], stderr=subprocess.DEVNULL)
    elif os.path.exists(path):
        os.remove(path)
        others = [f for f in os.listdir(os.path.dirname(path)) if f.endswith(".conf")]
        if others or not was:
            subprocess.run(["systemctl", "--user", "try-restart", CHAIN], stderr=subprocess.DEVNULL)
        else:
            j.service(CHAIN, False, was)
    return 0


def noise_test(p):
    """graba cinco segundos con los dos micrófonos a la vez y los reproduce: primero tal cual, luego limpio"""
    d = tempfile.mkdtemp(prefix="mosaiku-")
    a, b = f"{d}/a.wav", f"{d}/b.wav"
    raw = out("pactl", "get-default-source").strip()
    if raw == "mosaiku_mic" or not raw:
        raw = next((x.split("\t")[1] for x in out("pactl", "list", "short", "sources").splitlines() if ".monitor" not in x and "mosaiku_mic" not in x), "")
    if not raw:
        print(json.dumps({"error": T("No hay ningún micrófono")}))
        return 1
    ps = [subprocess.Popen(["pw-record", "--target", t, "--rate", "48000", "--channels", "1", f], stderr=subprocess.DEVNULL) for t, f in ((raw, a), ("mosaiku_mic", b))]
    time.sleep(5)
    for x in ps:
        x.send_signal(signal.SIGINT)
        x.wait(3)
    print(json.dumps({"raw": a, "clean": b}))
    return 0


# ---------------------------------------------------------------- cámara
def camera_ready():
    mod = os.path.isdir("/sys/module/v4l2loopback") or bool(out("modinfo", "-n", "v4l2loopback"))
    plug = any(os.path.exists(x) for x in ("/usr/lib/obs-plugins/obs-backgroundremoval.so", os.path.expanduser("~/.config/obs-studio/plugins/obs-backgroundremoval")))
    return {"obs": have("obs"), "module": mod, "plugin": plug, "camera": any(os.path.exists(f"/dev/video{i}") for i in range(10))}


def obs_scene(p, s):
    """perfil y escenas propios de OBS; los de la persona no se tocan"""
    top = f"{p.xdg}/obs-studio"
    dev = next((f"/dev/video{i}" for i in range(10) if os.path.exists(f"/dev/video{i}") and "OBS" not in read(f"/sys/class/video4linux/video{i}/name")
                and "Mosaiku" not in read(f"/sys/class/video4linux/video{i}/name")), "/dev/video0")
    f = {"enabled": True, "id": "background_removal", "name": "Mosaiku", "mixers": 0, "settings": {
        "blur_background": 8 if s["effect"] == "blur" else 0, "threshold": 0.5, "useGPU": "cpu", "model_select": "models/mediapipe.with_runtime_opt.ort", "advanced": False}}
    cam = {"id": "v4l2_input", "versioned_id": "v4l2_input", "name": "Cámara", "enabled": True, "settings": {"device_id": dev, "input": 0, "auto_reset": True}, "filters": [f], "mixers": 0}
    items, sources = [], [cam]
    if s["effect"] == "image" and os.path.isfile(s["image"]):
        sources.insert(0, {"id": "image_source", "versioned_id": "image_source", "name": "Fondo", "enabled": True, "settings": {"file": s["image"]}, "mixers": 0})
    fit = {"visible": True, "locked": True, "bounds_type": 3, "bounds_align": 0, "bounds": {"x": 1280.0, "y": 720.0}, "pos": {"x": 0.0, "y": 0.0}, "scale": {"x": 1.0, "y": 1.0}, "align": 5}
    for i, x in enumerate(sources, 1):
        items.append({"name": x["name"], "id": i, **fit})
    scene = {"id": "scene", "versioned_id": "scene", "name": "Mosaiku", "enabled": True, "mixers": 0, "settings": {"custom_size": False, "id_counter": len(items), "items": items}}
    os.makedirs(f"{top}/basic/scenes", exist_ok=True)
    os.makedirs(f"{top}/basic/profiles/Mosaiku", exist_ok=True)
    j = Journal(p, "runtime")
    j.write(f"{top}/basic/scenes/Mosaiku.json", json.dumps({"name": "Mosaiku", "current_scene": "Mosaiku", "current_program_scene": "Mosaiku",
            "scene_order": [{"name": "Mosaiku"}], "sources": [*sources, scene]}, indent=1), generated=True)
    j.write(f"{top}/basic/profiles/Mosaiku/basic.ini", "[General]\nName=Mosaiku\n\n[Video]\nBaseCX=1280\nBaseCY=720\nOutputCX=1280\nOutputCY=720\nFPSCommon=30\n", generated=True)


def camera(p, what="toggle"):
    s = settings.load(p)["camera"]
    if what == "status":
        print(json.dumps(camera_ready()))
        return 0
    on = {"on": True, "off": False}.get(what, not s["on"])
    mark = f"{p.state}/obs.pid"
    if on:
        r = camera_ready()
        why = T("No hay ninguna cámara conectada") if not r["camera"] else T("Falta OBS Studio") if not r["obs"] else \
            T("Falta el complemento obs-backgroundremoval") if not r["plugin"] else T("Falta el módulo de cámara virtual (v4l2loopback)") if not r["module"] else ""
        if why:
            notify(T("Efectos de cámara"), why)
            return 1
        if procs("obs"):
            notify(T("Efectos de cámara"), T("OBS ya está abierto: ciérralo y vuelve a intentarlo"))
            return 1
        obs_scene(p, s)
        x = spawn(["obs", "--profile", "Mosaiku", "--collection", "Mosaiku", "--scene", "Mosaiku", "--startvirtualcam", "--minimize-to-tray", "--disable-shutdown-check", "--multi"])
        os.makedirs(p.state, exist_ok=True)
        with open(mark, "w") as f:
            f.write(str(x.pid))
    else:
        try:
            with open(mark) as f:
                mine = int(f.read())
            os.remove(mark)
        except (OSError, ValueError):
            mine = 0
        end([x for x, _ in procs("obs") if x == mine], 6)      # solo el que abrimos nosotros
    settings.update(p, **{"camera.on": on})
    return 0


def read(path):
    try:
        with open(path) as f:
            return f.read()
    except OSError:
        return ""


def read_bytes(path):
    try:
        with open(path, "rb") as f:
            return f.read()
    except OSError:
        return b""


# ---------------------------------------------------------------- apps, energía, juego
def entry(app_id):
    """el lanzador de una app, sin sus acciones"""
    for d in (os.path.expanduser("~/.local/share/applications"), "/usr/local/share/applications", "/usr/share/applications"):
        t = read(f"{d}/{app_id}").split("\n[Desktop Action")[0]
        if t:
            return t
    return ""


def desktop_exec(app_id):
    m = re.search(r"(?m)^Exec=(.+)$", entry(app_id))
    return re.sub(r"\s*%[a-zA-Z]", "", m[1]) if m else ""


def app(p, kind):
    """la orden que abre la terminal, los archivos, el navegador o el editor"""
    if kind == "editor":
        cmd, tty = editor(p)
        t = app(p, "terminal")
        return f"{t} {'--' if 'gnome-terminal' in t else '-e'} {cmd}" if tty else cmd
    v = settings.load(p)["apps"].get(kind, "")
    # si la elegida ya no está instalada, la que tenga el sistema
    cmd = desktop_exec(v) if v.endswith(".desktop") else v
    if cmd and shutil.which(shlex.split(cmd)[0]):
        return cmd
    if kind == "browser":
        return desktop_exec(out("xdg-settings", "get", "default-web-browser").strip()) or "firefox"
    if kind == "files":
        return desktop_exec(out("xdg-mime", "query", "default", "inode/directory").strip()) or next((x for x in ("dolphin", "nautilus", "thunar") if have(x)), "xdg-open .")
    return next((x for x in ("kitty", "foot", "alacritty", "ghostty", "wezterm", "konsole", "gnome-terminal") if have(x)), "xterm")


def editor(p):
    """(su orden, si corre dentro de una terminal)"""
    v = settings.load(p)["apps"].get("editor", "")
    if v == EDIT or not v and have("nvim"):
        return "nvim", True
    cmd = desktop_exec(v) if v else ""
    return (cmd, "Terminal=true" in entry(v)) if cmd else (next((x for x in ("nvim", "vim", "nano") if have(x)), "vi"), True)


def edit(p, files):
    launch(" ".join([app(p, "editor"), *map(shlex.quote, files)]))
    return 0


def launch(cmd):
    """abre una app fuera de la interfaz; con uwsm, en su propia unidad"""
    env = {k: v for k, v in os.environ.items() if not k.startswith(("QS_", "QT_QPA_PLATFORM", "MALLOC_CONF"))}
    pre = ["uwsm", "app", "--"] if have("uwsm") and os.environ.get("UWSM_FINALIZE_VARNAMES") else []
    subprocess.Popen([*pre, "sh", "-c", cmd], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True, env=env, cwd=os.path.expanduser("~"))


# las notas de config/tmux/tmux.conf, en inglés
TMUX_KEYS = {"Enviar el prefijo al programa": "Pass the prefix to the program", "Ver estos atajos": "See these shortcuts", "Volver a leer la configuración": "Read the configuration again",
             "Panel nuevo debajo": "New pane below", "Panel nuevo al lado": "New pane beside", "Cerrar el panel": "Close the pane", "Pestaña nueva": "New tab", "Cambiar el nombre de la pestaña": "Rename the tab",
             "Cerrar la pestaña": "Close the tab", "Pestaña anterior": "Previous tab", "Pestaña siguiente": "Next tab", "Mover la pestaña a la izquierda": "Move the tab left", "Mover la pestaña a la derecha": "Move the tab right",
             "Sesión nueva": "New session", "Cambiar el nombre de la sesión": "Rename the session", "Cerrar la sesión": "Close the session", "Sesión anterior": "Previous session", "Sesión siguiente": "Next session",
             "Empezar a seleccionar": "Start selecting", "Copiar lo seleccionado": "Copy the selection", **{f"Ir a la pestaña {i}": f"Go to tab {i}" for i in range(1, 10)},
             **{f"{es} {a}": f"{en} {b}" for es, en, where in (("Ir al panel de", "Go to the pane", (("arriba", "above"), ("abajo", "below"), ("la izquierda", "on the left"), ("la derecha", "on the right"))),
                                                               ("Estirar el panel hacia", "Stretch the pane", (("arriba", "up"), ("abajo", "down"), ("la izquierda", "left"), ("la derecha", "right")))) for a, b in where}}

def tmux_keys(p):
    """los atajos de la configuración de tmux, con lo que haya cambiado la persona; se leen en un tmux aparte para no contar los de fábrica"""
    import tempfile
    from .apps import tmux_conf
    from .i18n import LANG
    if not need("tmux", "tmux"):
        return 1
    names = {"C": "Ctrl", "M": "Alt", "S": "Mayús" if LANG == "es" else "Shift", "Space": "Espacio" if LANG == "es" else "Space", "Enter": "Intro" if LANG == "es" else "Enter", "Escape": "Escape",
             **({"Left": "Izquierda", "Right": "Derecha", "Up": "Arriba", "Down": "Abajo"} if LANG == "es" else {})}
    # las letras sueltas se dejan como están: r y R no son lo mismo
    say = lambda k: "+".join(names.get(x, x) if len(k) > 1 else x for x in k.replace("\\", "").split("-"))
    with tempfile.TemporaryDirectory() as d:
        run = lambda *a: subprocess.run(["tmux", "-S", d + "/s", *a], capture_output=True, text=True, stdin=subprocess.DEVNULL, env={**os.environ, "TMUX": ""}).stdout
        clear = [x for t in ("prefix", "root", "copy-mode", "copy-mode-vi") for x in ("unbind-key", "-a", "-T", t, ";")]
        text = run("-f", "/dev/null", "start-server", ";", *clear, "source-file", tmux_conf(p), ";", "show-options", "-gv", "prefix", ";",
                   *[x for t in ("prefix", "root", "copy-mode-vi") for x in ("list-keys", "-aN", "-T", t, "-P", t, ";")][:-1])
        run("kill-server")
    first, *lines = text.splitlines() or [""]
    rows = [x.split(None, 2) for x in lines]
    where = {"prefix": say(first) + ", ", "root": "", "copy-mode-vi": T("al copiar") + ", "}
    for t, k, note in (r for r in rows if len(r) == 3 and r[0] in where):
        note = note if LANG == "es" else TMUX_KEYS.get(note, note)
        print(f"  {where[t] + say(k):<30}{note}")
    return 0 if rows else 1


def open_tmux(p, keys=False):
    """kitty (o la terminal elegida, si no está) con la última sesión de tmux, o una nueva (Work) si no hay; sin tmux, la terminal sola. keys = la lista de atajos"""
    if not keys and not have("tmux"):
        return open_(p, "terminal")
    if keys and not need("tmux", "tmux"):
        return 1
    t = "kitty" if have("kitty") else app(p, "terminal")
    do = f"{p.bin}/mosaiku tmux-keys | less -R" if keys else "tmux attach || tmux new -s Work"
    launch(f"{t} {'--' if 'gnome-terminal' in t else '-e'} sh -c '{do}'")
    return 0


def open_(p, kind):
    if kind in ("tmux", "tmux-keys"):
        return open_tmux(p, kind != "tmux")
    if kind not in ("terminal", "files", "browser", "editor"):
        return 2
    launch(app(p, kind))
    return 0


def term(p, *cmd):
    """una orden de mosaiku en la terminal de la persona; al acabar espera una tecla para que se pueda leer"""
    t = app(p, "terminal")
    launch(f"{t} {'--' if 'gnome-terminal' in t else '-e'} sh -c '{p.bin}/mosaiku {' '.join(cmd)}; printf \"\\n%s\" \"{T('Intro para cerrar')}\"; read _'")
    return 0


def power(p, what):
    if what == "logout":
        if have("uwsm") and out("uwsm", "check", "is-active"):
            subprocess.run(["uwsm", "stop"])
        else:
            hypr.hyprctl("dispatch", "hl.dsp.exit()")
        return 0
    cmd = {"off": ["systemctl", "poweroff"], "reboot": ["systemctl", "reboot"], "sleep": ["systemctl", "suspend"]}.get(what)
    if not cmd:
        return 2
    return subprocess.run(cmd).returncode


def updates(p):
    """[paquete, ...] pendientes; la lista vacía también es una respuesta"""
    print(json.dumps([x.split()[0] for x in out("checkupdates", timeout=90).splitlines() if x.strip()]))
    return 0


# ---------------------------------------------------------------- la propia versión de Mosaiku
LATEST = "https://api.github.com/repos/craozy/mosaiku/releases/latest"


def version_now():
    try:
        with open(f"{REPO}/VERSION") as f:
            return f.read().strip()
    except OSError:
        return ""


def number(v):
    m = re.fullmatch(r"v?(\d{1,4})\.(\d{1,4})\.(\d{1,4})", str(v))
    return tuple(map(int, m.groups())) if m else ()


def release(p, now=False):
    """si hay una versión más nueva publicada. Pregunta a GitHub una vez al día como mucho, sin decirle nada de este equipo"""
    f, mine, d = f"{p.state}/release.json", version_now(), {}
    try:
        with open(f) as h:
            d = json.load(h)
        if not isinstance(d, dict):
            d = {}
    except (OSError, ValueError):
        pass
    if now or not 0 <= time.time() - (d.get("asked") or 0) < 20 * 3600:
        try:
            r = fetch(LATEST)
            if number(r["tag_name"]):
                d["latest"] = r["tag_name"].lstrip("v")
            d["asked"] = int(time.time())
        except (OSError, ValueError, KeyError, TypeError):
            emit({"mine": mine, "error": "net", **({"new": d["latest"]} if number(d.get("latest")) > number(mine) else {})})
            return 0
    new = d["latest"] if number(d.get("latest")) > number(mine) else ""
    first = bool(new) and d.get("told") != new         # de cada una se avisa una vez
    if first:
        d["told"] = new
    theme.save_json(f, d)
    emit({"mine": mine, "new": new, "first": first})
    return 0


def upgrade(p):
    """trae lo último a la carpeta desde la que se instaló y actualiza. Si alguien trabaja en ella, no la toca"""
    from . import actions
    d = actions.source(p)
    git = lambda *a: subprocess.run(["git", "-C", d, *a], stdin=subprocess.DEVNULL, capture_output=True, text=True, env={**os.environ, "GIT_TERMINAL_PROMPT": "0"})
    why = ("" if d else T("No se encuentra la carpeta de Mosaiku. Descárgala y ejecuta ./install.sh en ella."))
    if not why and git("rev-parse", "--git-dir").returncode:
        why = T("%1 no es un repositorio de git: descarga la versión nueva y ejecuta ./install.sh en ella.", d)
    if not why and git("status", "--porcelain", "--untracked-files=no").stdout.strip():
        why = T("En %1 hay cambios sin guardar. Guárdalos y ejecuta «git pull» y «mosaiku update».", d)
    if not why and git("branch", "--show-current").stdout.strip() != "main":
        why = T("%1 no está en la rama main. Cámbiala y ejecuta «git pull» y «mosaiku update».", d)
    if not why:
        print(T("Trayendo la versión nueva…"), flush=True)
        r = git("pull", "--ff-only")
        why = r.stderr.strip() if r.returncode else ""
    if why:
        print(why)
        return 1
    return subprocess.run([sys.executable, "-P", "-m", "mosaiku", "update"], env={**os.environ, "PYTHONPATH": d}).returncode


# ---------------------------------------------------------------- red: tiempo y letras
UA = {"User-Agent": "mosaiku-shell"}


def fetch(url, timeout=12):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=timeout) as r:
        return json.load(r)


def weather(p, city=""):
    """open-meteo (sin clave). La ciudad la pone la persona: sin ciudad no se pregunta nada fuera"""
    if not city:
        print(json.dumps({"error": "city"}))
        return 0
    try:
        g = fetch("https://geocoding-api.open-meteo.com/v1/search?" + urllib.parse.urlencode({"name": city, "count": 1, "language": "es"})).get("results")
        if not g:
            print(json.dumps({"error": "unknown"}))
            return 0
        g = g[0]
        w = fetch("https://api.open-meteo.com/v1/forecast?" + urllib.parse.urlencode({"latitude": g["latitude"], "longitude": g["longitude"], "timezone": "auto", "forecast_days": 4,
                  "current": "temperature_2m,apparent_temperature,weather_code,wind_speed_10m,is_day", "daily": "weather_code,temperature_2m_max,temperature_2m_min"}))
        d = w["daily"]
        print(json.dumps({"place": g["name"], "temp": round(w["current"]["temperature_2m"]), "feels": round(w["current"]["apparent_temperature"]),
                          "wind": round(w["current"]["wind_speed_10m"]), "code": w["current"]["weather_code"], "day": w["current"]["is_day"],
                          "days": [{"date": d["time"][i], "code": d["weather_code"][i], "max": round(d["temperature_2m_max"][i]), "min": round(d["temperature_2m_min"][i])} for i in range(1, 4)]}))
    except Exception:
        print(json.dumps({"error": "net"}))
    return 0


def lyrics(p, artist, title, length="0"):
    """lrclib.net; [[segundo, línea], ...]"""
    key = re.sub(r"[^\w-]+", "_", f"{artist}-{title}".lower()).encode()[:200].decode(errors="ignore")
    path = f"{p.cache}/lyrics/{key}.json"
    if os.path.exists(path):
        print(read(path))
        return 0
    try:
        r = fetch("https://lrclib.net/api/search?" + urllib.parse.urlencode({"track_name": title, "artist_name": artist}))
        n = float(length or 0)
        best = sorted((x for x in r if x.get("syncedLyrics")), key=lambda x: abs((x.get("duration") or 0) - n))
        rows = []
        for ln in (best[0]["syncedLyrics"] if best else "").splitlines():
            m = re.match(r"\[(\d+):(\d+(?:\.\d+)?)\]\s*(.*)", ln)
            if m:
                rows.append([int(m[1]) * 60 + float(m[2]), m[3]])
        res = json.dumps(rows)
    except Exception:
        print("[]")
        return 0
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(res)
    print(res)
    return 0


def apps_list(p):
    """apps que pueden ser la terminal, los archivos o el navegador, para Ajustes"""
    want = {"terminal": "TerminalEmulator", "files": "FileManager", "browser": "WebBrowser", "editor": "TextEditor"}
    res = {k: [] for k in want}
    for d in ("/usr/share/applications", os.path.expanduser("~/.local/share/applications")):
        for n in sorted(os.listdir(d)) if os.path.isdir(d) else []:
            t = read(f"{d}/{n}").split("\n[Desktop Action")[0]
            cat, name = re.search(r"(?m)^Categories=(.*)$", t), re.search(r"(?m)^Name=(.*)$", t)
            if n == "nvim.desktop" and entry(EDIT):
                continue        # el nuestro abre la terminal elegida; el suyo, la que el sistema encuentre
            if cat and name and ("NoDisplay=true" not in t or n == EDIT):
                for k, c in want.items():
                    if c in cat[1].split(";"):
                        res[k].append({"id": n, "name": name[1]})
    print(json.dumps(res))
    return 0


def activity(p):
    """horas con el equipo encendido por día, el último año (journalctl --list-boots)"""
    days = {}
    try:
        for b in json.loads(out("journalctl", "--list-boots", "-o", "json", timeout=30) or "[]"):
            a, z = b["first_entry"] / 1e6, b["last_entry"] / 1e6
            while a < z:
                end_ = time.mktime(time.localtime(a)[:3] + (0, 0, 0, 0, 0, -1)) + 86400
                d = time.strftime("%Y-%m-%d", time.localtime(a))
                days[d] = days.get(d, 0) + (min(z, end_) - a) / 3600
                a = max(end_, a + 1)
    except (ValueError, KeyError):
        pass
    print(json.dumps({k: round(v, 1) for k, v in days.items()}))
    return 0
