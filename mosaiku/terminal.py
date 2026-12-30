"""La terminal desde Ajustes: el prompt de zsh y lo básico de kitty. Lo que no se ha tocado se queda como lo tenga la persona."""
import json
import os
import re
import shutil
import subprocess


def read(path):
    try:
        with open(path, errors="replace") as f:
            return f.read()
    except OSError:
        return ""


PROMPTS = ("ruta", "minimo", "lineas", "bloques", "capsulas")
CURSORS = ("block", "beam", "underline")
# opción de kitty -> cómo sale del ajuste; None = sin tocar
KEYS = {
    "font_family": lambda t: f'family="{t["font"]}"' if re.fullmatch(r"[\w .+\-]{1,80}", t["font"]) else None,
    "font_size": lambda t: f'{max(6, min(40, float(t["size"]))):g}' if t["size"] else None,
    "window_padding_width": lambda t: str(max(0, min(60, int(t["pad"])))) if t["pad"] >= 0 else None,
    "background_opacity": lambda t: f'{max(30, min(100, int(t["opacity"]))) / 100:g}' if t["opacity"] else None,
    "cursor_shape": lambda t: t["cursor"] if t["cursor"] in CURSORS else None,
    "cursor_trail": lambda t: str(int(t["trail"] > 0)) if t["trail"] >= 0 else None,
}


def kitty_lines(s):
    return [f"{k} {v}" for k, f in KEYS.items() if "term" in s and (v := f(s["term"])) is not None]


def prompt_file(paths):
    return f"{paths.state}/prompt"


def write_prompt(paths, s):
    """lo que lee config/zsh/mosaiku.zsh en cada turno: el estilo y si el tema es claro"""
    p = s["term"]["prompt"]
    os.makedirs(paths.state, exist_ok=True)
    tmp = prompt_file(paths) + ".tmp"
    with open(tmp, "w") as f:
        f.write(f"{p if p in PROMPTS else PROMPTS[0]} {'light' if s['light'] else 'dark'}\n")
    os.replace(tmp, prompt_file(paths))


def apply(paths, s):
    """solo lo de la terminal, sin volver a calcular colores; las ventanas de kitty abiertas lo toman al momento"""
    from .journal import Journal
    from .theme import HEAD, with_block
    write_prompt(paths, s)
    d = f"{paths.xdg}/kitty"
    if not os.path.isdir(d) and not shutil.which("kitty"):
        return
    old = read(f"{d}/mosaiku.conf") or f"# {HEAD}\n"
    keep = [x for x in old.splitlines() if x.split(" ")[0] not in KEYS]
    j = Journal(paths, "runtime")
    j.write(f"{d}/mosaiku.conf", "\n".join([*keep, *kitty_lines(s)]) + "\n", generated=True)
    mine = read(f"{d}/kitty.conf")
    new = with_block(mine, "include mosaiku.conf")
    if new != mine:
        j.write(f"{d}/kitty.conf", new)
    subprocess.run(["pkill", "-USR1", "--older", "3", "-x", "kitty"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def fonts():
    """las de ancho fijo que hay instaladas"""
    out = set()
    for space in ("mono", "dual", "charcell"):
        try:
            r = subprocess.run(["fc-list", f":spacing={space}", "family"], capture_output=True, text=True, timeout=10).stdout
        except (OSError, subprocess.TimeoutExpired):
            r = ""
        out |= {x.split(",")[0].strip() for x in r.splitlines()}
    return sorted((f for f in out if f and not re.search(r"symbol|emoji|icon|signwriting", f, re.I)), key=str.casefold)


# lo que kitty usa de verdad, con sus archivos y sus «include» ya resueltos
ASK = """
import json, os, sys
from kitty.config import load_config
f = os.path.expanduser(sys.argv[-1])
o = load_config(*([f] if os.path.exists(f) else []))
print(json.dumps({"font": getattr(o.font_family, "family", None) or str(o.font_family), "size": o.font_size, "pad": round(o.window_padding_width.left), "opacity": round(o.background_opacity * 100),
                  "cursor": {1: "block", 2: "beam", 3: "underline"}.get(o.cursor_shape, "block"), "trail": int(bool(o.cursor_trail))}))
"""


def now(paths):
    try:
        r = subprocess.run(["kitty", "+runpy", ASK, f"{paths.xdg}/kitty/kitty.conf"], capture_output=True, text=True, timeout=10)
        n = json.loads(r.stdout.strip().splitlines()[-1])
    except (OSError, ValueError, IndexError, subprocess.TimeoutExpired):
        return {"font": "", "size": 11, "pad": 0, "opacity": 100, "cursor": "block", "trail": 0}
    if n["font"] in ("monospace", "auto", ""):
        try:
            n["font"] = subprocess.run(["fc-match", "monospace", "family"], capture_output=True, text=True, timeout=5).stdout.split(",")[0].strip()
        except (OSError, subprocess.TimeoutExpired):
            pass
    return n


def show(paths, s):
    """lo que necesita la página de Ajustes"""
    from .theme import ansi, plain
    try:
        with open(paths.colors) as f:
            c = plain(json.load(f))
        pal = {"palette": ansi(c, s["light"]), "bg": c["surface_container_low"], "fg": c["on_surface"], "cur": c["primary"]}
    except (OSError, ValueError, KeyError):
        pal = {}
    rc = read(f"{paths.home}/.zshrc")
    print(json.dumps({**pal, "now": now(paths), "fonts": fonts(), "kitty": bool(shutil.which("kitty")), "zsh": "config/zsh/mosaiku.zsh" in rc,
                      "p10k": bool(re.search(r"(?m)^[^#\n]*(powerlevel10k|p10k\.zsh)", rc))}, ensure_ascii=False))
    return 0
