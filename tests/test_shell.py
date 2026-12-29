"""la interfaz por fuera: iconos, textos y reglas que evitan caídas"""
import glob
import json
import os
import re
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from mosaiku.paths import REPO  # noqa: E402
from mosaiku.shellctl import icon_theme  # noqa: E402

QML = [f for d in ("shell", "greeter") for f in glob.glob(f"{REPO}/{d}/**/*.qml", recursive=True) if not os.path.islink(os.path.dirname(f)) and "/dev-" not in f]


def read(f):
    with open(f) as h:
        return h.read()


class Icons(unittest.TestCase):
    def test_theme(self):
        with tempfile.TemporaryDirectory() as t:
            os.environ.pop("QS_ICON_THEME", None)
            for n in ("breeze", "breeze-dark", "Otro"):
                os.makedirs(f"{t}/usr/share/icons/{n}")
                open(f"{t}/usr/share/icons/{n}/index.theme", "w").close()
            h = f"{t}/casa"
            os.makedirs(f"{h}/.config/qt6ct")
            self.assertEqual(icon_theme(h, t), "breeze-dark")
            self.assertEqual(icon_theme(h, t, light=True), "breeze")
            with open(f"{h}/.config/kdeglobals", "w") as f:
                f.write("[General]\nx=1\n\n[Icons]\nTheme=Otro\n\n[KDE]\nTheme=mal\n")
            self.assertEqual(icon_theme(h, t), "Otro")
            with open(f"{h}/.config/qt6ct/qt6ct.conf", "w") as f:
                f.write("[Appearance]\nicon_theme=no-existe\n")
            self.assertEqual(icon_theme(h, t), "Otro")


class Rules(unittest.TestCase):
    def test_no_quickshell_hyprland(self):
        self.assertEqual([f for f in QML if re.search(r"^\s*import Quickshell\.Hyprland", read(f), re.M)], [])

    def test_ids(self):
        bad = [(f, m) for f in QML for m in re.findall(r"(?<![\w.{,] )(?<![{,])\bid: (x|y|z|state|data|scale)\b(?!\.)", read(f)) if "pragma Singleton" not in read(f)]
        self.assertEqual(bad, [])

    def test_spring_segments(self):
        n = int(re.search(r"n = (\d+)", read(f"{REPO}/shell/core/Mo.qml")).group(1))
        self.assertLessEqual(n, 10)

    def test_no_loose_animation_curves(self):
        self.assertEqual([f for f in QML if "bezierCurve" in read(f) and "/core/" not in f], [])


class Sounds(unittest.TestCase):
    def test_todos_estan_en_los_cuatro_materiales(self):
        snd = read(f"{REPO}/shell/core/Snd.qml")
        packs = re.findall(r'\{ v: "(\w+)"', snd)
        self.assertEqual(sorted(packs), sorted(os.listdir(f"{REPO}/assets/sounds")))
        self.assertIn(json.loads(read(f"{REPO}/shell/defaults.json"))["sounds"]["pack"], packs)
        many = {k: int(v) for k, v in re.findall(r"(\w+): (\d)", re.search(r"many: \(\{(.*?)\}\)", snd)[1])}
        ids = set(re.findall(r'(\w+): "(?:alerts|windows|session)"', snd)) | set(re.findall(r'\["(\w+)", \d+\]', snd))
        for f in QML:
            for call in re.findall(r"Snd\.play\(((?:[^()]|\([^()]*\))*)\)", read(f)):
                ids |= set(re.findall(r'"(\w+)"', re.sub(r'=== "\w+"', "", call)))
        self.assertGreater(len(ids), 20)
        lost = [f"{p}/{i}-{n}" for p in packs for i in ids for n in range(1, many.get(i, 3) + 1) if not os.path.exists(f"{REPO}/assets/sounds/{p}/{i}-{n}.opus")]
        self.assertEqual(lost, [])


class Texts(unittest.TestCase):
    def test_all_translated(self):
        en = json.loads(read(f"{REPO}/shell/en.json"))
        lit = r'\(\s*("(?:[^"\\]|\\.)*")'
        used = {}
        for f in QML:
            for m in re.findall(r"\bTr\.t" + lit, read(f)):
                used[json.loads(m)] = f
        for f in glob.glob(f"{REPO}/mosaiku/*.py"):
            for m in re.findall(r"\bT" + lit, read(f)):
                used[eval(m)] = f
        lost = sorted((k, os.path.relpath(f, REPO)) for k, f in used.items() if k not in en)
        self.assertEqual(lost, [], f"faltan {len(lost)} en en.json")
        for k in used:
            self.assertEqual(sorted(re.findall(r"%\d", k)), sorted(re.findall(r"%\d", en[k])), k)

    def test_en_reposo_no_gasta(self):
        for f in glob.glob(f"{REPO}/shell/**/*.qml", recursive=True):
            t = read(f)
            # mirar cada archivo abierto del sistema con un proceso gastaba medio núcleo, siempre
            self.assertNotRegex(t, r"for \w+ in /proc/\[0-9\]\*/fd/\*", f)
            # lo que gira sin parar va con Beat: una sola animación así redibuja la barra al ritmo de la pantalla
            self.assertNotRegex(t, r"NumberAnimation on (turn|rotation|phase|ph) \{[^}]*Infinite" if "/bar/" in f or f.endswith(("Wave.qml", "Widget.qml")) else r"(?!)", f)
        self.assertTrue(os.path.getsize(f"{REPO}/shell/ui/wave.frag.qsb"))

    def test_ajustes_no_pierde_paginas(self):
        t = read(f"{REPO}/shell/settings/Settings.qml")
        groups = t[t.index("readonly property var groups"):t.index("readonly property var pages")]
        ids = re.findall(r'\["(\w+)", "\w+", Tr\.t\("[^"]+"\), (\w+)\]', groups)
        self.assertEqual(len({a for a, _ in ids}), len(ids))
        self.assertEqual(sorted(c for _, c in ids), sorted(re.findall(r"Component \{ id: (\w+); \w+Page", t)))        # cada página, en un grupo
        index = t[t.index("readonly property var index"):t.index("readonly property string q")]
        self.assertEqual(set(re.findall(r'\["(\w+)", Tr\.t', index)) - {a for a, _ in ids}, set())
        opened = json.loads(read(f"{REPO}/shell/defaults.json"))["settings_open"]
        self.assertTrue(set(opened) <= set(re.findall(r'\{ id: "(\w+)"', groups)))

    def test_atajos_de_tmux_traducidos(self):
        from mosaiku.tools import TMUX_KEYS
        notes = set(re.findall(r'-N "([^"]+)"', read(f"{REPO}/config/tmux/tmux.conf")))
        self.assertEqual(notes, set(TMUX_KEYS))


if __name__ == "__main__":
    unittest.main()
