"""Colores a partir del fondo: matugen saca los roles de Material 3 y de ahí salen la interfaz, las apps y la imagen teñida.
"""
import colorsys
import configparser
import hashlib
import json
import math
import os
import re
import shutil
import subprocess

from . import settings, terminal, walls, webapps
from .i18n import T
from .journal import Journal
from .paths import REPO

# nombre -> el color del que sale la paleta
PALETTES = {
    "violet": "#7f56d9", "wine": "#a83e5c", "denim": "#3f6bc4", "slate": "#566f8c", "moss": "#5f8a3c", "sand": "#b89650", "mint": "#2fae82",
    "peach": "#e08a56", "sky": "#2f9fd0", "plum": "#a64fb5", "lemon": "#bfa92a", "ocean": "#1f8a96", "rust": "#b2542a", "ash": "",
    "forest": "#2f8f55", "dusk": "#6a63c4", "amber": "#d6962a", "coral": "#e0614f", "teal": "#24a69a",
}
MARK = "# >>> mosaiku >>>", "# <<< mosaiku <<<"


class ThemeError(Exception):
    pass


def matugen(what, light, scheme):
    cmd = ["matugen", *what, "-m", "light" if light else "dark", "-t", scheme, "-j", "hex", "--dry-run"]
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, stdin=subprocess.DEVNULL, timeout=60)
    except FileNotFoundError:
        raise ThemeError("falta matugen") from None
    if r.returncode or "{" not in r.stdout:
        raise ThemeError((r.stderr or r.stdout).strip().split("\n")[0][:200] or "matugen no respondió")
    mode = "light" if light else "dark"
    out = {}
    for k, v in json.loads(r.stdout[r.stdout.index("{"):])["colors"].items():
        c = v[mode]
        out[k] = (c["color"] if isinstance(c, dict) else c)[:7]
    return out


def rotate(color, deg):
    r, g, b = (int(color[i:i + 2], 16) / 255 for i in (1, 3, 5))
    h, l, s = colorsys.rgb_to_hls(r, g, b)
    return "#%02x%02x%02x" % tuple(round(x * 255) for x in colorsys.hls_to_rgb((h + deg / 360) % 1, l, s))


