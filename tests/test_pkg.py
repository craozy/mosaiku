"""paquetes desde el lanzador, con sudo, pacman y paru de mentira: aquí no se instala nada ni se prueba ninguna contraseña de verdad"""
import contextlib
import io
import json
import os
import select
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mosaiku import pkg  # noqa: E402
from mosaiku.paths import REPO  # noqa: E402
from util import put  # noqa: E402

SUDO = """#!/usr/bin/python3
import os, subprocess, sys
assert sys.argv[1] == "-A"
for i in range(3):
    r = subprocess.run([os.environ["SUDO_ASKPASS"]], capture_output=True, text=True)
    if r.returncode:
        sys.exit("sudo: no password was provided")
    if r.stdout == "buena\\n":
        os.execvp(sys.argv[2], sys.argv[2:])
    print("Sorry, try again.", flush=True)
sys.exit("sudo: 3 incorrect password attempts")
"""
PACMAN = """#!/bin/sh
case $1 in
  -Q) [ -e "$FAKE/puesto" ] && echo "cosa 1-1"; exit;;
  -Qlq) echo /usr/bin/cosa; exit;;
esac
echo "resolving dependencies..."
echo ":: Retrieving packages..."
[ -n "$SLOW" ] && sleep 30
echo "(1/1) checking keys in keyring"
[ -n "$BAD" ] && { echo "error: failed retrieving file 'cosa' : The requested URL returned error: 404"; exit 1; }
printf 'a medias\\r(1/2) installing dep\\n'
sleep 0.2
echo "(2/2) installing cosa"
: > "$FAKE/puesto"
echo ":: Running post-transaction hooks..."
"""
PARU = """#!/bin/sh
echo ":: Resolving dependencies..."
echo "==> Making package: cosa 1-1"
exec sudo -A pacman -U cosa.pkg
"""


class Search(unittest.TestCase):
    def test_orden(self):
        r = lambda n, p=0: {"name": n, "desc": "", "pop": p}
        got = pkg.rank([r("lib-spot"), r("x"), r("spotifyd"), r("spotify"), r("spotify-b", 5), r("my-spotify")], ["spotify"])
        self.assertEqual([x["name"] for x in got], ["spotify", "spotify-b", "spotifyd", "my-spotify", "x", "lib-spot"])

    def test_oficiales(self):
        text = "extra/gst-plugin-x 0.15-3 (gst-plugins-rs)\n    Uno\nextra/playerctl 2.4.1-5 [installed]\n    Dos: con dos puntos\n"
        with mock.patch.object(pkg, "out", lambda *a: text):
            r = {x["name"]: x for x in pkg.official(["p"])}
        self.assertEqual((r["playerctl"]["got"], r["playerctl"]["ver"], r["playerctl"]["src"], r["playerctl"]["desc"]), (True, "2.4.1-5", "extra", "Dos: con dos puntos"))
        self.assertFalse(r["gst-plugin-x"]["got"])

    def test_primero_los_oficiales_aunque_aur_falle(self):
        def no(words):
            raise OSError
        with mock.patch.object(pkg, "official", lambda w: [{"name": "a"}]), mock.patch.object(pkg, "aur", no), mock.patch.object(pkg, "have", lambda *n: True), contextlib.redirect_stdout(io.StringIO()) as o:
            pkg.search("algo")
        a, b = map(json.loads, o.getvalue().splitlines())
        self.assertEqual((a["repo"], b["aur"], bool(b["note"])), ([{"name": "a"}], [], True))

    def test_intentos(self):
        now = time.mktime(time.strptime("2026-12-28 22:47:00", "%Y-%m-%d %H:%M:%S"))
        head = "ana:\nWhen                Type  Source   Valid\n"
        row = lambda t, v="V": f"2026-12-28 {t} SVC   polkit-1      {v}\n"
        self.assertEqual(pkg.attempts("", "", now), (None, 0))
        self.assertEqual(pkg.attempts(head, "", now), (3, 0))
        self.assertEqual(pkg.attempts(head + row("22:46:00") + row("22:46:01", "I") + row("20:00:00"), "", now), (2, 0))
        self.assertEqual(pkg.attempts(head + row("22:46:00") * 3, "# deny = 9\n", now), (0, 541))
        self.assertEqual(pkg.attempts(head + row("22:46:00") * 3, "deny = 5\n", now), (2, 0))


