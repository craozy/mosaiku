"""Exportar, importar, y el aviso de versión nueva."""
import contextlib
import io
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
import zipfile
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mosaiku import settings, share, tools  # noqa: E402
from mosaiku.paths import Paths  # noqa: E402
from util import put  # noqa: E402

PIC = shutil.which("magick")


class Base(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.tmp)
        self.p = self.home("uno")
        # nada de esto toca el escritorio de verdad
        for k, v in (("theme.apply", mock.DEFAULT), ("hypr.apply_live", mock.DEFAULT), ("hypr.write", mock.DEFAULT), ("terminal.apply", mock.DEFAULT)):
            m = mock.patch("mosaiku.share." + k, v)
            m.start()
            self.addCleanup(m.stop)
        m = mock.patch.object(tools, "out", lambda *a, **k: "")
        m.start()
        self.addCleanup(m.stop)

    def home(self, n):
        p = Paths(home=f"{self.tmp}/{n}", root=f"{self.tmp}/{n}/sys")
        os.makedirs(p.conf)
        os.makedirs(p.state)
        return p

    def zip(self, d, **files):
        f = self.tmp + "/x.mosaiku"
        with zipfile.ZipFile(f, "w") as z:
            z.writestr("mosaiku.json", d if isinstance(d, str) else json.dumps({"format": 1, "settings": {}, **d}))
            for n, b in files.items():
                z.writestr(n.replace("__", "/"), b)
        return f


class Share(Base):
    def test_no_sale_nada_personal(self):
        settings.update(self.p, **{"weather.city": "Quilmes", "wall_ai": "mi-ia --clave SECRETO", "apps.terminal": "x.desktop", "monitors": {"DP-1": {"mode": "x"}}, "wall_dirs": ["/home/pepa/fotos"], "dock.apps": ["raro.desktop"],
                                   "lock.boot": True, "input": {"layout": "es"}, "desk.widgets": [{"k": "text", "t": "mi SECRETO", "x": 3, "y": 4}, {"k": "photo", "file": "/home/pepa/yo.jpg", "x": 1, "y": 1}]})
        r = share.export(self.p, self.tmp + "/a.mosaiku")
        t = zipfile.ZipFile(r["file"]).read("mosaiku.json").decode()
        for bad in ("Quilmes", "SECRETO", "mi-ia", "x.desktop", "DP-1", "pepa", "raro", '"boot"', "layout\": \"es"):
            self.assertNotIn(bad, t)
        self.assertEqual([w["k"] for w in json.loads(t)["settings"]["desk"]["widgets"]], ["text", "photo"])

    @unittest.skipUnless(PIC, "necesita magick")
    def test_ida_y_vuelta(self):
        img, night = self.tmp + "/uno/mi fondo.png", self.tmp + "/uno/noche.jpg"
        for f, c in ((img, "red"), (night, "blue")):
            subprocess.run(["magick", "-size", "64x36", "xc:" + c, f], check=True)
        settings.update(self.p, **{"wall": img, "light": True, "bar.pos": "bottom", "bar.mods": {"clock": 3}, "round": 8, "keys": {"launcher": "SUPER + J"} if "launcher" in {k["id"] for k in share.hypr.keys()} else {},
                                   "profiles": [{"id": "a1", "name": "Noche", "icon": "nightlight", "at": "20:30", "set": {"wall": night, "light": False, "sounds.vol": 20}}]})
        r = share.export(self.p, self.tmp + "/a.mosaiku")
        self.assertEqual(r["left"], [])
        q = self.home("dos")
        settings.update(q, **{"wall_ai": "la suya", "lock.boot": True, "notifs.dnd": True, "dock.apps": ["suya.desktop"], "monitors": {"X": {}}, "bar.size": 130, "profiles": [{"id": "z", "name": "Mío", "set": {"light": True}}]})
        was = share.raw_settings(q)
        out = share.take(q, r["file"])
        s = settings.load(q)
        self.assertEqual((s["light"], s["bar"]["pos"], s["bar"]["mods"]["clock"], s["round"], s["bar"]["size"]), (True, "bottom", 3, 8, 100))
        self.assertEqual((s["wall_ai"], s["lock"]["boot"], s["notifs"]["dnd"], s["dock"]["apps"], s["monitors"]), ("la suya", True, True, ["suya.desktop"], {"X": {}}))      # lo de este equipo se queda
        self.assertEqual(s["wall"], f"{self.tmp}/dos/Pictures/Mosaiku/mi_fondo.png")
        self.assertTrue(os.path.isfile(s["wall"]))
        self.assertEqual([p["name"] for p in s["profiles"]], ["Mío", "Noche"])
        self.assertTrue(os.path.isfile(s["profiles"][1]["set"]["wall"]))
        self.assertIn("look", out["parts"])
        share.take(q, r["file"])         # otra vez: ni perfiles ni fondos repetidos
        self.assertEqual((len(settings.load(q)["profiles"]), len(os.listdir(f"{self.tmp}/dos/Pictures/Mosaiku"))), (2, 2))
        share.take(self.home("tres"), r["file"])
        share.put(q, was)
        self.assertEqual(share.raw_settings(q), was)

    def test_deshacer(self):
        settings.update(self.p, round=3)
        was = share.raw_settings(self.p)
        share.take(self.p, self.zip({"settings": {"round": 40}}))
        self.assertEqual(settings.load(self.p)["round"], 40)
        share.undo(self.p)
        self.assertEqual(share.raw_settings(self.p), was)
        with self.assertRaises(share.Bad):
            share.undo(self.p)

    def test_un_archivo_malo_no_cuela_nada(self):
        evil = {"wall_ai": "touch /tmp/malo", "apps": {"terminal": "malo"}, "monitors": {"a": {"mode": "x"}}, "camera": {"image": "/etc/passwd"}, "wall": "/etc/passwd", "wall_dirs": ["/"], "version": 9, "guide_done": True,
                "font": "X\nshell sh -c malo", "term": {"font": 'a" $(malo)', "prompt": "../../x", "size": 12}, "palette": "`malo`", "sounds": {"pack": "../../../etc", "vol": 30}, "round": "30", "gap": True, "light": 1,
                "bar": {"pos": "top\n", "size": 90}, "lock": {"boot": True, "off": 5}, "keys": {"no-existe": "SUPER + A", "launcher": "SUPER + A\nexec malo"},
                "profiles": [{"name": "x", "set": {"wall_ai": "malo", "wall": "../../etc/passwd", "light": "sí"}}, {"name": "$(malo)", "set": {"light": True}}, {"name": "Bien", "at": "99:99", "icon": "../x", "set": {"light": True, "sounds.vol": True}}, "no", None]}
        share.take(self.p, self.zip({"settings": evil, "wall": "../../../etc/passwd", "names": {"1.jpg": "../../../x.desktop"}}, **{"walls__1.jpg": "no soy una imagen", "..__..__fuera.jpg": "x"}))
        raw = share.raw_settings(self.p)
        t = json.dumps(raw)
        for bad in ("malo", "passwd", "..", "\\n", "$", "`"):
            self.assertNotIn(bad, t)
        self.assertEqual(set(raw) - {"profiles", "keys", "lock", "bar"}, set())
        self.assertEqual([(p["name"], p["at"], p["icon"], p["set"]) for p in raw["profiles"]], [("Bien", "", "tune", {"light": True})])
        self.assertNotIn("boot", raw.get("lock", {}))
        self.assertFalse(os.path.exists(self.tmp + "/fuera.jpg"))

    def test_archivos_que_no_son(self):
        put(self.tmp + "/no.mosaiku", "hola")
        for f in (self.tmp + "/no.mosaiku", self.tmp + "/no-existe", self.zip("[1]"), self.zip("{" * 5000), self.zip({"settings": []}), self.zip({"format": 99})):
            with self.assertRaises(share.Bad):
                share.look(f)
        self.assertEqual(share.raw_settings(self.p), {})

    def test_receta(self):
        ok = {"style": "aurora", "seed": 1, "size": 3, "colors": ["#112233"] * 6, "w": 10, "h": 10, "live": True, "shader": "/malo"}
        self.assertNotIn("shader", tools.recipe_of(json.dumps(ok).encode()))
        for bad in ({**ok, "style": "otra"}, {**ok, "colors": ["red"] * 6}, {**ok, "w": 1e999}, [], "x"):
            self.assertIsNone(tools.recipe_of(json.dumps(bad).encode()))


