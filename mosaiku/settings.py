"""settings.json: lo que cambió la persona encima de shell/defaults.json (la misma tabla que lee la interfaz)."""
import json
import os
import shutil

from .paths import REPO


def defaults():
    with open(f"{REPO}/shell/defaults.json") as f:
        return json.load(f)


def merge(base, over):
    """over sobre base; un valor de otro tipo que el de fábrica se ignora"""
    out = dict(base)
    for k, v in over.items():
        if isinstance(base.get(k), dict) and base[k]:
            if isinstance(v, dict):
                out[k] = {**base[k], **v} if k in ("layout", "mods") else merge(base[k], v)
        elif k not in base or type(v) is type(base[k]) or (isinstance(v, (int, float)) and isinstance(base[k], (int, float))
                                                          and not isinstance(v, bool) and not isinstance(base[k], bool)):
            out[k] = v
    return out


def load(paths):
    raw = {}
    try:
        with open(paths.settings) as f:
            raw = json.load(f)
        if not isinstance(raw, dict):
            raise ValueError
    except FileNotFoundError:
        pass
    except (ValueError, OSError):
        # roto: se aparta (una vez) y se sigue con lo de fábrica
        try:
            to = f"{paths.settings}.roto-{int(os.path.getmtime(paths.settings))}"
            if not os.path.exists(to):
                shutil.copy2(paths.settings, to)
        except OSError:
            pass
        raw = {}
    return merge(defaults(), raw)


def update(paths, **changes):
    """cambia claves de primer nivel (o "bar.pos") sin tocar las demás"""
    try:
        with open(paths.settings) as f:
            raw = json.load(f)
        if not isinstance(raw, dict):
            raw = {}
    except (OSError, ValueError):
        raw = {}
    for k, v in changes.items():
        at = raw
        *up, last = k.replace("__", ".").split(".")
        for u in up:
            if not isinstance(at.get(u), dict):
                at[u] = {}
            at = at[u]
        at[last] = v
    os.makedirs(paths.conf, exist_ok=True)
    tmp = f"{paths.settings}.tmp"
    with open(tmp, "w") as f:
        json.dump(raw, f, indent=2, ensure_ascii=False)
        f.write("\n")
    os.replace(tmp, paths.settings)