class Install(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()
        for n, t in (("sudo", SUDO), ("pacman", PACMAN), ("paru", PARU), ("faillock", "#!/bin/sh\n"), ("notify-send", "#!/bin/sh\necho \"$*\" >> \"$FAKE/avisos\"\n")):
            put(f"{self.d}/bin/{n}", t, 0o755)
        self.env = {"PATH": f"{self.d}/bin:/usr/bin", "XDG_RUNTIME_DIR": self.d, "FAKE": self.d, "PYTHONPATH": REPO, "HOME": self.d, "LANG": "C.UTF-8", "USER": "ana"}

    def tearDown(self):
        for x in self.ps:
            x.kill()
            x.wait()
            x.stdin.close()
            x.stdout.close()
        shutil.rmtree(self.d)
    ps = ()

    def start(self, *a, **env):
        p = subprocess.Popen([sys.executable, "-P", "-B", "-m", "mosaiku", "pkg", *a], env={**self.env, **env}, stdin=subprocess.PIPE, stdout=subprocess.PIPE, bufsize=0)
        self.ps = (*self.ps, p)
        p.got = []
        return p

    def until(self, p, key, wait=8):
        end = time.time() + wait
        while time.time() < end:
            if select.select([p.stdout], [], [], .2)[0]:
                x = p.stdout.readline()
                if not x:
                    break
                p.got.append(json.loads(x))
                if key in p.got[-1]:
                    return p.got[-1]
        self.fail(f"no llegó {key}: {p.got}")

    def send(self, p, **d):
        p.stdin.write(json.dumps(d).encode() + b"\n")

    def test_con_un_fallo_de_contrasena(self):
        p = self.start("install", "cosa", "repo")
        self.assertFalse(self.until(p, "ask")["bad"])
        self.assertEqual(os.stat(f"{self.d}/mosaiku").st_mode & 0o777, 0o700)
        self.assertEqual(os.stat(f"{self.d}/mosaiku/pkg.sock").st_mode & 0o777, 0o600)
        self.send(p, **{"pass": "mala"})
        self.assertTrue(self.until(p, "ask")["bad"])
        self.send(p, **{"pass": "buena"})
        self.assertEqual(self.until(p, "end")["end"], "ok")
        self.assertIn({"line": "(1/2) installing dep"}, p.got)
        self.assertEqual([x["stage"] for x in p.got if "stage" in x][-1], 2)
        self.assertNotIn("buena", json.dumps(p.got))
        self.assertEqual(p.wait(5), 0)
        self.assertEqual(os.listdir(f"{self.d}/mosaiku"), [])       # ni zócalo ni ayudante

    def test_sigue_aunque_muera_la_interfaz(self):
        p = self.start("install", "cosa", "aur")
        self.until(p, "ask")
        p.kill()
        p.wait()
        q = self.start("watch")
        self.assertEqual(self.until(q, "name"), {"name": "cosa", "src": "aur"})
        self.until(q, "ask")            # se repite para quien llega
        self.send(q, **{"pass": "buena"})
        time.sleep(.1)
        q.kill()
        end = time.time() + 8
        while time.time() < end and os.path.exists(f"{self.d}/mosaiku/pkg.sock"):
            time.sleep(.05)
        self.assertTrue(os.path.exists(f"{self.d}/puesto"))
        self.assertRegex(open(f"{self.d}/avisos").read(), "cosa (está listo|is ready)")      # nadie miraba: lo dice con un aviso

    def test_cancelar(self):
        for slow in ("", "1"):
            p = self.start("install", "cosa", "repo", SLOW=slow)
            self.until(p, "ask")
            if slow:
                self.send(p, **{"pass": "buena"})
                while "Retrieving" not in self.until(p, "line")["line"]:
                    pass
            self.send(p, cancel=1)
            self.assertEqual(self.until(p, "end")["end"], "cancel")
            self.assertFalse(os.path.exists(f"{self.d}/puesto"))
            p.wait(5)

    def test_lista_antigua(self):
        p = self.start("install", "cosa", "repo", BAD="1")
        self.until(p, "ask")
        self.send(p, **{"pass": "buena"})
        e = self.until(p, "end")
        self.assertEqual((e["end"], e["safe"]), ("fail", True))
        self.assertRegex(e["why"], "antigua|out of date")

    def test_la_tabla_de_curl(self):
        head = "  % Total    % Received % Xferd  Average Speed   Time    Time     Time  Current\r\n                                 Dload  Upload   Total   Spent    Left  Speed\r\n"
        row = " 12 1400M   12  170M    0     0  24.1M      0  0:00:58  0:00:07  0:00:51 25.0M"
        t, part = pkg.progress(row)
        for x in ("12 %", "170MB", "1400MB", "25.0MB/s", "0:00:51"):
            self.assertIn(x, t)
        self.assertLess(len(t), pkg.COLS)
        self.assertEqual(part, .12)
        self.assertIsNone(pkg.progress("  0     0    0     0    0     0      0      0 --:--:-- --:--:-- --:--:--     0"))
        new = pkg.progress(" 49  5.25M  49  2.62M   0      0  1.78M      0   00:02   00:01   00:01  2.43M")
        self.assertEqual(new[1], .49)
        self.assertIn("00:01", new[0])
        self.assertIsNone(pkg.progress("  0      0   0      0   0      0      0      0                              0"))
        self.assertRegex(pkg.progress("100  5.25M 100  5.25M   0      0  1.73M      0   00:03   00:03          2.21M")[0], r"2\.21MB/s$")
        self.assertIn("100 %", pkg.progress("100 1400M  100 1400M    0     0  24.1M      0  0:00:58  0:00:58 --:--:-- 25.0M")[0])
        self.assertEqual(pkg.progress("Receiving objects:  45% (450/1000)"), ("Receiving objects:  45% (450/1000)", .45))
        w, seen = pkg.Worker("x", "aur", ""), []
        w.tell = lambda d, keep=True: seen.append(d)
        w.lines("==> Making package: x\n==> Retrieving sources...\n" + head)
        self.assertEqual(w.stage, 0)                # bajar las fuentes aún es descargar
        w.lines(" 0  0\r" + row)
        self.assertEqual([x for x in seen if "live" in x or "part" in x][-2:], [{"live": t}, {"stage": 0, "part": .12}])
        w.lines("\r100 1400M  100 1400M    0     0  24.1M      0  0:00:58  0:00:58 --:--:-- 25.0M\n==> Extracting sources...\n")
        self.assertEqual([x["line"] for x in seen if "line" in x and ("Total" in x["line"] or "Dload" in x["line"])], [])
        self.assertIn({"live": ""}, seen)
        self.assertEqual((w.stage, w.part), (1, 0))

    def test_nombres_raros(self):
        for n in ("-Rns", "a;b", "a b", "../x", ""):
            self.assertIsNone(pkg.re.fullmatch(pkg.NAME, n), n)
        for n in ("libc++", "gtk4", "python-a.b", "r_x@1"):
            self.assertTrue(pkg.re.fullmatch(pkg.NAME, n), n)

    def test_sin_nada_en_marcha(self):
        self.assertEqual(self.start("watch").wait(5), 1)


if __name__ == "__main__":
    unittest.main()