def vivid(color):
    """cuánto color tiene de verdad: un casi negro puede salir muy saturado y no verse de ningún color"""
    v = [int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return max(v) - min(v)


def contrast(a, b):
    def lum(c):
        v = [int(c[i:i + 2], 16) / 255 for i in (1, 3, 5)]
        v = [x / 12.92 if x <= .03928 else ((x + .055) / 1.055) ** 2.4 for x in v]
        return .2126 * v[0] + .7152 * v[1] + .0722 * v[2]
    a, b = sorted((lum(a), lum(b)), reverse=True)
    return (a + .05) / (b + .05)


def grey(c):
    """los mismos tonos sin color, para la paleta ceniza y los fondos en blanco y negro"""
    out = {}
    for k, v in c.items():
        if "error" in k:
            out[k] = v
            continue
        r, g, b = (int(v[i:i + 2], 16) for i in (1, 3, 5))
        y = round(.2126 * r + .7152 * g + .0722 * b)
        out[k] = "#%02x%02x%02x" % (y, y, min(255, y + 2))
    return out


def roles(image, s):
    """los roles de color para esta imagen y estos ajustes"""
    light, name = s["light"], s["palette"]
    scheme = "scheme-tonal-spot" if s["scheme"] == "tonal" else "scheme-vibrant"
    if name == "ash":
        return grey(matugen(["color", "hex", "#6e7177"], light, "scheme-tonal-spot"))
    if name in PALETTES:
        src = PALETTES[name]
    elif re.fullmatch(r"#[0-9a-fA-F]{6}", name):
        src = name
    else:
        # en relieve la arcilla ya pone los tonos de fondo: del dibujo interesa su color vivo
        src = accent(image) if s.get("material") in DRESS else ""
        c = matugen(["color", "hex", src] if src else ["image", image, "--source-color-index", "0"], light, scheme)
        src = src or c["source_color"]
        # tinta sobre papel, o casi negro: si lo que más ocupa apenas tiene color y hay un acento vivo, manda el acento
        if vivid(src) < .12:
            v = matugen(["image", image, "--prefer", "saturation"], light, scheme)
            if vivid(v["source_color"]) > .35:
                c, src = v, v["source_color"]
    r, g, b = (int(src[i:i + 2], 16) / 255 for i in (1, 3, 5))
    if colorsys.rgb_to_hls(r, g, b)[2] < .06:
        return grey(matugen(["color", "hex", "#6e7177"], light, "scheme-tonal-spot"))
    if name in PALETTES or name.startswith("#"):
        c = matugen(["color", "hex", src], light, scheme)
    if s["scheme"] != "tonal":
        # expresiva: el terciario es el complementario, para que los acentos contrasten de verdad
        t = matugen(["color", "hex", rotate(src, 170)], light, scheme)
        for k in list(c):
            if "tertiary" in k:
                c[k] = t[k.replace("tertiary", "primary")]
    c["source_color"] = src
    return c


# relieve: la arcilla es siempre crema o grafito; del fondo sale el acento
CLAY = {
    True: {"surface": "#f4e8dc", "background": "#f4e8dc", "surface_dim": "#e6d8c8", "surface_bright": "#fffaf3", "surface_container_lowest": "#fffaf3", "surface_container_low": "#efe2d5",
           "surface_container": "#f7ebde", "surface_container_high": "#e8dacb", "surface_container_highest": "#e2d2c0", "surface_variant": "#e2d2c0", "on_surface": "#2f2d2c", "on_background": "#2f2d2c",
           "on_surface_variant": "#5a4f45", "outline": "#64564a", "outline_variant": "#c9b6a1", "inverse_surface": "#3b3a3a", "inverse_on_surface": "#f3e8dc",
           "secondary": "#8a7763", "on_secondary": "#fffaf3", "secondary_container": "#fbf2e7", "on_secondary_container": "#2f2d2c",
           "edge": "#cdb8a2", "error": "#a83a2b", "on_error": "#fff4ef", "error_container": "#f2b8aa", "on_error_container": "#471209"},
    False: {"surface": "#2b2b2c", "background": "#2b2b2c", "surface_dim": "#232324", "surface_bright": "#58585a", "surface_container_lowest": "#1d1d1e", "surface_container_low": "#333334",
            "surface_container": "#3d3d3e", "surface_container_high": "#2d2d2e", "surface_container_highest": "#272728", "surface_variant": "#4b4b4c", "on_surface": "#f3e8dc", "on_background": "#f3e8dc",
            "on_surface_variant": "#cbc0b4", "outline": "#a89e93", "outline_variant": "#5e5a56", "inverse_surface": "#f3e8dc", "inverse_on_surface": "#2f2d2c",
            "secondary": "#b5a797", "on_secondary": "#2a2520", "secondary_container": "#4a4a4b", "on_secondary_container": "#f3e8dc",
            "edge": "#1b1b1c", "error": "#ff9c8b", "on_error": "#43100a", "error_container": "#7c2d20", "on_error_container": "#fbe6df"},
}


def tint(hue, l, sat):
    return "#%02x%02x%02x" % tuple(round(x * 255) for x in colorsys.hls_to_rgb(hue % 1, max(0, min(1, l)), sat))


def shift(c, k):
    """matiz, luz y saturación de un color con la luz multiplicada: el canto o el filo de una pieza"""
    h, l, s = colorsys.rgb_to_hls(*(int(c[i:i + 2], 16) / 255 for i in (1, 3, 5)))
    return h, min(.99, l * k), s


def reach(hue, sat, l, step, base, want):
    """el tono de ese matiz, desde l y de a poco, que ya se lee sobre base"""
    while 0 < l < 1 and contrast(tint(hue, l, sat), base) < want:
        l += step
    return tint(hue, l, sat)


def clay(c, light):
    """los mismos roles, en arcilla: tonos medios con tinta oscura encima. Lo que se escribe con el acento va en «_ink»"""
    base = CLAY[light]
    out = {**c, **base}
    r, g, b = (int(c["primary"][i:i + 2], 16) / 255 for i in (1, 3, 5))
    h, _, raw = colorsys.rgb_to_hls(r, g, b)
    # los verdes cansan antes que los azules o los ocres
    sat = 0.04 if raw < .08 else .68 - .24 * max(0, 1 - abs((h - .39 + .5) % 1 - .5) * 6)
    # coral, salvo que el acento ya lo sea
    near = raw >= .08 and abs((h - .02 + .5) % 1 - .5) < .09
    for name, hue, s in (("primary", h, sat), ("tertiary", .5 if near else .02, .42 if near else .70)):
        ink = tint(hue, .125, min(.5, s))
        main = reach(hue, s, .45, .01, ink, 6.5 if name == "primary" else 5)
        out |= {name: main, "on_" + name: ink, name + "_fixed": tint(hue, .86, s), name + "_fixed_dim": main, "on_" + name + "_fixed": ink,
                name + "_container": tint(hue, .77, s) if light else reach(hue, s, .30, -.01, tint(hue, .94, s), 5), "on_" + name + "_container": ink if light else tint(hue, .94, s),
                name + "_ink": reach(hue, min(.75, s + .1), .34 if light else .62, -.01 if light else .01, base["surface_container_highest" if light else "surface_container"], 5)}
    return {**out, "surface_tint": out["primary"], "inverse_primary": tint(h, .30, sat), "material": "relief"}


# el material brutal: hojas blancas o de tinta, contorno negro (crema de noche) y un color plano para cada panel
BRUTAL = {
    True: {"surface": "#fffdf6", "background": "#fffdf6", "surface_dim": "#e4dee8", "surface_bright": "#fffdf6", "surface_container_lowest": "#ffffff", "surface_container_low": "#fffdf6",
           "surface_container": "#fffdf6", "surface_container_high": "#fffdf6", "surface_container_highest": "#ebe4f0", "surface_variant": "#ebe4f0", "on_surface": "#151217", "on_background": "#151217",
           "on_surface_variant": "#352f3a", "outline": "#5a5161", "outline_variant": "#b9b0c1", "inverse_surface": "#151217", "inverse_on_surface": "#fffdf6",
           "secondary": "#151217", "on_secondary": "#fffdf6", "secondary_container": "#fffdf6", "on_secondary_container": "#151217",
           "edge": "#151217", "error": "#b3261e", "on_error": "#fffdf6", "error_container": "#ff8674", "on_error_container": "#151217"},
    False: {"surface": "#1d1824", "background": "#1d1824", "surface_dim": "#151217", "surface_bright": "#4a4256", "surface_container_lowest": "#151217", "surface_container_low": "#2a2433",
            "surface_container": "#2a2433", "surface_container_high": "#1d1824", "surface_container_highest": "#3a3346", "surface_variant": "#4a4256", "on_surface": "#fff8e8", "on_background": "#fff8e8",
            "on_surface_variant": "#e3dbe9", "outline": "#b5abbf", "outline_variant": "#5a5266", "inverse_surface": "#fff8e8", "inverse_on_surface": "#151217",
            "secondary": "#fff4dc", "on_secondary": "#151217", "secondary_container": "#2a2433", "on_secondary_container": "#fff8e8",
            "edge": "#fff4dc", "error": "#ff9c8b", "on_error": "#151217", "error_container": "#8c2a1e", "on_error_container": "#fff8e8"},
}
# naranja, lima, rosa, violeta, celeste y amarillo: de día y de noche
PAINTS = (("#ffb454", "#7a4306"), ("#c3ee5f", "#42600f"), ("#ff9fe0", "#7d2a6c"), ("#a78bf5", "#4a35a0"), ("#7fd0fa", "#14567c"), ("#ffd93d", "#6b5207"))


def hue(c):
    return colorsys.rgb_to_hls(*(int(c[i:i + 2], 16) / 255 for i in (1, 3, 5)))[0]


def brutal(c, light):
    """los mismos roles, en colores planos con tinta encima. «paint_0» a «paint_4» son los de los paneles: el que más se parece al acento se queda fuera, para que lo encendido no se pierda"""
    base, ink = BRUTAL[light], "#151217"
    out = {**c, **base}
    r, g, b = (int(c["primary"][i:i + 2], 16) / 255 for i in (1, 3, 5))
    h, _, raw = colorsys.rgb_to_hls(r, g, b)
    sat = .06 if raw < .08 else .88
    near = raw >= .08 and abs((h - .02 + .5) % 1 - .5) < .035
    for name, at, s in (("primary", h, sat), ("tertiary", .14 if near else .018, .90)):
        main = reach(at, s, .62, .01, ink, 7.5 if name == "primary" else 6.5)
        read = reach(at, min(.8, s), .40 if light else .68, -.01 if light else .01, base["surface_container_highest" if light else "surface_container"], 5)
        out |= {name: main, "on_" + name: ink, name + "_fixed": tint(at, .86, s), name + "_fixed_dim": main, "on_" + name + "_fixed": ink, name + "_ink": read,
                name + "_container": tint(at, .86, s) if light else reach(at, s * .6, .34, -.01, base["on_surface"], 6), "on_" + name + "_container": base["on_surface"]}
    out_ = min(PAINTS, key=lambda p: abs((hue(p[0]) - h + .5) % 1 - .5)) if raw >= .08 else PAINTS[3]
    paints = [p[0 if light else 1] for p in PAINTS if p is not out_]
    return {**out, **{f"paint_{i}": p for i, p in enumerate(paints)}, "surface_tint": out["primary"], "inverse_primary": out["primary_ink"], "material": "brutal"}


DRESS = {"relief": clay, "brutal": brutal}


def dress(c, s):
    """los colores tal como los pide el material; en plano, los de siempre"""
    f = DRESS.get(s.get("material"))
    return f(c, s["light"]) if f else c


def plain(c):
    """los colores para las apps: allí el acento también se usa de letra, así que va el que se lee sobre el fondo"""
    if "primary_ink" not in c:
        return c
    light = contrast(c["surface"], "#000000") > contrast(c["surface"], "#ffffff")
    return {**c, **{n: c[n + "_ink"] for n in ("primary", "tertiary")}, **{"on_" + n: "#fffaf3" if light else c["on_" + n] for n in ("primary", "tertiary")}}


def accent(image):
    """el color vivo que más ocupa en una imagen, o "" si casi no hay: en un fondo crema con un camino verde, el verde"""
    try:
        r = subprocess.run(["magick", image + "[0]", "-resize", "96x96!", "-depth", "8", "rgb:-"], capture_output=True, timeout=30)
    except (OSError, subprocess.TimeoutExpired):
        return ""
    bins, n = {}, len(r.stdout) // 3
    for i in range(n):
        px = [v / 255 for v in r.stdout[i * 3:i * 3 + 3]]
        if max(px) - min(px) > .22:
            h = colorsys.rgb_to_hls(*px)[0]
            b = bins.setdefault(int(h * 18) % 18, [0, 0, 0, 0])
            for k in range(3):
                b[k] += px[k]
            b[3] += 1
    if not bins:
        return ""
    # cada matiz con sus vecinos: un degradado reparte su color entre varios
    best = max(bins, key=lambda k: sum(bins[x][3] for x in ((k - 1) % 18, k, (k + 1) % 18) if x in bins) + bins[k][3])
    b = bins[best]
    return "#%02x%02x%02x" % tuple(round(255 * b[k] / b[3]) for k in range(3)) if b[3] > n * .01 else ""


def night(src, light):
    """un fondo puede traer su versión de noche al lado, con «-noche»: se usa en oscuro. La que se eligió no cambia"""
    stem, ext = os.path.splitext(src)
    return f"{stem}-noche{ext}" if not light and os.path.isfile(f"{stem}-noche{ext}") else src


def probe(path):
    r = subprocess.run(["magick", "identify", "-format", "%w %h\n", path + "[0]"], capture_output=True, text=True)
    n = r.stdout.split()[:2]
    return (int(n[0]), int(n[1])) if len(n) == 2 and all(x.isdigit() for x in n) else (0, 0)


MOVING = (".gif", ".mp4", ".webm", ".mkv", ".mov")


FILM = (".mp4", ".webm", ".mkv", ".mov")


def intro(src):
    """el vídeo de entrada de un fondo: uno corto que acaba justo en esa imagen, o la receta (.json) de uno hecho aquí. Está al lado, en «intros», con su mismo nombre; "" si no tiene"""
    top, name = os.path.split(src)
    stem = os.path.splitext(name)[0]
    if name.lower().endswith(MOVING):
        return ""
    return next((f for d in ("intros", "Intros") for e in (*FILM, ".json") for f in [f"{top}/{d}/{stem}{e}"] if os.path.isfile(f)), "")


def sync_intro(paths):
    """al entrar: que se sepa si el fondo puesto tiene entrada, aunque se añadiera después"""
    try:
        with open(f"{paths.state}/wall.json") as f:
            w = json.load(f)
        if w.get("intro", "") != intro(w["source"]):
            save_json(f"{paths.state}/wall.json", {**w, "intro": intro(w["source"])})
    except (OSError, ValueError, KeyError, TypeError):
        pass


def still(paths, src):
    """una imagen quieta de un fondo que se mueve: de ella salen los colores, el bloqueo y el acceso"""
    if not src.lower().endswith(MOVING):
        if not re.search(r"[%*?\[\]]", src):
            return src
        # magick lee esos signos como órdenes: se le da un enlace con un nombre llano
        out = f"{paths.cache}/still/{hashlib.md5(src.encode()).hexdigest()[:12]}{os.path.splitext(src)[1]}"
        os.makedirs(os.path.dirname(out), exist_ok=True)
        if not os.path.lexists(out):
            os.symlink(src, out)
        return out
    st = os.stat(src)
    out = f"{paths.cache}/still/{hashlib.md5(f'{src}{st.st_size}{st.st_mtime_ns}'.encode()).hexdigest()[:12]}.jpg"
    if os.path.exists(out):
        return out
    if not shutil.which("ffmpeg"):
        raise ThemeError("falta ffmpeg para los fondos animados")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    for at in ("1", "0"):       # el primer segundo suele ser un fundido desde negro
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", at, "-i", "file:" + src, "-frames:v", "1", "-q:v", "2", out + ".part.jpg"], capture_output=True, stdin=subprocess.DEVNULL)
        if os.path.exists(out + ".part.jpg"):
            os.replace(out + ".part.jpg", out)
            return out
    raise ThemeError(f"no se puede leer el vídeo: {os.path.basename(src)}")


def tones(color):
    """256 tonos del negro al blanco con el matiz de ese color, como una imagen de una fila"""
    hue, _, sat = colorsys.rgb_to_hls(*(int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)))
    row = bytearray()
    for i in range(256):
        l = i / 255
        # más color en los medios; las luces y las sombras casi limpias, para que se lea lo de encima
        row += bytes(round(255 * v) for v in colorsys.hls_to_rgb(hue, l, min(.5, sat * .6) * (.35 + .65 * math.sin(math.pi * l))))
    return b"P6 256 1 255\n" + bytes(row)


