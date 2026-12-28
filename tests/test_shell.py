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


if __name__ == "__main__":
    unittest.main()
