"""Escenas para los fondos hechos aquí: una IA, la que diga la persona, escribe el dibujo a partir de una frase; se comprueba, se compila y se prueba aparte.

De lo que contesta solo se usa código de dibujo (GLSL), que no puede leer archivos ni salir a la red.
"""
import hashlib
import json
import os
import re
import shlex
import shutil
import signal
import subprocess
import sys
import tempfile
import unicodedata

from . import settings
from .i18n import T
from .paths import REPO

OURS = ("ciudad", "aurora", "mar", "bosque")
TRIES = 3


class Bad(Exception):
    """algo que la IA puede corregir; el mensaje es para ella"""


def emit(d):
    print(json.dumps(d, ensure_ascii=False), flush=True)


def qsb():
    return shutil.which("qsb") or next((f for f in ("/usr/lib/qt6/bin/qsb", "/usr/lib64/qt6/bin/qsb") if os.access(f, os.X_OK)), "")


def frame():
    with open(f"{REPO}/shell/desk/scene.glsl") as f:
        return f.read()


def clean(text):
    """el código, sin las explicaciones ni las comillas con que a veces lo envuelven"""
    m = re.search(r"```[a-z]*\n(.*?)```", text, re.S)
    code = (m[1] if m else text).strip()
    code = re.sub(r"/\*.*?\*/", "", code, flags=re.S)
    return re.sub(r"//[^\n]*", "", code).strip() + "\n"


def turns(code):
    """las vueltas de bucle por píxel, como mucho, contando las funciones que se llaman dentro; error si algún límite no es un número escrito"""
    bodies, at = {}, 0
    for m in re.finditer(r"\b(?:void|float|int|bool|[bi]?vec[234]|mat[234])\s+(\w+)\s*\([^(){};]*\)\s*\{", code):
        if m.start() < at:
            continue
        at, depth = m.end(), 1
        while depth and at < len(code):
            depth += {"{": 1, "}": -1}.get(code[at], 0)
            at += 1
        bodies[m[1]] = bodies.get(m[1], "") + code[m.end():at - 1]
    known = {}

    def cost(name):
        if name in known:
            return known[name]
        known[name] = 0         # GLSL no admite recursión: si la hay, no compila
        total, stack, depth = 0, [], 0
        for m in re.finditer(r"\bfor\s*\(([^;]*);([^;]*);([^)]*)\)|[{};]|\b(\w+)\s*\(", bodies[name]):
            n = 1
            for _, k in stack:
                n *= k
            if m[0] == "{":
                depth += 1
            elif m[0] in "};":
                depth -= m[0] == "}"
                while stack and stack[-1][0] > depth:       # acabó el bucle
                    stack.pop()
            elif m[4]:
                if m[4] == "for":
                    raise Bad("cada bucle debe ser for(int i=0;i<N;i++) con N un número escrito")
                total += n * cost(m[4]) if m[4] in bodies else 0
            else:
                a = re.fullmatch(r"\s*(?:int|float)\s+(\w+)\s*=\s*(-?[\d.]+)\s*", m[1])
                b = a and re.fullmatch(rf"\s*{a[1]}\s*<=?\s*(-?[\d.]+)\s*", m[2])
                c = b and re.fullmatch(rf"\s*(?:{a[1]}\s*\+\+|\+\+\s*{a[1]}|{a[1]}\s*\+=\s*([\d.]+))\s*", m[3])
                if not c or c[1] and float(c[1]) < .25:
                    raise Bad("cada bucle debe ser for(int i=0;i<N;i++) con N un número escrito")
                k = max(1, (float(b[1]) - float(a[2])) / float(c[1] or 1) + ("<=" in m[2]))
                total += n * k
                stack.append((depth + 1, k))
        known[name] = total
        return total
    return cost("scene") if "scene" in bodies else 0


def check(code):
    if len(code) > 40000 or "vec3 scene(vec2" not in re.sub(r"\s+", " ", code).replace("scene (", "scene("):
        raise Bad("falta vec3 scene(vec2 p), o el código es demasiado largo")
    m = re.search(r"#|\\|\b(?:while|do|goto|uniform|layout|buffer|discard|texture\w*|texel\w*|image\w*|atomic\w*|dFd[xy]\w*|fwidth\w*|gl_\w+|qt_\w+|fragColor|main)\b", code)
    if m:
        raise Bad(f"no se puede usar «{m[0]}»")
    n = turns(code)
    if n > 300:
        raise Bad(f"demasiadas vueltas de bucle: {int(n)} por píxel")