def paint(src, c, tone, out):
    """la imagen que se ve: la original, o a dos tonos (se queda con su luz y toma el matiz de la paleta)"""
    w, h = probe(src)
    if not w or not h:
        raise ThemeError(f"no se puede leer la imagen: {os.path.basename(src)}")
    tmp = out + ".part.jpg"
    cmd = ["magick", src + "[0]", "-resize", "3840x3840>", "-background", "black", "-alpha", "remove", "-alpha", "off"]
    if tone == "duo":
        # la luz de cada punto en los tres canales (con -colorspace Gray, magick tira luego el color)
        cmd += ["-color-matrix", " ".join([".2126 .7152 .0722"] * 3), "ppm:-", "-clut"]
    r = subprocess.run([*cmd, "-quality", "93", tmp], capture_output=True, input=tones(c["primary"]) if tone == "duo" else b"")
    if r.returncode or not os.path.exists(tmp):
        raise ThemeError("no se pudo preparar el fondo: " + r.stderr.decode(errors="replace").strip().split("\n")[0][:160])
    os.replace(tmp, out)


def save_json(path, d):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path + ".tmp", "w") as f:
        json.dump(d, f, indent=1)
        f.write("\n")
    os.replace(path + ".tmp", path)


def pick_wall(paths, s):
    """el fondo que toca: el puesto si va con el material; si no, el último que se usó con él, o el suyo de siempre"""
    kind = s["material"] if s["material"] in walls.STYLES else "flat"
    for f in (s["wall"], s["wall_by"].get(kind)):
        if f and os.path.isfile(f) and walls.fits(paths, f, kind):
            return f
    return walls.first(paths, kind) or next((f"{d}/{n}" for d in walls.ours(paths) if os.path.isdir(d) for n in sorted(os.listdir(d)) if n.lower().endswith(walls.IMAGES)), "")