class Release(Base):
    def ask(self, *a, tag="v9.0.0"):
        with contextlib.redirect_stdout(io.StringIO()) as o, mock.patch.object(tools, "version_now", lambda: "1.0.0"), mock.patch.object(tools, "fetch", mock.Mock(side_effect=OSError) if tag is None else mock.Mock(return_value={"tag_name": tag})) as m:
            tools.release(self.p, *a)
        return json.loads(o.getvalue()), m.call_count

    def test_avisa_una_vez_y_pregunta_una_vez_al_dia(self):
        j, n = self.ask()
        self.assertEqual((j["new"], j["first"], n), ("9.0.0", True, 1))
        j, n = self.ask()
        self.assertEqual((j["new"], j["first"], n), ("9.0.0", False, 0))
        self.assertEqual(self.ask(True)[1], 1)

    def test_lo_que_no_es_mas_nuevo(self):
        for t in ("v1.0.0", "v0.9.9", "v1.0", "raro", "v1.0.0-beta"):
            self.assertEqual(self.ask(True, tag=t)[0]["new"], "", t)
        self.assertEqual(self.ask(True, tag="v1.0.10")[0]["new"], "1.0.10")
        self.assertEqual(self.ask(True, tag=None)[0], {"mine": "1.0.0", "error": "net", "new": "1.0.10"})

    @unittest.skipUnless(shutil.which("git"), "necesita git")
    def test_no_actualiza_una_carpeta_en_la_que_se_trabaja(self):
        from mosaiku import actions
        d = self.tmp + "/repo"
        git = lambda *a: subprocess.run(["git", "-c", "user.name=x", "-c", "user.email=x@x", "-C", d, *a], check=True, capture_output=True)
        os.makedirs(d)
        git("init", "-qb", "main")
        put(d + "/a", "1")
        git("add", "a")
        git("commit", "-qm", "a")

        def go():
            with mock.patch.object(actions, "source", lambda p: d), contextlib.redirect_stdout(io.StringIO()) as o:
                return tools.upgrade(self.p), o.getvalue()
        put(d + "/a", "otra cosa")
        self.assertIn("sin guardar", go()[1])
        git("commit", "-qam", "b")
        git("switch", "-qc", "otra")
        code, said = go()
        self.assertEqual((code, "rama main" in said), (1, True))


if __name__ == "__main__":
    unittest.main()
