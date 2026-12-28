"""Textos: el español está en el código; el inglés, en shell/en.json (lo comparten el instalador y la interfaz)."""
import json
import os

from .paths import REPO

LANG = "es"
_EN = None


def pick(lang="auto"):
    global LANG
    if lang in ("es", "en"):
        LANG = lang
    else:
        env = os.environ.get("LC_ALL") or os.environ.get("LC_MESSAGES") or os.environ.get("LANG") or ""
        LANG = "es" if env.startswith("es") else "en"
    return LANG


def T(s, *a):
    global _EN
    if LANG == "en":
        if _EN is None:
            try:
                with open(f"{REPO}/shell/en.json") as f:
                    _EN = json.load(f)
            except (OSError, ValueError):
                _EN = {}
        s = _EN.get(s, s)
    for i, v in enumerate(a, 1):
        s = s.replace(f"%{i}", str(v))
    return s
