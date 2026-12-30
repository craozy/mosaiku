"""Llevarse los ajustes a otro equipo o dárselos a alguien: un archivo .mosaiku (un zip) con el aspecto, la barra, los widgets, los perfiles y sus fondos.

Lo que viene de fuera no es de fiar: solo entran las claves de TAKE, con el tipo de las de fábrica y textos sin nada raro, y las imágenes
se comprueban. Nunca entran órdenes (la IA, las apps), monitores, ciudad ni cuentas; tampoco salen al exportar.
"""
import hashlib
import json
import os
import re
import shutil
import tempfile
import time
import zipfile

from . import hypr, settings, terminal, theme, tools
from .i18n import T
from .journal import sha

FORMAT = 1
EXT = ".mosaiku"
# clave -> a qué parte pertenece, para decir qué trae un archivo
TAKE = {"light": "look", "scheme": "look", "palette": "look", "tone": "look", "material": "look", "motion": "look", "round": "look", "gap": "look", "font": "look", "icon_fill": "look", "wall_fx": "look", "wall_intro": "look",
        "apps_theme": "look", "bar": "bar", "dock": "bar", "launcher": "bar", "notifs": "bar", "sounds": "sounds", "desk": "desk", "term": "term", "keys": "keys", "night": "look", "lock": "lock", "profiles": "profiles"}
# lo que es de este equipo aunque su grupo viaje
STAY = ("lock.boot", "notifs.dnd", "night.on", "dock.apps")
WIDGET = {"k", "x", "y", "ax", "ay", "id", "m", "w", "s"}          # de un widget, dónde va y cómo es; no lo que alguien escribió en él
PICS = (".jpg", ".jpeg", ".png", ".webp", ".gif", ".mp4", ".webm", ".mkv", ".mov")
MOST = 80 << 20         # lo más que ocupa un fondo dentro del archivo
PROFILE = {"light": bool, "scheme": str, "palette": str, "tone": str, "material": str, "sounds.on": bool, "sounds.pack": str, "sounds.vol": int, "notifs.dnd": bool, "night.on": bool, "night.temp": int}


class Bad(Exception):
    pass


def plain(v, deep=0):
    """números, sí o no y textos corrientes: sin saltos de línea, comillas, barras ni signos de consola"""
    if deep > 6:
        return False
    if isinstance(v, str):
        return len(v) <= 120 and re.fullmatch(r"[\w .:,+#%()&·¡!¿?\-]*", v) is not None and ".." not in v
    if isinstance(v, dict):
        return len(v) <= 200 and all(isinstance(k, str) and plain(k) and plain(x, deep + 1) for k, x in v.items())
    if isinstance(v, list):
        return len(v) <= 200 and all(plain(x, deep + 1) for x in v)
    return v is None or isinstance(v, (bool, int, float)) and abs(v) < 1e7


def fits(base, v):
    """los valores del mismo tipo que los de fábrica; el resto se quita"""
    if isinstance(base, dict) and base:
        return {k: fits(base[k], x) for k, x in v.items() if k in base and same(base[k], x)} if isinstance(v, dict) else {}
    return v


def same(a, b):
    if isinstance(a, bool) or isinstance(b, bool):
        return isinstance(a, bool) and isinstance(b, bool)
    return isinstance(a, (int, float)) and isinstance(b, (int, float)) or type(a) is type(b)


def profile(p, wall):
    """un perfil limpio, o None. `wall`: qué hacer con la ruta de su fondo"""
    if not isinstance(p, dict) or not isinstance(p.get("set"), dict) or not isinstance(p.get("name"), str):
        return None
    out = {"id": p["id"] if isinstance(p.get("id"), str) and re.fullmatch(r"[a-z0-9]{1,20}", p["id"]) else hashlib.md5(p["name"].encode()).hexdigest()[:8],
           "name": p["name"].strip()[:40], "icon": p["icon"] if isinstance(p.get("icon"), str) and re.fullmatch(r"[a-z0-9_]{1,40}", p["icon"]) else "tune",
           "at": p["at"] if isinstance(p.get("at"), str) and re.fullmatch(r"([01]\d|2[0-3]):[0-5]\d", p["at"]) else "",
           "set": {k: v for k, v in p["set"].items() if k in PROFILE and same(PROFILE[k](), v) and plain(v)}}
    w = wall(p["set"].get("wall")) if isinstance(p["set"].get("wall"), str) else ""
    if w:
        out["set"]["wall"] = w
    return out if out["name"] and plain(out["name"]) and out["set"] else None