def compile_(code, out):
    with tempfile.TemporaryDirectory() as d:
        src = d + "/escena.frag"
        with open(src, "w") as f:
            f.write(frame().replace("//ESCENA", code))
        try:
            r = subprocess.run([qsb(), "--glsl", "300 es,330", "-o", out, src], stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=60)
        except subprocess.TimeoutExpired:
            raise Bad("tarda demasiado en compilar: simplifica") from None
        if r.returncode or not os.path.exists(out):
            before = frame().split("//ESCENA")[0].count("\n")
            err = re.sub(r"ERROR: \S*:(\d+)", lambda m: f"línea {int(m[1]) - before}", r.stderr + r.stdout)
            raise Bad("no compila:\n" + err.strip()[:1500])


def probe(out):
    """dibuja tres momentos en otro proceso: si se cuelga o sale vacía, no llega al escritorio. out + ".qsb" ya existe"""
    try:
        r = subprocess.run(["quickshell", "-p", f"{REPO}/shell/probe.qml"], env={**os.environ, "MOSAIKU_PROBE": out, "QS_NO_RELOAD_POPUP": "1"}, stdin=subprocess.DEVNULL, capture_output=True, timeout=20)
    except subprocess.TimeoutExpired:
        raise Bad("tarda demasiado en dibujarse: simplifica") from None
    pics = [f"{out}{i}.bmp" for i in range(3)]
    if r.returncode or not all(map(os.path.exists, pics)):
        raise Bad("no se pudo dibujar")
    dev = lambda *a: float(subprocess.run(["magick", *a, "-colorspace", "Gray", "-format", "%[fx:standard_deviation]", "info:"], capture_output=True, text=True).stdout or 0)
    if dev(pics[1]) < .02:
        raise Bad("con T=4.6 y L=0 la imagen sale casi lisa")
    if dev(pics[1], pics[2], "-compose", "difference", "-composite") < .0005:
        raise Bad("con L nada se mueve")


def ask(cmd, text):
    """lo que contesta la IA; al cancelar se va con todo lo que haya abierto"""
    with tempfile.TemporaryDirectory() as d:        # en una carpeta vacía: no tiene nada que mirar
        try:
            p = subprocess.Popen(cmd, cwd=d, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, start_new_session=True)
        except OSError:
            return None, T("No se encuentra «%1»", cmd[0])

        def stop(*_):
            try:
                os.killpg(p.pid, signal.SIGTERM)
            except ProcessLookupError:
                pass
            sys.exit(1)
        old = signal.signal(signal.SIGTERM, stop)
        try:
            out, err = p.communicate(text, timeout=420)
        except subprocess.TimeoutExpired:
            os.killpg(p.pid, signal.SIGKILL)
            p.communicate()
            return None, T("La IA tarda demasiado")
        finally:
            signal.signal(signal.SIGTERM, old)
    if p.returncode or not out.strip():
        return None, T("La IA no respondió: %1", ((err or out).strip().split("\n") or [""])[-1][:160])
    return out, ""


def where(p):
    return f"{p.walls}/creados/escenas"


def source(p, scene):
    """el código de una escena, nuestra o de la persona"""
    if not re.fullmatch("[a-z0-9_]{1,48}", scene):
        return ""
    for f in ([f"{REPO}/shell/desk/scenes/{scene}.glsl"] if scene in OURS else []) + [f"{where(p)}/{scene}.glsl"]:
        if os.path.isfile(f):
            with open(f) as h:
                return h.read()
    return ""


# lo que cambia del encargo según el material
STYLE = {"relief": "Estilo obligatorio: maqueta de arcilla y papel grueso. Cada masa es una pieza con canto: debajo, una franja estrecha de su color más oscuro; arriba, un filo claro; y una sombra suave hacia abajo a la derecha sobre lo que tiene detrás. Colores mate, sin brillos ni resplandores, casi todo en C[0], C[1] y C[2], y C[3] y C[4] solo en unas pocas piezas.",
         "brutal": "Estilo obligatorio: historieta neobrutalista. Colores totalmente planos, sin degradados, resplandores ni transparencias; cada forma lleva un contorno negro grueso, vec3(0.08,0.07,0.09), de unos 0.006, y si está delante, una sombra negra dura desplazada abajo a la derecha. Formas grandes, simples y simpáticas; si hay astros o personajes, con ojos y boca. Alguna masa puede llevar una trama de puntos."}