def apply(paths, wall=None, apps=True, **changes):
    """tiñe todo. wall = imagen nueva (o la de antes); changes = ajustes que cambian a la vez (light=True...)"""
    if wall:
        wall = os.path.realpath(os.path.expanduser(wall))
        if not os.path.isfile(wall):
            raise ThemeError(f"no existe {wall}")
        changes["wall"] = wall
    s = settings.merge(settings.load(paths), changes)
    if wall and not walls.fits(paths, wall, s["material"]):
        raise ThemeError(T("Ese fondo es del material «%1»", T({"flat": "Plano", "relief": "Relieve", "brutal": "Brutal"}[walls.material(paths, wall)])))
    src = pick_wall(paths, s)
    if not src:
        raise ThemeError("no hay ningún fondo")
    if src != s["wall"]:
        changes["wall"] = src
    if s["wall_by"].get(s["material"]) != src:
        changes["wall_by__" + s["material"]] = src
    if walls.own(paths, src):
        s["tone"] = "original"
    pic = still(paths, night(src, s["light"]))
    c = roles(pic, s)
    raw = c
    c = dress(c, s)
    st = os.stat(night(src, s["light"]))
    key = hashlib.md5(f"{night(src, s['light'])}{st.st_size}{st.st_mtime_ns}{s['tone']}{raw['primary'] + 'b' if s['tone'] == 'duo' else ''}".encode()).hexdigest()[:12]
    out = f"{paths.cache}/wall/{key}.jpg"
    os.makedirs(os.path.dirname(out), exist_ok=True)
    if not os.path.exists(out):
        paint(pic, raw, s["tone"], out)
        prune(os.path.dirname(out), 12)
    if changes:
        settings.update(paths, **changes)
    # primero la imagen, luego los colores: la interfaz empieza la transición al ver los colores
    save_json(f"{paths.state}/wall.json", {"source": src, "image": out, "intro": intro(src)})
    save_json(paths.colors, {"light": s["light"], **c})
    sync_greeter(paths, c, s, out)
    terminal.write_prompt(paths, s)
    bad = theme_apps(paths, c, s) if apps and s["apps_theme"] else []
    return {"image": out, "source": src, "colors": c, "failed": bad}


def prune(d, keep):
    fs = sorted((os.path.join(d, f) for f in os.listdir(d)), key=os.path.getmtime, reverse=True)
    for f in fs[keep:]:
        try:
            os.remove(f)
        except OSError:
            pass


GREETER = "/var/lib/mosaiku-greeter"


def monitors(s):
    """una línea por monitor encendido, para greeter/hypr.lua: nombre, modo, posición, escala, giro, vrr y bits"""
    from .hypr import VRR
    rows = [(n, t.get("mode") or "preferred", t.get("position") or "auto", t.get("scale") or 1, int(t.get("transform") or 0), VRR.get(t.get("vrr"), 2), 10 if t.get("hdr") else 8)
            for n, t in s["monitors"].items() if isinstance(t, dict) and t.get("enabled") is not False]
    return "".join(" ".join(map(str, r)) + "\n" for r in rows if not any(" " in str(x) for x in r))


def sync_greeter(paths, c, s, image, d=None):
    """la pantalla de acceso usa el mismo fondo; su carpeta es de la persona, así que no pide contraseña"""
    d = d or paths.sys(GREETER) + "/theme"
    if not os.access(d, os.W_OK):
        return
    try:
        shutil.copyfile(image, d + "/wall.jpg.tmp")
        os.chmod(d + "/wall.jpg.tmp", 0o644)
        os.replace(d + "/wall.jpg.tmp", d + "/wall.jpg")
        kb = {"kb_" + k: s["input"][k] for k in ("layout", "variant", "options") if isinstance(s["input"].get(k), str) and s["input"][k]}
        save_json(d + "/colors.json", {"light": s["light"], "motion": s["motion"], "lang": s["lang"], **kb, **c})
        os.chmod(d + "/colors.json", 0o644)
        # la misma señal que el escritorio: si cambia al entrar, el monitor se queda en negro mientras la busca
        with open(d + "/monitors.tmp", "w") as f:
            f.write(monitors(s))
        os.chmod(d + "/monitors.tmp", 0o644)
        os.replace(d + "/monitors.tmp", d + "/monitors")
    except OSError:
        pass


