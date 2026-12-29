"""el puntero: leer los temas, no fiarse de los archivos y poder volver atrás"""
import contextlib
import hashlib
import io
import json
import os
import re
import shutil
import struct
import sys
import tarfile
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from mosaiku import cursors, hypr, journal, settings  # noqa: E402
from mosaiku.paths import Paths  # noqa: E402


def xcur(*sizes):
    """un Xcursor de un color por tamaño: rojo a media opacidad"""
    toc, body, at = b"", b"", 16 + 12 * len(sizes)
    for s in sizes:
        toc += struct.pack("<III", 0xFFFD0002, s, at + len(body))
        body += struct.pack("<9I", 36, 0xFFFD0002, s, 1, s, s, 0, 0, 0) + struct.pack("<I", 0x80800000) * (s * s)
    return b"Xcur" + struct.pack("<III", 16, 0x10000, len(sizes)) + toc + body


def tar(files):
    b = io.BytesIO()
    with tarfile.open(fileobj=b, mode="w:gz") as t:
        for name, v in files:
            i = tarfile.TarInfo(name)
            if isinstance(v, str):
                i.type, i.linkname = tarfile.SYMTYPE, v
                t.addfile(i)
            else:
                i.size = len(v)
                t.addfile(i, io.BytesIO(v))
    return b.getvalue()


class Cursors(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()
        self.p = Paths(home=self.d, root=self.d + "/sys")
        self.raw = tar([("T/index.theme", b"[Icon Theme]\nName=T\n"), ("T/cursors/left_ptr", xcur(24, 64)), ("T/cursors/default", "left_ptr"), ("T/cursors/size_ver", xcur(24)),
                        ("T/cursors/malo", "../../../../etc/passwd"), ("T/cursors/abs", "/etc/passwd"), ("T/cursors/../../fuera", b"x"), ("Otro/cursors/left_ptr", b"no")])
        self.c = {"theme": "Tema", "dir": "T", "url": "https://github.com/x/y.tar.gz", "sha256": hashlib.sha256(self.raw).hexdigest()}
        for x in (mock.patch.object(cursors, "find", lambda t: self.c if t == "Tema" else None), mock.patch.object(hypr, "running", lambda: False),
                  mock.patch.dict(os.environ, {"DBUS_SESSION_BUS_ADDRESS": ""})):
            x.start()
            self.addCleanup(x.stop)
        self.addCleanup(shutil.rmtree, self.d)

    def put(self, *a):
        with contextlib.redirect_stdout(io.StringIO()) as o:
            r = cursors.put(self.p, *a)
        return r, json.loads(o.getvalue())

    def test_poner_y_volver(self):
        with mock.patch.object(cursors, "grab", lambda u: self.raw):
            self.assertEqual(self.put("Tema", "32"), (0, {"ok": "Tema"}))
        top = f"{self.d}/.local/share/icons/Tema"
        self.assertEqual(sorted(os.listdir(top + "/cursors")), ["default", "left_ptr", "ns-resize", "size_ver"])       # nada que apunte fuera
        self.assertFalse(os.path.exists(f"{self.d}/.local/share/fuera"))
        self.assertEqual(settings.load(self.p)["cursor"]["size"], 32)
        t = open(f"{self.p.state}/hypr.lua").read()
        self.assertIn('hl.env("XCURSOR_THEME", "Tema")', t)
        self.assertIn('hl.env("XCURSOR_SIZE", "32")', t)
        journal.restore(self.p)
        self.assertFalse(os.path.exists(top))

    def test_una_descarga_cambiada_no_se_usa(self):
        with mock.patch.object(cursors, "grab", lambda u: self.raw + b"x"):
            r, j = self.put("Tema")
        self.assertEqual((r, "error" in j), (1, True))
        self.assertFalse(os.path.exists(f"{self.d}/.local/share/icons"))
        self.assertEqual(self.put("../../x")[0], 1)

    def test_solo_de_los_sitios_previstos(self):
        for u in ("http://github.com/a", "https://malo.example/a", "https://github.com.malo.example/a", "file:///etc/passwd"):
            with self.assertRaises(ValueError):
                cursors.grab(u)

    def test_muestra(self):
        w, h, px = cursors.frame(xcur(24, 48, 96), 64)
        self.assertEqual((w, h, px[:4]), (48, 48, bytes((255, 0, 0, 128))))
        for bad in (b"", b"Xcur", b"PNG" * 30, xcur(24)[:200]):
            with contextlib.suppress(struct.error):
                self.assertIsNone(cursors.frame(bad))

    def test_con_los_colores_del_tema(self):
        raw = tar([("T/cursors/left_ptr", xcur(24)), ("T/cursors/default", "left_ptr")])
        fam = [{"id": "x", "name": "X", "repo": "a/b", "license": "", "colors": [{**self.c, "dot": ["#000000", "#FF0000"], "sha256": hashlib.sha256(raw).hexdigest()}]}]
        os.makedirs(self.p.state)
        top = f"{self.d}/.local/share/icons"

        def theme(line):
            with open(self.p.colors, "w") as f:
                json.dump({"surface": "#101010", "primary": line}, f)
        seen = []
        with mock.patch.object(cursors, "catalog", lambda: fam), mock.patch.object(cursors, "grab", lambda u: raw):
            theme("#00ff00")
            self.assertEqual(self.put("auto:x")[0], 0)
            for line, want in (("#00ff00", (0, 255, 0)), ("#0000ff", (0, 0, 255)), ("#0000ff", (0, 0, 255)), ("#ffffff", (255, 255, 255))):
                theme(line)
                self.assertEqual(cursors.retint(self.p), 0)
                with open(f"{top}/Mosaiku/cursors/default", "rb") as f:
                    self.assertEqual(tuple(cursors.frame(f.read())[2][:3]), want)
                seen.append(cursors.real(self.p, "auto:x"))
        self.assertEqual(seen, ["Mosaiku-A", "Mosaiku-B", "Mosaiku-B", "Mosaiku-A"])       # otro nombre solo si cambia algo
        self.assertIn('hl.env("XCURSOR_THEME", "Mosaiku")', open(f"{self.p.state}/hypr.lua").read())
        journal.restore(self.p)
        self.assertFalse(os.path.lexists(top))

    def test_lineas_enteras_con_varios_hilos(self):
        import threading

        class Slow(io.StringIO):
            def write(self, x):         # cada trozo da paso a los demás
                import time
                r = super().write(x)
                time.sleep(.001)
                return r
        with contextlib.redirect_stdout(Slow()) as o:
            ts = [threading.Thread(target=lambda: [cursors.say({"a": 1}) for _ in range(20)]) for _ in range(6)]
            [t.start() for t in ts]
            [t.join() for t in ts]
        self.assertEqual(o.getvalue().splitlines(), ['{"a": 1}'] * 120)

    def test_catalogo(self):
        all_ = [c for f in cursors.catalog() for c in f["colors"]]
        self.assertEqual(len({c["theme"] for c in all_}), len(all_))
        for c in all_:
            self.assertRegex(c["theme"], f"^{cursors.NAME}$")
            self.assertTrue(cursors.HOSTS.fullmatch(re.match(r"https://([^/]+)/", c["url"])[1]))
            self.assertTrue(c.get("sha256") or "codeload" in c["url"], c["theme"])


if __name__ == "__main__":
    unittest.main()
