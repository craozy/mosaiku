import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mosaiku import hypr, settings  # noqa: E402
from mosaiku.paths import REPO, Paths  # noqa: E402
from util import put  # noqa: E402

HYPR = shutil.which("Hyprland")


def verify(home, main):
    env = {k: v for k, v in os.environ.items() if k != "HYPRLAND_INSTANCE_SIGNATURE"}
    rt = tempfile.mkdtemp(prefix="r")
    r = subprocess.run([HYPR, "--config", main, "--verify-config"], capture_output=True, text=True, env={**env, "HOME": home, "XDG_RUNTIME_DIR": rt}, timeout=20)
    shutil.rmtree(rt)
    return r.stdout.split("result:")[-1].strip()


class Hypr(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        self.p = Paths(home=self.tmp)
        os.environ.pop("HYPRLAND_INSTANCE_SIGNATURE", None)

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def test_norm(self):
        for a, b in (("shift + super + r", "SUPER + SHIFT + R"), ("Print", "Print"), ("SUPER+comma", "SUPER + comma"), ("", ""), ("SUPER + SHIFT", ""),
                     ("HYPER + A", ""), ('SUPER + "', ""), ("mod+Left", "SUPER + Left")):
            self.assertEqual(hypr.norm(a), b, a)

    def test_atajos_sin_repetir(self):
        ks = [hypr.norm(k["keys"]) for k in hypr.keys()]
        self.assertTrue(all(ks))
        self.assertEqual(len(ks), len(set(ks)))

    def test_cambiar_y_quitar(self):
        s = settings.defaults()
        s["keys"] = {"launcher": "SUPER + space", "files": "", "close": "basura + x"}
        t = "\n".join(hypr.bind_lines(s))
        self.assertNotRegex(t, r"m\.id \* 10")       # el número de un monitor cambia al reconectarlo: cuenta su nombre
        self.assertIn('hl.bind("SUPER + space", hl.dsp.exec_cmd("mosaiku launcher"))', t)
        self.assertNotIn("open files", t)

    def test_monitor(self):
        t = hypr.monitor_line("DP-1", {"mode": "3840x2160@120", "position": "0x0", "scale": 1.5, "vrr": "games", "hdr": True, "sdr": 60})
        for x in ('mode = "3840x2160@120"', 'scale = "1.5"', "vrr = 2", 'cm = "hdr"', "bitdepth = 10", "sdrbrightness = 1.6"):
            self.assertIn(x, t)
        self.assertEqual(hypr.monitor_line("A", {"enabled": False}), 'hl.monitor({ output = "A", disabled = true })')

    def test_lo_que_no_se_toca_queda_en_juegos(self):
        self.assertIn("vrr = 2", hypr.look_lines(settings.defaults(), {})[0])

    def test_entrada_de_ahora(self):
        says = {"input:kb_layout": {"str": "es", "set": True}, "input:kb_variant": {"str": "[[EMPTY]]"}, "input:sensitivity": {"float": 0.0}, "input:natural_scroll": {"bool": False}, "input:touchpad:tap_to_click": {"bool": True}}
        with mock.patch.object(hypr, "ask", lambda *a: says.get(a[1])):
            now = hypr.input_now()
        self.assertEqual(now, {"layout": "es", "variant": "", "sensitivity": 0.0, "natural": False, "pad_tap": True})
        with mock.patch.object(hypr, "ask", lambda *a: None):
            self.assertEqual(hypr.input_now(), {})

    def test_distribuciones(self):
        put(f"{self.tmp}/x.lst", "! model\n  pc101  x\n! layout\n  custom  A user-defined custom Layout\n  us  English (US)\n  es  Spanish\n! variant\n  intl  us: English (US, intl.)\n  cat  es: Catalan (Spain)\n! option\n  grp  Switch\n")
        d = hypr.layouts("zz", f"{self.tmp}/x.lst")
        self.assertEqual(d, {"layouts": [["us", "English (US)"], ["es", "Spanish"]], "variants": {"us": [["intl", "English (US, intl.)"]], "es": [["cat", "Catalan (Spain)"]]}})
        self.assertEqual(hypr.layouts("es", "/no/existe"), {"layouts": [], "variants": {}})

    def test_prueba_de_monitores(self):
        calls, spawned = [], []
        was = {"name": "A", "enabled": True, "width": 1920, "height": 1080, "rate": 60.0, "x": 0, "y": 0, "scale": 1, "transform": 0, "hdr": False, "sdr": 1}
        with mock.patch.object(hypr, "hyprctl", lambda *a, **k: calls.append(a) or "ok"), mock.patch.object(hypr, "spawn", lambda c, env=None: spawned.append(c)), \
                mock.patch.object(hypr, "monitors", lambda: [dict(was)]), mock.patch.object(hypr.time, "sleep", lambda s: None):
            self.assertEqual(hypr.trial(self.p, {"A": {"mode": "1920x1080@60"}}), "")
            token = spawned[0][-2]
            hypr.trial_guard(self.p, "otra", 0)                 # el vigilante de una prueba anterior no toca esta
            self.assertNotIn(("reload",), calls)
            hypr.trial_guard(self.p, token, 0)                  # nadie contestó: todo vuelve
            self.assertEqual(calls.count(("reload",)), 1)
            hypr.trial(self.p, {"A": {}})
            was["x"] = 500                                      # tras recargar no quedó donde estaba: se recoloca
            hypr.trial_end(self.p)
            self.assertIn('position = "0x0"', calls[-1][1])
            calls.clear()
            hypr.trial(self.p, {"A": {}})
            hypr.trial_end(self.p, keep=True)
            hypr.trial_guard(self.p, spawned[-1][-2], 0)        # confirmada: el vigilante ya no hace nada
            self.assertNotIn(("reload",), calls)
        with mock.patch.object(hypr, "hyprctl", lambda *a, **k: calls.append(a) or "mal modo"), mock.patch.object(hypr, "spawn", lambda c, env=None: None), mock.patch.object(hypr, "monitors", lambda: []):
            self.assertEqual(hypr.trial(self.p, {"A": {}}), "mal modo")
        self.assertEqual(calls[-1], ("reload",))
        self.assertFalse(os.path.exists(hypr.trial_mark(self.p)))

    def test_lua_no_se_rompe_con_comillas(self):
        self.assertEqual(hypr.q('a"b\\c\nd'), '"a\\"b\\\\c\\nd"')

    @unittest.skipUnless(HYPR, "necesita Hyprland")
    def test_verifica_sin_carpeta_de_sesion(self):
        with tempfile.TemporaryDirectory() as d:
            put(f"{d}/bien.lua", "-- nada\n")
            put(f"{d}/mal.lua", "esto no es lua\n")
            for env in ({}, {"XDG_RUNTIME_DIR": d + "/no-existe"}):
                with mock.patch.dict(os.environ, env):
                    if not env:
                        os.environ.pop("XDG_RUNTIME_DIR", None)
                    self.assertEqual(hypr.verify(f"{d}/bien.lua"), "config ok")
                    self.assertNotEqual(hypr.verify(f"{d}/mal.lua"), "config ok")

    @unittest.skipUnless(HYPR, "necesita Hyprland")
    def test_la_configuracion_es_valida(self):
        shutil.copytree(f"{REPO}/config/hypr", self.p.hypr)
        self.assertEqual(verify(self.tmp, f"{self.p.hypr}/hyprland.lua"), "config ok")      # sin el archivo generado
        s = settings.defaults()
        s["monitors"] = {"DP-1": {"mode": "1920x1080@60", "position": "0x0", "scale": 1, "vrr": "on", "hdr": True, "sdr": 40}, "HDMI-A-1": {"enabled": False}}
        s["input"] = {"layout": "es,us", "options": "grp:alt_shift_toggle", "sensitivity": -0.3, "accel": "flat", "natural": True, "pad_tap": False}
        for m in ("full", "none"):
            s["motion"] = m
            hypr.write(self.p, s)
            self.assertEqual(verify(self.tmp, f"{self.p.hypr}/hyprland.lua"), "config ok")
        self.assertFalse(hypr.write(self.p, s))
        put(self.p.colors, '{"light": true, "material": "relief", "primary": "#51bd7c", "outline_variant": "#c9b6a1", "surface": "#f4e8dc", "edge": "#cdb8a2"}')
        self.assertTrue(hypr.write(self.p, s))
        self.assertEqual(verify(self.tmp, f"{self.p.hypr}/hyprland.lua"), "config ok")
        put(self.p.colors, '{"light": true, "material": "brutal", "primary": "#a78bf5", "outline_variant": "#b9b0c1", "surface": "#fffdf6", "edge": "#151217"}')
        self.assertTrue(hypr.write(self.p, s))
        self.assertEqual(verify(self.tmp, f"{self.p.hypr}/hyprland.lua"), "config ok")

    def test_traslado_cachyos(self):
        h = self.p.hypr
        put(f"{h}/config/variables.lua", 'TERMINAL     = "kitty"\nFILE_MANAGER = "dolphin"\nBROWSER = "firefox"\n-- x\nMONITOR1 = "DP-4"\nMONITOR2 = ""\nPRIMARY_MONITOR = MONITOR1\n')
        put(f"{h}/config/monitors.lua", '-- hl.monitor({\n--     output    = MONITOR9,\n-- })\nhl.monitor({\n    output    = MONITOR1,\n    mode      = "preferred",\n    position  = "auto",\n    scale     = "1.25",\n})\n')
        put(f"{h}/config/inputs.lua", 'hl.config({ input = {\n  -- kb_layout = "fr",\n  kb_layout = "es",\n  kb_variant = "nodeadkeys",\n} })\nhl.gesture({ fingers = 4, direction = "horizontal", action = "workspace" })\n')
        put(f"{h}/config/environment.lua", 'hl.env("LIBVA_DRIVER_NAME", "nvidia")\nhl.env("FOO", "bar")\n')
        put(f"{h}/config/binds.lua", 'local mainMod = "SUPER"\nhl.bind(mainMod .. " + Q",           hl.dsp.window.close())\nhl.bind(mainMod .. " + D", hl.dsp.exec_cmd(CALC))\n'
                                     'hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen())\nhl.bind(mainMod .. " + Left",  hl.dsp.focus({ direction = "left" }))\nhl.bind(mainMod .. " + X", hl.dsp.exit())\n')
        put(f"{h}/config/rules.lua", 'hl.window_rule({ match = { class = "a" }, float = true })\nhl.window_rule({ match = { class = "(b)" }, float = true })\n')
        text, warn, apps = hypr.carry(self.p)
        self.assertEqual(apps, {"terminal": "kitty", "files": "dolphin", "browser": "firefox"})
        self.assertIn('local MONITOR1 = "DP-4"', text)
        self.assertIn('scale     = "1.25"', text)
        self.assertNotIn("MONITOR9", text)
        self.assertIn('kb_layout = "es"', text)
        self.assertIn('kb_variant = "nodeadkeys"', text)
        self.assertIn("LIBVA", text)
        self.assertNotIn("FOO", text)
        self.assertIn("hl.gesture", text)
        self.assertIn(("rules", 2), warn)
        self.assertEqual({w[1] for w in warn if w[0] == "key"}, {"SUPER + D"})
        if HYPR:
            put(f"{self.tmp}/c.lua", text)
            self.assertEqual(verify(self.tmp, f"{self.tmp}/c.lua"), "config ok")

    def test_traslado_con_bucles_y_vueltas(self):
        put(f"{self.p.hypr}/hyprland.lua", 'local hl = hl\nlocal KB = "es"\nfor _, m in ipairs(L) do hl.monitor({ output = m.name, mode = "preferred" }) end\nhl.config({ input = { kb_layout = KB } })\n')
        text, _, _ = hypr.carry(self.p)     # sin sesión: se copia, pero no puede tumbar lo demás
        self.assertIn('kb_layout = "es"', text)
        if HYPR:
            put(f"{self.tmp}/c.lua", text)
            self.assertEqual(verify(self.tmp, f"{self.tmp}/c.lua"), "config ok")
        now = {"name": "DP-1", "width": 1920, "height": 1080, "rate": 60.0, "x": 0, "y": 0, "scale": 1, "transform": 0}
        with mock.patch.object(hypr, "monitors", lambda: [now]):
            text = hypr.carry(self.p)[0]
        self.assertNotIn("m.name", text)
        self.assertIn('output = "DP-1"', text)

    def test_traslado_sin_nada(self):
        text, warn, apps = hypr.carry(self.p)
        self.assertEqual((warn, apps), ([], {}))


if __name__ == "__main__":
    unittest.main()