def resync(paths):
    """idioma, animaciones y teclado cambian sin cambiar de fondo: el acceso también tiene que saberlo"""
    try:
        with open(paths.colors) as f:
            c = json.load(f)
        with open(f"{paths.state}/wall.json") as f:
            sync_greeter(paths, c, settings.load(paths), json.load(f)["image"])
    except (OSError, ValueError, KeyError):
        pass


# ---------------------------------------------------------------- apps
def ansi(c, light):
    """16 colores de terminal con la paleta: los acentos se reparten por el círculo y conservan contraste"""
    r, g, b = (int(c["primary"][i:i + 2], 16) / 255 for i in (1, 3, 5))
    sat = max(.28, min(.62, colorsys.rgb_to_hls(r, g, b)[2] * .8))

    def hue(deg, l):
        # un tercio del camino hacia el matiz de la paleta: se reconocen y combinan; la luz se ajusta hasta que se leen
        h0 = colorsys.rgb_to_hls(r, g, b)[0]
        d = ((h0 - deg / 360 + .5) % 1 - .5) * .22
        while True:
            out = "#%02x%02x%02x" % tuple(round(x * 255) for x in colorsys.hls_to_rgb((deg / 360 + d) % 1, l, sat))
            if contrast(out, c["surface_container_low"]) >= 4.5 or not .05 < l < .95:
                return out
            l += -.02 if light else .02
    lo, hi = (.36, .28) if light else (.68, .80)
    base = [hue(d, lo) for d in (135, 45, 220, 300, 185)]
    bright = [hue(d, hi) for d in (135, 45, 220, 300, 185)]
    if light:
        return [c["on_surface"], c["error"], *base, c["outline"], c["on_surface_variant"], c["error"], *bright, c["surface_container_highest"]]
    return [c["surface_container_highest"], c["error"], *base, c["on_surface_variant"], c["outline"], c["on_error_container"], *bright, c["on_surface"]]


def with_block(text, body, top=False):
    """text con nuestro bloque puesto o cambiado (y quitado si body está vacío)"""
    a, b = MARK
    text = re.sub(re.escape(a) + r".*?" + re.escape(b) + r"\n?", "", text, flags=re.S)
    if not body:
        return text
    block = f"{a}\n{body}\n{b}\n"
    return block + text if top else (text if not text or text.endswith("\n") else text + "\n") + block


def with_import(t, name):
    """los @import van antes que cualquier regla; el nuestro, el último, para que mande"""
    line = f'@import url("{name}");'
    if line in t:
        return t
    at = [m.end() for m in re.finditer(r"(?m)^\s*@(?:import|charset)[^;]*;[ \t]*\n?", t)]
    i = at[-1] if at else 0
    head = t[:i] if not i or t[:i].endswith("\n") else t[:i] + "\n"
    return head + line + "\n" + t[i:]


def read(path):
    """tal cual, también si no es UTF-8: lo que se lee aquí se vuelve a escribir"""
    try:
        with open(path, errors="surrogateescape") as f:
            return f.read()
    except OSError:
        return ""


def app_table(paths):
    """app -> (carpeta que dice si está instalada, función que devuelve {ruta: (texto, generado)})"""
    x = paths.xdg
    return {
        "kitty": (f"{x}/kitty", kitty), "alacritty": (f"{x}/alacritty", alacritty), "foot": (f"{x}/foot", foot), "tmux": (f"{x}/tmux", tmux),
        "btop": (f"{x}/btop", btop), "cava": (f"{x}/cava", cava), "spotify-player": (f"{x}/spotify-player", spotify),
        "strata": (f"{x}/strata", strata), "neovim": (f"{x}/nvim", neovim), "vesktop": (f"{x}/vesktop/themes", vesktop), "zen": (zen_profile(paths), zen), "gtk": (f"{x}", gtk), "qt": (f"{x}/qt6ct", qt),
    }


def theme_apps(paths, c, s):
    """devuelve [(app, motivo)] de las que no se dejaron: una carpeta sin permiso no para a las demás"""
    j = Journal(paths, "runtime")
    c = plain(c)
    done, bad = [], []
    for name, (where, fn) in app_table(paths).items():
        if name in s["apps_off"] or not os.path.isdir(where):
            continue
        try:
            for path, (text, made) in fn(paths, c, s).items():
                if read(path) != text:
                    j.write(path, text, generated=made)
            done.append(name)
        except OSError as e:
            bad.append((name, str(e)))
    reload_apps(done, s, j)
    return bad


def reload_apps(done, s, j):
    quiet = {"stdout": subprocess.DEVNULL, "stderr": subprocess.DEVNULL}
    # a una app recién abierta la señal la cierra: aún no la atiende, y ya leyó los colores nuevos
    if "kitty" in done:
        subprocess.run(["pkill", "-USR1", "--older", "3", "-x", "kitty"], **quiet)
    if "cava" in done:
        subprocess.run(["pkill", "-USR2", "--older", "3", "-x", "cava"], **quiet)
    if "tmux" in done and shutil.which("tmux") and j.p.home == os.path.expanduser("~"):
        # el servidor en marcha relee solo los colores; sin servidor sale con error y no pasa nada
        subprocess.run(["tmux", "source-file", f"{j.p.xdg}/tmux/mosaiku.conf"], **quiet)
    if "gtk" in done and shutil.which("gsettings") and os.environ.get("DBUS_SESSION_BUS_ADDRESS"):
        # el Adwaita de GTK 3 no usa los colores con nombre ni sigue el modo; adw-gtk3 sí. Un tema elegido por la persona se respeta
        now = subprocess.run(["gsettings", "get", "org.gnome.desktop.interface", "gtk-theme"], capture_output=True, text=True).stdout.strip().strip("'")
        want = "adw-gtk3" if s["light"] else "adw-gtk3-dark"
        if now in GTK3 and any(os.path.isdir(f"{d}/{want}") for d in (f"{j.p.home}/.local/share/themes", f"{j.p.home}/.themes", "/usr/share/themes")):
            j.gsetting("org.gnome.desktop.interface", "gtk-theme", want)
        j.gsetting("org.gnome.desktop.interface", "color-scheme", "prefer-light" if s["light"] else "prefer-dark")


def refresh(paths):
    """al entrar: las apps que aparecieron desde el último cambio (Zen crea su perfil al abrirse) toman los colores de ahora"""
    s = settings.load(paths)
    try:
        with open(paths.colors) as f:
            c = json.load(f)
        if s["apps_theme"]:
            theme_apps(paths, c, s)
    except (OSError, ValueError, KeyError):
        pass


