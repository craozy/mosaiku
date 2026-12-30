import collections
import contextlib
import io
import json
import os
import shutil
import sys
import tempfile
import tomllib
import unittest
import unittest.mock

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mosaiku import settings, theme  # noqa: E402
from mosaiku.journal import restore  # noqa: E402
from mosaiku.paths import Paths  # noqa: E402
from util import put, snapshot  # noqa: E402

REAL = shutil.which("matugen") and shutil.which("magick")
WALL = os.environ.get("MOSAIKU_TEST_WALL", "")


def lum(c):
    v = [int(c[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    v = [x / 12.92 if x <= .03928 else ((x + .055) / 1.055) ** 2.4 for x in v]
    return .2126 * v[0] + .7152 * v[1] + .0722 * v[2]


def contrast(a, b):
    a, b = sorted((lum(a), lum(b)), reverse=True)
    return (a + .05) / (b + .05)


class Theme(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        self.p = Paths(home=self.tmp, root=self.tmp + "/sys")
        os.makedirs(f"{self.tmp}/.local/share")
        x = self.p.xdg
        put(f"{x}/kitty/kitty.conf", "background_opacity 0.6\ninclude themes/noctalia.conf\n")
        put(f"{x}/alacritty/alacritty.toml", '[general]\nimport = ["~/.config/alacritty/themes/noctalia.toml"]\nlive_config_reload = true\n\n[env]\nTERM = "x"\n')
        put(f"{x}/gtk-4.0/gtk.css", '@import url("noctalia.css");\nbutton { color: red; }')
        put(f"{x}/gtk-3.0/gtk.css", "")
        put(f"{x}/qt6ct/qt6ct.conf", "[Appearance]\ncolor_scheme_path=/x/noctalia.conf\ncustom_palette=false\nstyle=Fusion\n")
        put(f"{x}/btop/btop.conf", 'color_theme = "Default"\nupdate_ms = 2000\n')
        put(f"{x}/foot/foot.ini", "[main]\nfont=X:size=10\n")

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def test_el_acceso_se_entera_del_teclado_y_el_idioma(self):
        d = self.p.sys(theme.GREETER) + "/theme"
        os.makedirs(d)
        put(f"{self.tmp}/f.jpg", "imagen")
        put(self.p.colors, '{"light": false, "primary": "#112233"}')
        put(f"{self.p.state}/wall.json", json.dumps({"image": f"{self.tmp}/f.jpg"}))
        settings.update(self.p, **{"lang": "en", "input.layout": "latam"})
        theme.resync(self.p)
        with open(d + "/colors.json") as f:
            c = json.load(f)
        self.assertEqual((c["lang"], c["kb_layout"], c["primary"]), ("en", "latam", "#112233"))

    def test_ajustes_rotos(self):
        put(self.p.settings, "{roto")
        s = settings.load(self.p)
        self.assertEqual(s["bar"]["pos"], "top")
        self.assertTrue([f for f in os.listdir(self.p.conf) if ".roto-" in f])

    def test_ajustes_de_otro_tipo_se_ignoran(self):
        put(self.p.settings, json.dumps({"light": "si", "round": 12.0, "bar": {"pos": "bottom", "seconds": 3}, "dock": 7, "futuro": 1}))
        s = settings.load(self.p)
        self.assertEqual((s["light"], s["round"], s["bar"]["pos"], s["bar"]["seconds"], s["dock"]["on"], s["futuro"]), (False, 12.0, "bottom", False, True, 1))

    def test_update_no_pierde_nada(self):
        put(self.p.settings, json.dumps({"bar": {"pos": "bottom"}, "x": 1}))
        settings.update(self.p, **{"bar.shape": "notch", "light": True})
        self.assertEqual(json.load(open(self.p.settings)), {"bar": {"pos": "bottom", "shape": "notch"}, "x": 1, "light": True})

    def test_alacritty_de_todas_las_formas(self):
        me, f = "~/.config/alacritty/mosaiku.toml", f"{self.p.xdg}/alacritty/alacritty.toml"
        cases = (('[general]\nimport = [\n  "a.toml" # uno\n]\n', ["a.toml"], {}), ('[general]\nimport = [\n  "a.toml", # uno\n]\n', ["a.toml"], {}), ('[general] # lo mio\nk = 1\n', [], {"k": 1}),
                 ('general.k = 1\n[env]\nA = "b"\n', [], {"k": 1}), ('[env]\nA = "b"\n', [], {}), ("", [], {}), ("[general]\nimport = []\n", [], {}))
        with unittest.mock.patch.object(theme, "ansi", lambda c, light: ["#000000"] * 16):
            for text, old, rest in cases:
                with self.subTest(text=text):
                    put(f, text)
                    out = theme.alacritty(self.p, collections.defaultdict(lambda: "#000000"), {"light": False})[f][0]
                    self.assertEqual(tomllib.loads(out)["general"], {"import": [*old, me], **rest})
                    put(f, out)
                    self.assertEqual(theme.alacritty(self.p, collections.defaultdict(lambda: "#000000"), {"light": False})[f][0], out)

    def test_zen(self):
        x, c = self.p.xdg, {**dict.fromkeys(("on_surface", "on_surface_variant", "outline", "outline_variant", "inverse_surface", "surface", "surface_container_low", "surface_container_high",
                                                "surface_container_highest"), "#000000"), "primary": "#e2c600", "inverse_primary": "#6c5e00", "surface_container": "#232011"}
        self.assertEqual(theme.zen_profile(self.p), "")
        put(f"{x}/zen/profiles.ini", "[Profile0]\nPath=a.Default (release)\n\n[Install15B]\nDefault=a.Default (release)\nLocked=1\n\n[Profile1]\nPath=b.Default\nDefault=1\n")
        os.makedirs(f"{x}/zen/b.Default")
        self.assertEqual(theme.zen_profile(self.p), f"{x}/zen/b.Default")      # el de [Install…] ya no existe
        d = f"{x}/zen/a.Default (release)"
        put(f"{d}/user.js", 'user_pref("a", 1);')
        put(f"{d}/chrome/userChrome.css", '@import url("otro.css");\n#x { color: red; }\n')
        before = snapshot(self.tmp, (".local/share/mosaiku",))
        s = settings.load(self.p)
        s["apps_off"] = [k for k in theme.app_table(self.p) if k != "zen"]
        self.assertEqual(theme.theme_apps(self.p, c, {**s, "light": False}), [])
        css = theme.read(f"{d}/chrome/mosaiku/userChrome.css")
        self.assertIn("--zen-primary-color: #e2c600 !important", css)
        self.assertIn("--zen-selected-bg: #6c5e00 !important", css)
        self.assertIn("--toolbar-color-scheme: dark", css)
        self.assertEqual(theme.read(f"{d}/user.js"), 'user_pref("a", 1);\n' + theme.ZEN_PREF + "\n")
        mine = theme.read(f"{d}/chrome/userChrome.css")
        self.assertLess(mine.index("otro.css"), mine.index("mosaiku/userChrome.css"))
        self.assertLess(mine.index("mosaiku/userChrome.css"), mine.index("#x"))
        theme.theme_apps(self.p, c, {**s, "light": True})
        for n in ("userChrome.css", "userContent.css"):
            self.assertNotIn("{{", theme.read(f"{d}/chrome/mosaiku/{n}"))
        self.assertIn("--toolbar-color-scheme: light", theme.read(f"{d}/chrome/mosaiku/userChrome.css"))
        self.assertEqual(theme.read(f"{d}/chrome/userChrome.css"), mine)
        self.assertEqual(restore(self.p).edited, [])
        self.assertEqual(before, snapshot(self.tmp, (".local/share/mosaiku",)))

    def test_bloque(self):
        t = theme.with_block("a\n", "b")
        self.assertEqual(theme.with_block(theme.with_block(t, "c"), ""), "a\n")
        self.assertEqual(theme.with_block(t, "b"), t)

    def test_el_acento_manda_si_lo_demas_no_tiene_color(self):
        auto = {"light": False, "palette": "auto", "scheme": "tonal"}
        for main, accent, want in (("#4e4b40", "#17a64e", "#17a64e"), ("#4e4b40", "#7a6650", "#4e4b40"), ("#41568e", "#ff0000", "#41568e")):
            fake = lambda what, light, scheme: {"source_color": accent if "--prefer" in what else main, "primary": "#ffffff"}
            with unittest.mock.patch.object(theme, "matugen", fake):
                self.assertEqual(theme.roles("x.jpg", auto)["source_color"], want)

    def test_en_relieve_todo_se_lee(self):
        for name, src in {**theme.PALETTES, "ash": "#777777", "lima": "#a0c020"}.items():
            for light in (True, False):
                with self.subTest(name, light=light):
                    c = theme.clay({"primary": src, "source_color": src}, light)
                    for a, b in (("on_primary", "primary"), ("on_tertiary", "tertiary"), ("on_primary_container", "primary_container"), ("on_tertiary_container", "tertiary_container"), ("on_secondary_container", "secondary_container"),
                                 ("on_error_container", "error_container"), *((a, b) for a in ("on_surface", "on_surface_variant", "primary_ink", "tertiary_ink") for b in ("surface", "surface_container_low", "surface_container", "surface_container_high"))):
                        self.assertGreater(contrast(c[a], c[b]), 4.5, (a, b, c[a], c[b]))
                    # en las apps el acento también se usa de letra
                    apps = theme.plain(c)
                    self.assertGreater(contrast(apps["primary"], apps["surface_container_low"]), 4.5)
                    self.assertGreater(contrast(apps["on_primary"], apps["primary"]), 4.5)
        flat = {"primary": "#112233", "surface": "#000000"}
        self.assertIs(theme.plain(flat), flat)

    def test_en_brutal_todo_se_lee(self):
        import colorsys
        for name, src in {**theme.PALETTES, "ash": "#777777", "rojo": "#e03020", "lima": "#a0c020"}.items():
            for light in (True, False):
                with self.subTest(name, light=light):
                    c = theme.brutal({"primary": src, "source_color": src}, light)
                    paints = [c[f"paint_{i}"] for i in range(5)]
                    self.assertEqual(len(set(paints)), 5)
                    for a, b in (("on_primary", "primary"), ("on_tertiary", "tertiary"), ("on_primary_container", "primary_container"), ("on_tertiary_container", "tertiary_container"), ("on_secondary_container", "secondary_container"),
                                 ("on_error_container", "error_container"), *((a, b) for a in ("on_surface", "on_surface_variant", "primary_ink", "tertiary_ink") for b in ("surface", "surface_container_low", "surface_container", "surface_container_high"))):
                        self.assertGreater(contrast(c[a], c[b]), 4.5, (a, b, c[a], c[b]))
                    for a in ("on_surface", "on_surface_variant"):
                        for p in paints:
                            self.assertGreater(contrast(c[a], p), 4.5, (a, p))
                    # el contorno se distingue de todo lo que rodea
                    for p in (*paints, c["primary"], c["surface_container"]):
                        self.assertGreater(contrast(c["edge"], p), 4.5 if light or p != c["primary"] else 1, p)
                    apps = theme.plain(c)
                    self.assertGreater(contrast(apps["primary"], apps["surface_container_low"]), 4.5)
                    self.assertGreater(contrast(apps["on_primary"], apps["primary"]), 4.5)
                    # ningún panel lleva el color de lo encendido
                    if name not in ("ash",) and light:
                        self.assertNotIn(min(theme.PAINTS, key=lambda p: abs((theme.hue(p[0]) - theme.hue(src) + .5) % 1 - .5))[0], paints)

    def test_cada_fondo_con_su_material(self):
        from mosaiku import walls
        w = self.p.walls
        for n in ("relieve-colinas.webp", "relieve-colinas-noche.webp", "personaje-tesela.webp", "expresivo-figuras.webp", "mosaiku-sierra.jpg", "starry-night.jpg", "traido.jpg", "creados/losas-menta-1-0-claro.jpg", "creados/dunas-violeta-1-0-claro.jpg", "creados/faro_ab12-tema-1-0-claro.jpg",
                  "creados/adaptado-brutal-yo-1a2b.jpg", "creados/adaptado-relieve-yo-1a2b.jpg"):
            put(f"{w}/{n}", "x")
        for n, j in (("losas-menta-1-0-claro", {"style": "losas"}), ("dunas-violeta-1-0-claro", {"style": "dunas"}), ("faro_ab12-tema-1-0-claro", {"style": "faro_ab12", "material": "brutal"})):
            put(f"{w}/creados/intros/{n}.json", json.dumps(j))
        mine = f"{self.tmp}/Fotos/relieve-mio.jpg"
        put(mine, "x")
        for path, want in ((f"{w}/relieve-colinas.webp", "relief"), (f"{w}/personaje-tesela.webp", "brutal"), (f"{w}/expresivo-figuras.webp", "flat"), (f"{w}/mosaiku-sierra.jpg", "flat"), (f"{w}/starry-night.jpg", "flat"), (f"{w}/traido.jpg", ""),
                           (f"{w}/creados/losas-menta-1-0-claro.jpg", "relief"), (f"{w}/creados/dunas-violeta-1-0-claro.jpg", "flat"), (f"{w}/creados/faro_ab12-tema-1-0-claro.jpg", "brutal"),
                           (f"{w}/creados/adaptado-brutal-yo-1a2b.jpg", "brutal"), (f"{w}/creados/adaptado-relieve-yo-1a2b.jpg", "relief"), (mine, ""), ("", "")):
            self.assertEqual(walls.material(self.p, path), want, path)
        for path, want in ((f"{w}/relieve-colinas.webp", True), (f"{w}/expresivo-figuras.webp", True), (f"{w}/creados/losas-menta-1-0-claro.jpg", True), (f"{w}/mosaiku-sierra.jpg", False), (mine, False)):
            self.assertEqual(walls.own(self.p, path), want, path)
        s = {"material": "relief", "wall": f"{w}/personaje-tesela.webp", "wall_by": {"flat": "", "relief": "", "brutal": ""}}
        self.assertEqual(theme.pick_wall(self.p, s), f"{w}/relieve-colinas.webp")                # la primera vez, uno de los suyos
        s["wall_by"]["relief"] = f"{w}/creados/losas-menta-1-0-claro.jpg"
        self.assertEqual(theme.pick_wall(self.p, s), s["wall_by"]["relief"])                      # luego, el último
        self.assertEqual(theme.pick_wall(self.p, {**s, "wall": mine}), mine)                      # una foto de la persona se queda
        os.remove(s["wall_by"]["relief"])
        self.assertEqual(theme.pick_wall(self.p, s), f"{w}/relieve-colinas.webp")                # el recordado ya no está
        with self.assertRaises(theme.ThemeError):
            theme.apply(self.p, f"{w}/personaje-tesela.webp", apps=False, material="flat")

    def test_los_fondos_de_fabrica_estan_y_son_de_su_material(self):
        from mosaiku import walls
        here = f"{theme.REPO}/assets/wallpapers"
        for kind, n in walls.FIRST.items():
            self.assertTrue(os.path.isfile(f"{here}/{n}"))
        for n in os.listdir(here):
            self.assertIn(walls.material(self.p, f"{here}/{n}"), walls.STYLES, n)
            if "-noche" not in n and not n.startswith("mosaiku"):
                self.assertTrue(os.path.isfile(f"{here}/{n[:-5]}-noche.webp"), n)

    @unittest.skipUnless(REAL, "necesita matugen y magick")
    def test_al_cambiar_de_material_cambia_el_fondo(self):
        from mosaiku import settings, tools
        go = lambda *a, **k: (theme.apply(self.p, *a, apps=False, **k), settings.load(self.p))[1]
        here = f"{theme.REPO}/assets/wallpapers/"
        a = go(here + "mosaiku-sierra.jpg", material="flat")["wall"]
        b = go(material="brutal")
        self.assertIn("personaje-", b["wall"])
        self.assertEqual(b["wall_by"], {"flat": a, "relief": "", "brutal": b["wall"]})
        go(here + "personaje-mate.webp")
        self.assertEqual(go(material="flat")["wall"], a)
        self.assertIn("personaje-mate", go(material="brutal")["wall"])
        # una foto de la persona, adaptada: es del material y trae su noche
        me = f"{self.tmp}/yo.png"
        import subprocess
        subprocess.run(["magick", "-size", "320x180", "gradient:navy-orange", me], check=True)
        with contextlib.redirect_stdout(io.StringIO()) as o:
            self.assertEqual(tools.adapt_wall(self.p, me), 0)
        got = json.loads(o.getvalue())["path"]
        self.assertTrue(os.path.isfile(got[:-4] + "-noche.jpg"))
        self.assertEqual(go(got)["wall"], got)
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(tools.adapt_wall(self.p, here + "personaje-mate.webp"), 1)
            self.assertEqual(tools.drop_wall(self.p, got), 0)
        self.assertFalse(os.path.exists(got[:-4] + "-noche.jpg"))

    def test_en_plano_no_se_toca_nada(self):
        c = {"primary": "#112233"}
        self.assertIs(theme.dress(c, {"material": "flat", "light": True}), c)
        self.assertIs(theme.dress(c, {"light": True}), c)

    def test_la_version_de_noche_sale_sola(self):
        put(f"{self.tmp}/a.webp", "día")
        self.assertEqual(theme.night(f"{self.tmp}/a.webp", False), f"{self.tmp}/a.webp")
        put(f"{self.tmp}/a-noche.webp", "noche")
        self.assertEqual(theme.night(f"{self.tmp}/a.webp", False), f"{self.tmp}/a-noche.webp")
        self.assertEqual(theme.night(f"{self.tmp}/a.webp", True), f"{self.tmp}/a.webp")

    @unittest.skipUnless(shutil.which("magick"), "necesita magick")
    def test_el_acento_es_el_color_vivo_que_mas_ocupa(self):
        import colorsys
        for name, hue in (("brujula", 137), ("colinas", 137), ("mosaico", 137), ("orbitas", 43), ("ventanas", 215), ("topografia", 182)):
            for part in ("", "-noche"):
                with self.subTest(name + part):
                    c = theme.accent(f"{theme.REPO}/assets/wallpapers/relieve-{name}{part}.webp")
                    h = colorsys.rgb_to_hls(*(int(c[i:i + 2], 16) / 255 for i in (1, 3, 5)))[0] * 360
                    self.assertLess(abs(h - hue), 14, c)
        self.assertEqual(theme.accent(f"{self.tmp}/no.jpg"), "")

    @unittest.skipUnless(REAL and WALL, "necesita matugen, magick y MOSAIKU_TEST_WALL")
    def test_de_verdad(self):
        # como foto de la persona: una de Mosaiku solo iría con su material
        wall = f"{self.tmp}/Fotos/mia.jpg"
        os.makedirs(os.path.dirname(wall), exist_ok=True)
        shutil.copyfile(WALL, wall)
        before = snapshot(self.tmp, (".local/share/mosaiku", ".config/mosaiku", ".local/state", ".cache"))
        for kw in ({}, {"light": True}, {"palette": "plum"}, {"palette": "ash", "light": True}, {"scheme": "tonal"}, {"palette": "#ff0000", "tone": "original"}, {"material": "relief"}, {"material": "relief", "light": True, "palette": "sky"}, {"material": "brutal"}, {"material": "brutal", "light": True}):
            with self.subTest(**kw):
                r = theme.apply(self.p, wall, **{"palette": "auto", "light": False, "scheme": "expressive", "tone": "duo", **kw})
                c = r["colors"]
                self.assertTrue(os.path.getsize(r["image"]) > 1000)
                for a, b in (("on_primary", "primary"), ("on_surface", "surface"), ("on_surface", "surface_container_highest"), ("on_tertiary", "tertiary"),
                             ("on_primary_container", "primary_container"), ("on_secondary_container", "secondary_container")):
                    self.assertGreater(contrast(c[a], c[b]), 4.4, (a, b, c[a], c[b]))
                for i, v in enumerate(theme.ansi(c, kw.get("light", False))[1:7]):
                    self.assertGreater(contrast(v, c["surface_container_low"]), 3.4, (i, v))
        x = self.p.xdg
        al = tomllib.load(open(f"{x}/alacritty/alacritty.toml", "rb"))
        self.assertEqual(al["general"]["import"], ["~/.config/alacritty/themes/noctalia.toml", "~/.config/alacritty/mosaiku.toml"])
        tomllib.load(open(f"{x}/alacritty/mosaiku.toml", "rb"))
        self.assertEqual(open(f"{x}/kitty/kitty.conf").read().count("include mosaiku.conf"), 1)
        g = open(f"{x}/gtk-4.0/gtk.css").read()
        self.assertLess(g.index("noctalia.css"), g.index("mosaiku.css"))
        self.assertLess(g.index("mosaiku.css"), g.index("button"))
        self.assertIn('color_theme = "mosaiku"', open(f"{x}/btop/btop.conf").read())
        self.assertEqual(restore(self.p).edited, [])
        self.assertEqual(before, snapshot(self.tmp, (".local/share/mosaiku", ".config/mosaiku", ".local/state", ".cache")))


@unittest.skipUnless(shutil.which("ffmpeg"), "necesita ffmpeg")
class Moving(unittest.TestCase):
    def test_un_video_da_una_imagen_y_uno_roto_lo_dice(self):
        import subprocess
        with tempfile.TemporaryDirectory() as t:
            p, v = Paths(home=t, root=t + "/sys"), f"{t}/un vídeo's.mp4"
            subprocess.run(["ffmpeg", "-v", "error", "-f", "lavfi", "-i", "color=red:size=64x64:duration=0.4", "file:" + v], check=True)
            a = theme.still(p, v)
            self.assertEqual(theme.probe(a), (64, 64))
            self.assertEqual(theme.still(p, v), a)
            self.assertEqual(theme.still(p, "/x/foto.jpg"), "/x/foto.jpg")
            raro = f"{t}/100%d [mar] ¿sí?.png"
            subprocess.run(["ffmpeg", "-v", "error", "-f", "lavfi", "-i", "color=blue:size=32x32", "-frames:v", "1", "-update", "1", "file:" + t + "/x.png"], check=True)
            os.rename(t + "/x.png", raro)
            self.assertEqual(theme.probe(theme.still(p, raro)), (32, 32))
            put(f"{t}/roto.webm", "no es un vídeo")
            with self.assertRaises(theme.ThemeError):
                theme.still(p, f"{t}/roto.webm")


class Kitty(unittest.TestCase):
    def test_cierra_sin_preguntar_salvo_que_se_diga_otra_cosa(self):
        import collections
        with tempfile.TemporaryDirectory() as d:
            p, c = Paths(home=d), collections.defaultdict(lambda: "#808080")
            for own, want in (("cursor_trail 1\n", 1), ("confirm_os_window_close -1\n", 0), ("# confirm_os_window_close 1\n", 1)):
                put(f"{p.xdg}/kitty/kitty.conf", own)
                t = theme.kitty(p, c, {"light": False})[f"{p.xdg}/kitty/mosaiku.conf"][0]
                self.assertEqual(t.count("confirm_os_window_close 0"), want, own)


if __name__ == "__main__":
    unittest.main()