def new(p, text="", base=""):
    """una escena nueva, o `base` con los cambios que se piden. Va contando por líneas de JSON"""
    text = " ".join(text.split())[:400]
    cmd = shlex.split(settings.load(p).get("wall_ai") or "")
    old = source(p, base) if base else ""
    bad = (T("Escribe qué quieres ver") if not text else T("Di qué programa de IA usar en Ajustes, Fondo y colores") if not cmd
           else T("Instala %1 para usar esto", "qt6-shadertools") if not qsb() else T("Esa escena ya no está") if base and not old else "")
    if bad:
        emit({"error": bad})
        return 1
    tools = frame().split("// ---- ayudas\n")[1].split("// ---- fin de las ayudas")[0]
    with open(f"{REPO}/assets/escenas.txt") as f:
        rules = f.read().replace("//AYUDAS", tools)
    want = f"Esta es la escena que ya hay:\n{old}\nCámbiala así, sin tocar lo demás, y devuelve el código completo: {text}" if base else f"Fondo: {text}"
    kind = settings.load(p).get("material")
    rules += f"\n\n{STYLE[kind]}" if kind in STYLE else ""
    say = f"{rules}\n\n{want}"
    why = ""
    os.makedirs(where(p), exist_ok=True)
    for n in range(TRIES):
        emit({"step": T("Corrigiendo la escena…") if n else T("Cambiando la escena…") if base else T("Escribiendo la escena…")})
        out, err = ask(cmd, say)
        if err:
            emit({"error": err})
            return 1
        code = clean(out)
        emit({"step": T("Probándola…")})
        with tempfile.TemporaryDirectory() as d:
            try:
                check(code)
                compile_(code, d + "/e.qsb")
                probe(d + "/e")
            except Bad as e:
                why = str(e)
                say = f"{rules}\n\n{want}\n\nTu respuesta anterior:\n{code}\nTiene este fallo: {why}\nCorrígelo y devuelve el código completo."
                continue
            slug = re.sub("[^a-z0-9]+", "_", unicodedata.normalize("NFKD", text).encode("ascii", "ignore").decode().lower()).strip("_")[:32].strip("_")
            name = f"{slug or 'escena'}_{hashlib.md5(code.encode()).hexdigest()[:4]}"
            shutil.copyfile(d + "/e.qsb", f"{where(p)}/{name}.qsb")
        with open(f"{where(p)}/{name}.glsl", "w") as f:
            f.write(code)
        with open(f"{where(p)}/{name}.json", "w") as f:
            json.dump({"id": name, "text": text, "from": base, "material": kind if kind in STYLE else "flat"}, f, ensure_ascii=False)
        emit({"done": name})
        return 0
    print(why, file=sys.stderr)
    emit({"error": T("No salió bien esta vez. Prueba otra vez o descríbelo de otra forma")})
    return 1


def mine(p):
    """las escenas de la persona, la última primero"""
    out = []
    for f in sorted((f"{where(p)}/{n}" for n in (os.listdir(where(p)) if os.path.isdir(where(p)) else []) if n.endswith(".json")), key=os.path.getmtime, reverse=True):
        try:
            with open(f) as h:
                j = json.load(h)
            if os.path.isfile(f[:-5] + ".qsb"):
                out.append({"id": os.path.basename(f)[:-5], "text": str(j["text"]), "shader": f[:-5] + ".qsb", "material": j.get("material", "flat")})
        except (OSError, ValueError, KeyError, TypeError):
            pass
    return out


def drop(p, scene):
    """olvida una escena; los fondos ya guardados con ella llevan su copia"""
    if not re.fullmatch("[a-z0-9_]{1,48}", scene):
        return 1
    for e in ("json", "glsl", "qsb"):
        if os.path.exists(f"{where(p)}/{scene}.{e}"):
            os.remove(f"{where(p)}/{scene}.{e}")
    return 0


def main(p, args):
    if args[:1] == ["new"]:
        return new(p, *args[1:3])
    if args[:1] == ["drop"] and len(args) == 2:
        return drop(p, args[1])
    emit(mine(p))
    return 0