GTK3 = ("", "Adwaita", "Adwaita-dark", "Default", "adw-gtk3", "adw-gtk3-dark")
HEAD = "generado por Mosaiku; se reescribe con cada fondo"


def kitty(p, c, s):
    a = ansi(c, s["light"])
    rows = [f"# {HEAD}", f"background {c['surface_container_low']}", f"foreground {c['on_surface']}", f"cursor {c['primary']}",
            f"cursor_text_color {c['on_primary']}", f"selection_background {c['primary_container']}", f"selection_foreground {c['on_primary_container']}",
            f"url_color {c['tertiary']}", f"active_border_color {c['primary']}", f"inactive_border_color {c['outline_variant']}",
            f"active_tab_background {c['primary']}", f"active_tab_foreground {c['on_primary']}", f"inactive_tab_background {c['surface_container_high']}",
            f"inactive_tab_foreground {c['on_surface_variant']}", *(f"color{i} {v}" for i, v in enumerate(a))]
    d = f"{p.xdg}/kitty"
    mine = read(f"{d}/kitty.conf")
    if not re.search(r"(?m)^\s*confirm_os_window_close\b", mine):
        rows.append("confirm_os_window_close 0")        # cerrar sin preguntar, salvo que la persona haya dicho otra cosa
    rows += terminal.kitty_lines(s)
    return {f"{d}/mosaiku.conf": ("\n".join(rows) + "\n", True), f"{d}/kitty.conf": (with_block(mine, "include mosaiku.conf"), False)}


def alacritty(p, c, s):
    a = ansi(c, s["light"])
    names = ["black", "red", "green", "yellow", "blue", "magenta", "cyan", "white"]
    rows = [f"# {HEAD}", "[colors.primary]", f'background = "{c["surface_container_low"]}"', f'foreground = "{c["on_surface"]}"',
            "[colors.cursor]", f'text = "{c["on_primary"]}"', f'cursor = "{c["primary"]}"',
            "[colors.selection]", f'text = "{c["on_primary_container"]}"', f'background = "{c["primary_container"]}"',
            "[colors.normal]", *(f'{n} = "{a[i]}"' for i, n in enumerate(names)), "[colors.bright]", *(f'{n} = "{a[i + 8]}"' for i, n in enumerate(names))]
    d, me = f"{p.xdg}/alacritty", '"~/.config/alacritty/mosaiku.toml"'
    t = read(f"{d}/alacritty.toml")
    if me not in t:
        m = re.search(r"(?ms)^(\s*import\s*=\s*\[)(.*?)(\])", t)
        if m:
            inner, bare = m[2].rstrip(), re.sub(r"#[^\n]*", "", m[2]).strip()      # puede acabar en coma o en un comentario
            t = t[:m.start()] + m[1] + inner + ("\n" if "#" in inner else "") + (", " if bare and bare[-1] != "," else " " if bare else "") + me + m[3] + t[m.end():]
        elif re.search(r"(?m)^\[general\][ \t]*(#.*)?$", t):
            t = re.sub(r"(?m)^\[general\][ \t]*(#.*)?$", lambda m: f"{m[0]}\nimport = [{me}]", t, count=1)
        else:
            t = f"general.import = [{me}]\n\n" + t        # sin abrir [general]: se quedaría con las claves sueltas de debajo
    return {f"{d}/mosaiku.toml": ("\n".join(rows) + "\n", True), f"{d}/alacritty.toml": (t, False)}


def foot(p, c, s):
    a, h = ansi(c, s["light"]), lambda v: v.lstrip("#")
    rows = [f"# {HEAD}", "[colors-light]" if s["light"] else "[colors-dark]", f"background={h(c['surface_container_low'])}", f"foreground={h(c['on_surface'])}",
            f"cursor={h(c['on_primary'])} {h(c['primary'])}", f"selection-background={h(c['primary_container'])}", f"selection-foreground={h(c['on_primary_container'])}",
            f"urls={h(c['tertiary'])}", *(f"regular{i}={h(v)}" for i, v in enumerate(a[:8])), *(f"bright{i}={h(v)}" for i, v in enumerate(a[8:]))]
    d = f"{p.xdg}/foot"
    return {f"{d}/mosaiku.ini": ("\n".join(rows) + "\n", True),
            f"{d}/foot.ini": (with_block(read(f"{d}/foot.ini"), "[main]\ninclude=~/.config/foot/mosaiku.ini", top=True), False)}


def tmux(p, c, s):
    """los estilos del panel de tmux: el acento marca lo activo y se reescribe con cada fondo, como en kitty"""
    acc, dim = c["primary"], c["on_surface_variant"]
    rows = [f"# {HEAD}", 'set-option -g status-style "fg=default,bg=default"',
            f'set-option -g status-left "#[fg={acc},bold,reverse] #{{session_name}} #[default] "',
            f'set-option -g status-right "#[fg={acc}]#{{?client_prefix,PREFIJO ,}}#{{?pane_in_mode,COPIAR ,}}#{{?window_zoomed_flag,ZOOM ,}}#[fg={c["outline"]}]#{{host_short}} "',
            f'set-option -g window-status-style "fg={dim}"', f'set-option -g window-status-current-style "fg={acc},bold"',
            f'set-option -g pane-border-style "fg={c["outline_variant"]}"', f'set-option -g pane-active-border-style "fg={acc}"',
            f'set-option -g message-style "fg={acc},bg=default"', f'set-option -g message-command-style "fg={acc},bg=default"',
            f'set-option -g mode-style "fg={acc},bg=default,reverse"', f'set-option -g clock-mode-colour "{acc}"']
    return {f"{p.xdg}/tmux/mosaiku.conf": ("\n".join(rows) + "\n", True)}