def portable(raw, wall):
    """lo que puede viajar de unos ajustes"""
    base, out = settings.defaults(), {}
    for k in TAKE:
        if k not in raw or not same(base[k], raw[k]):
            continue
        v = json.loads(json.dumps(raw[k]))
        if k == "profiles":
            v = [x for x in (profile(y, wall) for y in v[:20]) if x]
        elif k == "desk":
            ws = v.get("widgets") if isinstance(v, dict) else None
            v = fits(base[k], {**v, "widgets": [{a: b for a, b in w.items() if a in WIDGET} for w in ws if isinstance(w, dict) and isinstance(w.get("k"), str)] if isinstance(ws, list) else None})
        elif k == "keys":
            ids = {x["id"] for x in hypr.keys()}
            v = {a: hypr.norm(b) if b else "" for a, b in v.items() if a in ids and isinstance(b, str)}
        elif k == "bar":
            v = fits({**base[k], "layout": {}, "mods": {}}, v)      # estos dos los completa la barra
        else:
            v = fits(base[k], v)
        for s in STAY:
            if s.startswith(k + "."):
                v.pop(s.split(".")[1], None)
        if k == "profiles":
            if v:
                out[k] = v
        elif plain(v):
            out[k] = v
    return out


def raw_settings(p):
    try:
        with open(p.settings) as f:
            r = json.load(f)
        return r if isinstance(r, dict) else {}
    except (OSError, ValueError):
        return {}


def export(p, to=""):
    raw, walls, left = settings.load(p), {}, []        # también lo que está de fábrica: quien lo reciba puede tenerlo cambiado

    def pack(path):
        if path in walls:
            return walls[path]
        path_ok = os.path.isfile(path) and path.lower().endswith(PICS)
        if not path_ok or os.path.getsize(path) > MOST:
            left.append(os.path.basename(path))
            walls[path] = ""
        else:
            walls[path] = f"{len([x for x in walls.values() if x]) + 1}{os.path.splitext(path)[1].lower()}"
        return walls[path]
    out = {"format": FORMAT, "version": tools.version_now(), "settings": portable(raw, pack)}
    now = raw.get("wall") or ""
    if now and pack(now):
        out["wall"] = walls[now]
    out["names"] = {n: os.path.basename(w) for w, n in walls.items() if n}
    if not to:
        base = tools.out("xdg-user-dir", "DOWNLOAD").strip()
        base = base if base and base != p.home and os.path.isdir(base) else p.home
        to = f"{base}/{time.strftime('%Y-%m-%d')}{EXT}"
        n = 1
        while os.path.exists(to):
            n += 1
            to = f"{base}/{time.strftime('%Y-%m-%d')}-{n}{EXT}"
    tmp = to + ".part"
    try:
        with zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED) as z:
            for w, n in walls.items():
                if not n:
                    continue
                z.write(w, "walls/" + n, zipfile.ZIP_STORED)
                r = theme.intro(w)
                if r.endswith(".json") and tools.recipe_of(r):       # uno hecho aquí: con su receta se vuelve a montar
                    z.write(r, f"walls/{n}.json")
            z.writestr("mosaiku.json", json.dumps(out, ensure_ascii=False, indent=1))
        os.replace(tmp, to)
    except OSError as e:
        if os.path.exists(tmp):
            os.remove(tmp)
        raise Bad(T("No se pudo guardar el archivo: %1", e.strerror or e)) from None
    return {"file": to, "parts": parts(out["settings"]), "left": left}


def parts(s):
    return list(dict.fromkeys(TAKE[k] for k in TAKE if k in s))


def look(path):
    """abre un archivo de estos y lo comprueba, sin aplicar nada: (contenido, zip)"""
    try:
        z = zipfile.ZipFile(path)
        infos = {i.filename: i for i in z.infolist()}
        if len(infos) > 100 or infos["mosaiku.json"].file_size > 1 << 20:
            raise ValueError
        j = json.loads(z.read("mosaiku.json"))
        if not isinstance(j, dict) or not isinstance(j.get("settings"), dict):
            raise ValueError
    except (OSError, ValueError, KeyError, RecursionError, zipfile.BadZipFile, NotImplementedError, RuntimeError):
        raise Bad(T("Ese archivo no es de Mosaiku o está dañado")) from None
    if not isinstance(j.get("format"), int) or j["format"] > FORMAT:
        raise Bad(T("Ese archivo es de una versión más nueva. Actualiza Mosaiku y vuelve a probar"))
    return j, z, infos


