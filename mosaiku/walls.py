"""De qué material es cada fondo. Los de Mosaiku, los clásicos y los que se hacen aquí van con uno; las fotos de la persona y los de la web, con cualquiera."""
import functools
import json
import os
import re

from .paths import REPO

KINDS = {"relieve": "relief", "personaje": "brutal", "mosaiku": "flat", "expresivo": "flat"}
STYLES = {"flat": ("teselas", "dunas", "cintas", "ciudad", "aurora", "mar", "bosque"), "relief": ("losas", "lomas", "rieles"), "brutal": ("azulejos", "rayos", "ondas")}
MADE = tuple(s for l in STYLES.values() for s in l)
# el que se pone la primera vez que se elige un material
FIRST = {"flat": "expresivo-figuras.webp", "relief": "relieve-colinas.webp", "brutal": "personaje-tesela.webp"}
IMAGES = (".jpg", ".jpeg", ".png", ".webp")


@functools.cache
def classics():
    try:
        with open(f"{REPO}/assets/classics.json") as f:
            return frozenset(json.load(f)["obras"])
    except (OSError, ValueError, KeyError):
        return frozenset()


def ours(paths):
    return [paths.walls, f"{paths.app}/assets/wallpapers", f"{REPO}/assets/wallpapers"]


def material(paths, path):
    """flat, relief o brutal; "" si vale para todos"""
    if not path:
        return ""
    top, name = os.path.split(os.path.realpath(path))
    stem = os.path.splitext(name)[0]
    if top == os.path.realpath(paths.walls + "/creados"):
        m = re.match("adaptado-(relieve|brutal)-", stem)
        if m:
            return {"relieve": "relief"}.get(m[1], m[1])
        try:
            with open(f"{top}/intros/{stem}.json") as f:
                j = json.load(f)
            return j["material"] if j.get("material") in STYLES else next((k for k, l in STYLES.items() if j.get("style") in l), "flat")
        except (OSError, ValueError, AttributeError, TypeError):
            return ""
    if top not in {os.path.realpath(d) for d in ours(paths)}:
        return ""
    return KINDS.get(stem.split("-")[0], "flat" if stem in classics() else "")


def fits(paths, path, kind):
    return material(paths, path) in ("", kind)


def own(paths, path):
    """ya viene con sus colores: no se tiñe a dos tonos"""
    kind = material(paths, path)
    return kind in ("relief", "brutal") or kind == "flat" and os.path.basename(path).startswith("expresivo-")


def first(paths, kind="flat"):
    """un fondo de Mosaiku para ese material, el suyo de siempre si está"""
    for d in ours(paths):
        names = sorted(n for n in (os.listdir(d) if os.path.isdir(d) else []) if n.lower().endswith(IMAGES))
        good = [n for n in names if material(paths, f"{d}/{n}") == kind and not re.search(r"-noche\.\w+$", n)]
        if good:
            return f"{d}/{FIRST[kind] if FIRST[kind] in good else good[0]}"
    return ""