def btop(p, c, s):
    m = {"main_bg": "surface_container_low", "main_fg": "on_surface", "title": "on_surface", "hi_fg": "primary", "selected_bg": "primary_container",
         "selected_fg": "on_primary_container", "inactive_fg": "outline", "graph_text": "on_surface_variant", "meter_bg": "surface_container_highest",
         "proc_misc": "tertiary", "cpu_box": "primary", "mem_box": "secondary", "net_box": "tertiary", "proc_box": "outline", "div_line": "outline_variant",
         "temp_start": "primary", "temp_mid": "tertiary", "temp_end": "error", "cpu_start": "primary", "cpu_mid": "tertiary", "cpu_end": "error",
         "free_start": "secondary", "free_mid": "secondary", "free_end": "primary", "cached_start": "tertiary", "cached_mid": "tertiary", "cached_end": "tertiary",
         "available_start": "primary", "available_mid": "primary", "available_end": "primary", "used_start": "primary", "used_mid": "tertiary", "used_end": "error",
         "download_start": "primary", "download_mid": "primary", "download_end": "primary", "upload_start": "tertiary", "upload_mid": "tertiary", "upload_end": "tertiary",
         "process_start": "primary", "process_mid": "tertiary", "process_end": "error"}
    d = f"{p.xdg}/btop"
    out = {f"{d}/themes/mosaiku.theme": (f"# {HEAD}\n" + "".join(f'theme[{k}]="{c[v]}"\n' for k, v in m.items()), True)}
    t = read(f"{d}/btop.conf")
    if t:
        t = re.sub(r'(?m)^color_theme\s*=.*$', 'color_theme = "mosaiku"', t) if re.search(r"(?m)^color_theme\s*=", t) else t + 'color_theme = "mosaiku"\n'
        out[f"{d}/btop.conf"] = (t, False)
    return out


def cava(p, c, s):
    d = f"{p.xdg}/cava"
    body = f"[color]\ngradient = 1\ngradient_count = 3\ngradient_color_1 = '{c['primary']}'\ngradient_color_2 = '{c['primary_fixed_dim']}'\ngradient_color_3 = '{c['tertiary']}'"
    return {f"{d}/config": (with_block(read(f"{d}/config"), body), False)}


def spotify(p, c, s):
    a = ansi(c, s["light"])
    n = ["black", "red", "green", "yellow", "blue", "magenta", "cyan", "white"]
    rows = [f"# {HEAD}", "[[themes]]", 'name = "mosaiku"', "[themes.palette]", f'background = "{c["surface_container_low"]}"', f'foreground = "{c["on_surface"]}"',
            *(f'{x} = "{a[i]}"' for i, x in enumerate(n)), *(f'bright_{x} = "{a[i + 8]}"' for i, x in enumerate(n))]
    return {f"{p.xdg}/spotify-player/theme.toml": ("\n".join(rows) + "\n", True)}


def vesktop(p, c, s):
    v = {"--background-primary": "surface_container_low", "--background-secondary": "surface_container", "--background-secondary-alt": "surface_container_high",
         "--background-tertiary": "surface", "--channeltextarea-background": "surface_container_high", "--text-normal": "on_surface", "--text-muted": "on_surface_variant",
         "--header-primary": "on_surface", "--brand-experiment": "primary", "--brand-500": "primary", "--interactive-active": "on_surface",
         "--interactive-normal": "on_surface_variant", "--background-base-low": "surface_container_low", "--background-base-lower": "surface_container",
         "--background-base-lowest": "surface", "--background-surface-high": "surface_container_high"}
    return {f"{p.xdg}/vesktop/themes/mosaiku.theme.css":
            (f"/**\n * @name Mosaiku\n * @description {HEAD}\n */\n.theme-dark, .theme-light {{\n" + "".join(f"  {k}: {c[r]} !important;\n" for k, r in v.items()) + "}\n", True)}


def strata(p, c, s):
    rows = {"background": "surface", "surface": "surface_container_low", "text": "on_surface", "accent": "primary", "danger": "error", "muted": "surface_container_high",
            "highlight": "secondary_container", "border": "outline_variant", "dim_text": "on_surface_variant", "syntax_keyword": "tertiary", "syntax_string": "secondary",
            "syntax_constant": "error", "syntax_type": "primary", "syntax_preprocessor": "on_surface_variant"}
    return {f"{p.xdg}/strata/themes/mosaiku.toml": (f'# {HEAD}\nname = "Mosaiku"\n' + "".join(f'{k} = "{c[v]}"\n' for k, v in rows.items()), True)}


def neovim(p, c, s):
    a = ansi(c, s["light"])
    on, dim, line, prim, ter = c["on_surface"], c["on_surface_variant"], c["outline_variant"], c["primary"], c["tertiary"]
    g = {"Normal": (on, c["surface_container_low"]), "NormalFloat": (on, c["surface_container"]), "FloatBorder": (line, c["surface_container"]), "Pmenu": (on, c["surface_container_high"]),
         "PmenuSel": (c["on_primary"], prim), "CursorLine": (None, c["surface_container"]), "CursorLineNr": (prim, None, "bold"), "LineNr": (line, None), "SignColumn": (dim, None),
         "Visual": (None, c["secondary_container"]), "Search": (c["on_tertiary_container"], c["tertiary_container"]), "CurSearch": (c["on_tertiary"], ter), "IncSearch": (c["on_tertiary"], ter),
         "MatchParen": (ter, None, "bold"), "StatusLine": (on, c["surface_container_high"]), "StatusLineNC": (dim, c["surface_container"]), "WinSeparator": (line, None), "TabLineSel": (c["on_primary"], prim),
         "TabLine": (dim, c["surface_container"]), "TabLineFill": (dim, c["surface_container_low"]), "Comment": (dim, None, "italic"), "NonText": (line, None), "Folded": (dim, c["surface_container"]),
         "Constant": (a[3], None), "String": (a[2], None), "Number": (a[3], None), "Boolean": (a[3], None), "Identifier": (on, None), "Function": (prim, None), "Statement": (ter, None), "Keyword": (ter, None),
         "Operator": (dim, None), "PreProc": (a[5], None), "Type": (a[6], None), "Special": (a[5], None), "Delimiter": (dim, None), "Title": (prim, None, "bold"), "Directory": (prim, None),
         "Todo": (c["on_primary_container"], c["primary_container"], "bold"), "Underlined": (prim, None, "underline"), "Error": (c["error"], None), "ErrorMsg": (c["error"], None), "WarningMsg": (a[3], None),
         "DiagnosticError": (c["error"], None), "DiagnosticWarn": (a[3], None), "DiagnosticInfo": (prim, None), "DiagnosticHint": (dim, None), "Added": (a[2], None), "Changed": (a[3], None), "Removed": (a[1], None),
         "DiffAdd": (a[2], c["surface_container_high"]), "DiffChange": (a[3], c["surface_container_high"]), "DiffDelete": (a[1], c["surface_container_high"]), "@variable": (on, None)}
    rows = [f"-- {HEAD}", 'vim.cmd("highlight clear")', f'vim.o.background = "{"light" if s["light"] else "dark"}"', 'vim.g.colors_name = "mosaiku"', "for name, look in pairs({"]
    for k, (fg, bg, *style) in g.items():
        rows.append(f'  ["{k}"] = {{ ' + ", ".join([*([f'fg = "{fg}"'] if fg else []), *([f'bg = "{bg}"'] if bg else []), *(f"{x} = true" for x in style)]) + " },")
    rows += ["}) do vim.api.nvim_set_hl(0, name, look) end", *(f'vim.g.terminal_color_{i} = "{v}"' for i, v in enumerate(a))]
    return {f"{p.xdg}/nvim/colors/mosaiku.lua": ("\n".join(rows) + "\n", True)}