def take(p, path):
    """aplica un archivo. Antes guarda lo de ahora, para poder deshacerlo"""
    j, z, infos = look(path)
    base = tools.out("xdg-user-dir", "PICTURES").strip()
    pics = os.path.join(base if base and base != p.home else p.home + "/Pictures", "Mosaiku")
    names = j.get("names") if isinstance(j.get("names"), dict) else {}
    got = {}

    def unpack(n):
        if n in got:
            return got[n]
        got[n] = ""
        i = infos.get(f"walls/{n}")
        if not re.fullmatch(r"\d{1,3}\.[a-z0-9]{3,4}", n) or not n.endswith(PICS) or not i or i.file_size > MOST:
            return ""
        with tempfile.TemporaryDirectory() as d:
            tmp = f"{d}/{n}"
            with z.open(i) as a, open(tmp, "wb") as b:
                shutil.copyfileobj(a, b)
            film = n.endswith(theme.FILM)
            if not film and not theme.probe(tmp)[0]:
                return ""
            # hecho con Mosaiku: se guarda con los suyos y se vuelve a montar
            ri = infos.get(f"walls/{n}.json")
            r = tools.recipe_of(z.read(ri)) if ri and ri.file_size < 1 << 16 else None
            stem = re.sub(r"[^\w\-]+", "_", os.path.splitext(str(names.get(n, "")))[0]).strip("_")[:60] or "fondo"
            to = f"{p.walls}/creados" if r else pics
            os.makedirs(to + ("/intros" if r else ""), exist_ok=True)
            ext, k = os.path.splitext(n)[1], 1
            dst = f"{to}/{stem}{ext}"
            while os.path.exists(dst) and sha(dst) != sha(tmp):
                k += 1
                dst = f"{to}/{stem}-{k}{ext}"
            if not os.path.exists(dst):
                shutil.copyfile(tmp, dst)
            if r:
                theme.save_json(f"{to}/intros/{os.path.splitext(os.path.basename(dst))[0]}.json", r)
            got[n] = dst
        return got[n]
    new = portable(j["settings"], unpack)
    wall = unpack(j["wall"]) if isinstance(j.get("wall"), str) else ""
    raw = raw_settings(p)
    theme.save_json(before(p), raw)
    for k, v in new.items():
        old = raw.get(k)
        keep = {s.split(".")[1]: old[s.split(".")[1]] for s in STAY if s.startswith(k + ".") and isinstance(old, dict) and s.split(".")[1] in old}
        if k == "profiles":         # se suman a los que ya hay
            mine = [x for x in old or [] if isinstance(x, dict)] if isinstance(old, list) else []
            v = [x for x in mine if x.get("id") not in {y["id"] for y in v}] + v
        raw[k] = {**v, **keep} if isinstance(v, dict) else v
    if wall:
        raw["wall"] = wall
    put(p, raw)
    return {"parts": parts(new), "wall": wall}


def before(p):
    return f"{p.state}/antes-de-importar.json"


def undo(p):
    try:
        with open(before(p)) as f:
            raw = json.load(f)
        if not isinstance(raw, dict):
            raise ValueError
    except (OSError, ValueError):
        raise Bad(T("No hay nada que deshacer")) from None
    put(p, raw)
    os.remove(before(p))
    return {"undone": True}


def put(p, raw):
    """deja puestos estos ajustes en todo: colores, Hyprland y terminal"""
    os.makedirs(p.conf, exist_ok=True)
    theme.save_json(p.settings, raw)
    s = settings.load(p)
    theme.apply(p)
    hypr.write(p, s)
    hypr.apply_live(p, s)
    terminal.apply(p, s)


def near(p):
    """los .mosaiku que hay a mano, el último primero"""
    out = []
    for d in dict.fromkeys([tools.out("xdg-user-dir", n).strip() for n in ("DOWNLOAD", "DOCUMENTS", "DESKTOP")] + [p.home]):
        for f in os.listdir(d) if d and os.path.isdir(d) else []:
            if f.endswith(EXT) and os.path.isfile(f"{d}/{f}"):
                out.append(f"{d}/{f}")
    return sorted(out, key=os.path.getmtime, reverse=True)[:8]


def main(p, what, args):
    """para la terminal y para la interfaz: siempre una línea de JSON"""
    try:
        if what == "export":
            r = export(p, os.path.abspath(os.path.expanduser(args[0])) if args else "")
        elif args[:1] == ["--undo"]:
            r = undo(p)
        elif args[:1] == ["--list"]:
            r = {"files": near(p), "undo": os.path.exists(before(p))}
        elif args[:1] == ["--look"] and len(args) == 2:
            j, z, _ = look(os.path.expanduser(args[1]))
            z.close()
            v = j.get("version")
            r = {"file": args[1], "parts": parts(portable(j["settings"], lambda n: n)), "wall": isinstance(j.get("wall"), str), "version": v if isinstance(v, str) and plain(v) else ""}
        elif len(args) == 1 and not args[0].startswith("-"):
            r = take(p, os.path.expanduser(args[0]))
        else:
            return 2
    except Bad as e:
        r = {"error": str(e)}
    except theme.ThemeError as e:
        r = {"error": str(e)}
    print(json.dumps(r, ensure_ascii=False))
    return 1 if "error" in r else 0
