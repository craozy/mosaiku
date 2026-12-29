"""Aplicaciones web: lo que se escribe, lo que dice el sitio de sí mismo y cómo se abren."""
import configparser
import json
import os
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mosaiku import apps, hypr, shellctl, theme, webapps as w  # noqa: E402
from mosaiku.journal import restore  # noqa: E402
from mosaiku.paths import Paths  # noqa: E402
from util import put  # noqa: E402

PIC = shutil.which("magick")
PAGE = """<html><head><title>Mi sitio | Inicio</title><link rel="manifest" href="/m.json"><link rel=icon href=chico.png sizes=16x16><link rel="apple-touch-icon" href="/toque.png"></head><body><title>otro</title>"""


class WebApps(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.tmp)
        self.p = Paths(home=self.tmp, root=self.tmp + "/sys")
        self.site = {}
        m = mock.patch.object(w, "fetch", self.fetch)
        m.start()
        self.addCleanup(m.stop)

    def fetch(self, url, most, timeout=10):
        if url not in self.site:
            raise OSError(url)
        x = self.site[url]
        return x if isinstance(x, tuple) else (x, url)

    def png(self, n, color="red", fmt="png32"):
        return subprocess.run(["magick", "-size", f"{n}x{n}", "xc:" + color, fmt + ":-"], check=True, capture_output=True).stdout

    def test_direcciones(self):
        for a, b in (("ejemplo.com", "https://ejemplo.com/"), (" HTTP://Ejemplo.com/Ruta?a=1#b ", "http://ejemplo.com/Ruta?a=1#b"), ("localhost:3000", "https://localhost:3000/"), ("http://[::1]:80/x", "http://[::1]:80/x"), ("ñandú.com", "https://ñandú.com/")):
            self.assertEqual(w.address(a), b)
        for bad in ("", "hola", "javascript:alert(1)", "file:///etc/passwd", "data:text/html,x", "https://", "a b.com", "https://yo:clave@x.com", 'x.com/"; rm', "x.com/`a`", "x.com\nExec=malo", "chrome://browser", "https://x.com:puerto/", None):
            self.assertEqual(w.address(bad), "", bad)

    def test_lo_que_dice_la_pagina(self):
        self.site = {"https://a.com/": PAGE.encode(), "https://a.com/m.json": json.dumps({"short_name": "Corto\n\x07 ", "icons": [{"src": "g.png", "sizes": "512x512"}, {"src": "s.png", "sizes": "512x512", "purpose": "monochrome"}, "raro"]}).encode()}
        name, icons = w.about("https://a.com/")
        self.assertEqual((name, icons[0]), ("Corto", "https://a.com/g.png"))
        self.assertNotIn("https://a.com/s.png", icons)
        del self.site["https://a.com/m.json"]
        name, icons = w.about("https://a.com/")
        self.assertEqual((name, icons[:2]), ("Mi sitio", ["https://a.com/toque.png", "https://a.com/chico.png"]))
        # mandada a entrar en otro sitio: ni su nombre ni su icono
        self.site["https://mail.g.com/"] = (b"<title>Entrar</title><link rel=icon href=/g.ico>", "https://accounts.g.com/signin")
        self.assertEqual(w.about("https://mail.g.com/"), ("", ["https://mail.g.com/apple-touch-icon.png", "https://mail.g.com/favicon.ico"]))
        for junk in (b"\xff\xfe\x00<", b"<title>" * 3000, b""):
            self.site["https://a.com/"] = junk
            w.about("https://a.com/")

    @unittest.skipUnless(PIC, "necesita magick")
    def test_crear_cambiar_y_quitar(self):
        self.site = {"https://a.com/": PAGE.encode(), "https://a.com/toque.png": self.png(180)}
        a = w.add(self.p, "a.com", "Mi [App]; %f \n$(malo) \\")
        self.assertEqual(a["id"], "mi-app-f-malo")
        c = configparser.RawConfigParser(strict=True)
        c.optionxform = str
        c.read(w.desktop(self.p, a["id"]))
        d = dict(c["Desktop Entry"])
        self.assertEqual((d["Exec"], d["StartupWMClass"], len(c.sections())), (f'"{self.tmp}/.local/bin/mosaiku" webapp open mi-app-f-malo', "mosaiku-mi-app-f-malo", 1))
        self.assertEqual(theme.probe(a["icon"]), (256, 256))
        corner = subprocess.run(["magick", a["icon"], "-format", "%[fx:p{0,0}.a] %[fx:p{128,128}.a]", "info:"], capture_output=True, text=True).stdout
        self.assertEqual(corner, "0 1")         # el cuadrado se redondea
        with self.assertRaises(w.Bad):
            w.add(self.p, "https://a.com")      # ya está
        self.assertEqual(w.add(self.p, "https://a.com/otra", "Mi app f malo")["id"], "mi-app-f-malo-2")
        w.rename(self.p, a["id"], "Nuevo")
        self.assertIn("\nName=Nuevo\n", open(w.desktop(self.p, a["id"])).read())
        w.drop(self.p, a["id"])
        self.assertEqual(list(w.load(self.p)), ["mi-app-f-malo-2"])
        self.assertFalse(os.path.exists(a["icon"]) or os.path.exists(w.desktop(self.p, a["id"])))
        restore(self.p)
        self.assertFalse(os.path.exists(w.desktop(self.p, "mi-app-f-malo-2")))

    @unittest.skipUnless(PIC, "necesita magick")
    def test_iconos(self):
        to = self.tmp + "/i.png"
        self.assertEqual(w.picture(self.png(64), to), 64)
        evil = b'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="9" height="9"><image xlink:href="/etc/passwd" width="9" height="9"/></svg>'
        w.picture(evil, to)
        for bad in (b"", b"hola", b"push graphic-context\nimage over 0,0 0,0 'url(http://x)'", b"%PDF-1.4", b"\x89PNG roto", b"<html><svg>"):
            self.assertEqual(w.picture(bad, to), 0, bad)
        # sin ninguno que sirva, su inicial
        self.site = {"https://web.b.com/": b"<title></title>"}
        a = w.add(self.p, "web.b.com")
        self.assertEqual((a["name"], theme.probe(a["icon"])), ("B", (256, 256)))

    @unittest.skipUnless(PIC, "necesita magick")
    def test_paginas_en_las_que_hay_que_entrar(self):
        """GitLab contesta «prohibido» a quien no entró: se quedaba con su inicial"""
        self.site = {"https://git.com/": b"<title>Git | Portada</title><link rel=icon href=/g.png sizes=192x192>", "https://git.com/g.png": self.png(192)}
        a = w.add(self.p, "git.com/panel/proyectos")
        self.assertEqual((a["name"], a["px"], a["url"]), ("Git", 192, "https://git.com/panel/proyectos"))
        self.site = {"https://solo.com/favicon.ico": self.png(48)}
        self.assertEqual(w.add(self.p, "solo.com/x")["px"], 48)

    @unittest.skipUnless(PIC, "necesita magick")
    def test_el_icono_que_zen_ya_conoce(self):
        prof = f"{self.p.xdg}/zen/x"
        put(f"{self.p.xdg}/zen/profiles.ini", "[Profile0]\nPath=x\nDefault=1\n")
        a = w.add(self.p, "cal.com")            # el sitio no dice nada
        self.assertEqual(a["px"], 0)
        os.makedirs(prof + "/chrome/mosaiku")
        db = sqlite3.connect(prof + "/favicons.sqlite")
        db.executescript("CREATE TABLE moz_icons(id INTEGER PRIMARY KEY, width INT, data BLOB); CREATE TABLE moz_pages_w_icons(id INTEGER PRIMARY KEY, page_url TEXT); CREATE TABLE moz_icons_to_pages(page_id INT, icon_id INT);"
                         "INSERT INTO moz_pages_w_icons VALUES(1,'https://cal.com/r/semana'),(2,'https://otro.com/https://cal.com/'); INSERT INTO moz_icons_to_pages VALUES(1,1),(1,2),(2,3);")
        db.executemany("INSERT INTO moz_icons VALUES(?,?,?)", [(1, 16, self.png(16)), (2, 64, self.png(64, "blue")), (3, 256, self.png(256))])
        db.commit()
        db.close()
        self.assertTrue(w.again(self.p, a["id"])["better"])
        b = w.load(self.p)[a["id"]]
        self.assertEqual(b["px"], 64)           # el mayor de ese sitio, y no el de otro
        self.assertNotEqual(b["pic"], a["pic"])         # otra ruta: el lanzador no se queda con la imagen de antes
        self.assertFalse(os.path.exists(a["icon"]))
        with open(w.desktop(self.p, a["id"])) as f:
            self.assertIn(f"Icon={w.icon(self.p, b)}\n", f.read())
        self.assertFalse(w.again(self.p, a["id"])["better"])
        put(prof + "/favicons.sqlite", "roto")
        self.assertEqual(w.kept(self.p, "https://cal.com/"), [])

    def test_la_lista_rota_no_rompe(self):
        for t in ("", "[]", '{"a": 1}', '{"../x": {"name": "x", "url": "https://x.com"}}', '{"a": {"name": "x", "url": "javascript:1"}}'):
            put(w.book(self.p), t)
            self.assertEqual(w.load(self.p), {})

    def test_como_se_abre(self):
        put(w.book(self.p), json.dumps({"a": {"name": "A", "url": "https://a.com/", "px": 180}}))
        top, prof = self.p.sys("/opt/zen-browser-bin"), f"{self.p.xdg}/zen/x"
        ran, pids, wins = [], [], []
        ask = lambda *a: wins
        with mock.patch.object(shellctl, "spawn", lambda c, env=None: ran.append(c)), mock.patch.object(shellctl, "procs", lambda n: [(x, []) for x in pids] if n == "zen-bin" else []), \
                mock.patch.object(hypr, "ask", ask), mock.patch.object(hypr, "hyprctl", lambda *a: ran.append(a)), mock.patch.object(w.shutil, "which", lambda n: None):
            self.assertEqual(w.open_(self.p, "a")["how"], "browser")
            put(top + "/application.ini", "x")
            put(top + "/zen-bin", "x")
            os.chmod(top + "/zen-bin", 0o755)
            self.assertEqual(w.open_(self.p, "a")["how"], "window")        # Zen sin el cargador
            put(top + "/mosaiku.js", "x")
            put(f"{self.p.xdg}/zen/profiles.ini", "[Profile0]\nPath=x\nDefault=1\n")
            put(prof + "/chrome/mosaiku/webapps.sys.mjs", "x")
            self.assertEqual(w.open_(self.p, "a")["how"], "app")
            self.assertEqual(ran[-1], [top + "/zen-bin", "-mosaiku-app", "a"])
            pids.append(77)
            self.assertEqual(w.open_(self.p, "a")["how"], "window")        # abierto desde antes
            put(prof + "/chrome/mosaiku/webapps.pid", "77")
            self.assertEqual(w.open_(self.p, "a")["how"], "app")
            wins.append({"class": "mosaiku-a", "address": "0x5"})
            self.assertEqual(w.open_(self.p, "a")["how"], "focus")
            with self.assertRaises(w.Bad):
                w.open_(self.p, "nada")

    def test_zen_la_recibe(self):
        prof = f"{self.p.xdg}/zen/x"
        put(f"{self.p.xdg}/zen/profiles.ini", "[Profile0]\nPath=x\nDefault=1\n")
        os.makedirs(prof + "/chrome/mosaiku")
        w.save(self.p, {"a": {"name": "A", "url": "https://a.com/"}})
        with open(prof + "/chrome/mosaiku/webapps.json") as f:
            self.assertEqual(json.load(f), {"a": {"name": "A", "url": "https://a.com/"}})
        self.assertTrue(apps)


if __name__ == "__main__":
    unittest.main()