def zen_profile(p):
    """el perfil con el que arranca Zen: el Default de [Install…] o el [Profile…] marcado; "" si aún no se abrió nunca"""
    for top in (f"{p.xdg}/zen", f"{p.home}/.zen"):
        ini = configparser.RawConfigParser(strict=False)
        try:
            ini.read_string(read(f"{top}/profiles.ini"))
        except configparser.Error:
            continue
        found = [ini[n].get("Default", "") for n in ini.sections() if n.startswith("Install")]
        found += [ini[n].get("Path", "") for n in ini.sections() if n.startswith("Profile") and ini[n].get("Default") == "1"]
        for x in filter(None, found):
            if os.path.isdir(d := os.path.join(top, x)):
                return d
    return ""


ZEN_PREF = 'user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);'


def zen(p, c, s):
    light, d = s["light"], zen_profile(p)
    # sobre estos cuatro Zen y GitHub escriben en blanco: oscuros en los dos modos
    v = {**c, "head": HEAD, "mode": "light" if light else "dark", "deep": c["primary" if light else "inverse_primary"], "mid": c["outline" if light else "outline_variant"],
         "night": c["inverse_surface" if light else "surface_container"], "night_high": c["inverse_surface" if light else "surface_container_highest"]}
    out = {f"{d}/chrome/mosaiku/{n}": (read(f"{REPO}/config/zen/{n}"), True) for n in ("reload.sys.mjs", "webapps.sys.mjs")}
    out[f"{d}/chrome/mosaiku/webapps.json"] = (webapps.table(p), True)
    for n in ("userChrome.css", "userContent.css"):
        out[f"{d}/chrome/mosaiku/{n}"] = (re.sub(r"\{\{(\w+)\}\}", lambda m: v[m[1]], read(f"{REPO}/config/zen/{n}")), True)
        out[f"{d}/chrome/{n}"] = (with_import(read(f"{d}/chrome/{n}"), f"mosaiku/{n}"), False)
    t = read(f"{d}/user.js")
    if ZEN_PREF not in t.splitlines():
        t += ("" if not t or t.endswith("\n") else "\n") + ZEN_PREF + "\n"
    out[f"{d}/user.js"] = (t, False)
    return out


def gtk(p, c, s):
    m = {"accent_color": "primary", "accent_bg_color": "primary", "accent_fg_color": "on_primary", "window_bg_color": "surface", "window_fg_color": "on_surface",
         "view_bg_color": "surface_container_low", "view_fg_color": "on_surface", "headerbar_bg_color": "surface_container", "headerbar_fg_color": "on_surface",
         "headerbar_backdrop_color": "surface", "sidebar_bg_color": "surface_container", "sidebar_fg_color": "on_surface", "sidebar_backdrop_color": "surface",
         "secondary_sidebar_bg_color": "surface_container_low", "card_bg_color": "surface_container_high", "card_fg_color": "on_surface",
         "popover_bg_color": "surface_container_high", "popover_fg_color": "on_surface", "dialog_bg_color": "surface_container_high", "dialog_fg_color": "on_surface",
         "destructive_bg_color": "error", "destructive_fg_color": "on_error", "error_bg_color": "error", "error_fg_color": "on_error", "error_color": "error"}
    legacy = {"theme_bg_color": "surface", "theme_fg_color": "on_surface", "theme_base_color": "surface_container_low", "theme_text_color": "on_surface",
              "theme_selected_bg_color": "primary", "theme_selected_fg_color": "on_primary", "borders": "outline_variant"}
    out = {}
    for v, names in (("gtk-4.0", m), ("gtk-3.0", {**m, **legacy})):
        d = f"{p.xdg}/{v}"
        out[f"{d}/mosaiku.css"] = (f"/* {HEAD} */\n" + "".join(f"@define-color {k} {c[r]};\n" for k, r in names.items()), True)
        t = read(f"{d}/gtk.css")
        out[f"{d}/gtk.css"] = (with_import(t, "mosaiku.css"), False)
    return out


def qt(p, c, s):
    # orden de QPalette: WindowText Button Light Midlight Dark Mid Text BrightText ButtonText Base Window Shadow Highlight HighlightedText Link LinkVisited AlternateBase NoRole ToolTipBase ToolTipText PlaceholderText Accent
    order = ["on_surface", "surface_container_high", "surface_bright", "surface_container_highest", "surface_container_lowest", "outline_variant", "on_surface", "on_surface",
             "on_surface", "surface_container_low", "surface", "shadow", "primary", "on_primary", "tertiary", "secondary", "surface_container", "surface",
             "surface_container_highest", "on_surface", "outline", "primary"]
    active = ", ".join("#ff" + c[k][1:] for k in order)
    off = ", ".join("#ff" + c["outline" if k.startswith("on_") else k][1:] for k in order)
    d = f"{p.xdg}/qt6ct"
    out = {f"{d}/colors/mosaiku.conf": (f"# {HEAD}\n[ColorScheme]\nactive_colors={active}\ndisabled_colors={off}\ninactive_colors={active}\n", True)}
    t = read(f"{d}/qt6ct.conf")
    if t:
        path = f"color_scheme_path={d}/colors/mosaiku.conf"
        t = re.sub(r"(?m)^color_scheme_path=.*$", lambda m: path, t) if "color_scheme_path=" in t else t.replace("[Appearance]\n", f"[Appearance]\n{path}\n", 1)
        t = re.sub(r"(?m)^custom_palette=.*$", "custom_palette=true", t)
        out[f"{d}/qt6ct.conf"] = (t, False)
    return out
