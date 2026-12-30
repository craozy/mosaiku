import getpass
import contextlib
import io
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mosaiku import actions, apps, cli, greeter, hypr, journal, settings, shellctl, system, theme, tools  # noqa: E402
from mosaiku.paths import Paths  # noqa: E402
from mosaiku.plan import EXTRAS, Options  # noqa: E402
from util import put, snapshot  # noqa: E402

REAL = shutil.which("matugen") and shutil.which("magick") and shutil.which("Hyprland")
# la paleta y la pintura se prueban en test_theme; aquí basta calcularlas una vez
_roles, _seen = theme.roles, {}


def roles_once(image, s):
    k = (os.path.basename(image), s["light"], s["scheme"], s["palette"])
    if k not in _seen:
        _seen[k] = _roles(image, s)
    return dict(_seen[k])


OWN = (".local/share/mosaiku", ".config/mosaiku", ".local/state/mosaiku", ".cache/mosaiku")


ROOT = []


def fake_root(cmd, data=None):
    if cmd[0] in ("usermod", "systemctl"):         # ni la cuenta ni los servicios de verdad se tocan
        ROOT.append(cmd)
        return
    subprocess.run(cmd, input=data.encode() if isinstance(data, str) else data, check=True)


class Base(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        self.p = Paths(home=self.tmp, root=self.tmp + "/sys")
        # nada de esto puede tocar la sesión de verdad
        self.fns = (theme.roles, theme.paint, hypr.verify)
        actions.font_cache = lambda d: None
        if "ida_y_vuelta" not in self.id():       # Hyprland tarda dos segundos: basta preguntarle una vez
            hypr.verify = lambda path: "config ok"
        theme.roles, theme.paint = roles_once, lambda src, c, tone, out: put(out, "imagen")
        self.keep = (shellctl.procs, tools.procs, system.procs, hypr.running)
        shellctl.procs = tools.procs = system.procs = lambda n: []
        hypr.running = lambda: False
        x = self.p.xdg
        for d in (".local/share", ".local/state", ".cache", ".local/bin"):
            os.makedirs(f"{self.tmp}/{d}")
        put(f"{x}/hypr/hyprland.lua", 'require("config.monitors")\nrequire("config.binds")\n')
        put(f"{x}/hypr/config/monitors.lua", 'hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })\n')
        put(f"{x}/hypr/config/binds.lua", 'local mainMod = "SUPER"\nhl.bind(mainMod .. " + Q", hl.dsp.window.close())\nhl.window_rule({ match = { class = "x" }, float = true })\n', 0o600)
        put(f"{x}/hypr/config/variables.lua", 'TERMINAL = "kitty"\n')
        put(f"{x}/kitty/kitty.conf", "font_size 11\n")
        put(f"{x}/gtk-4.0/gtk.css", '@import url("noctalia.css");\n')
        put(f"{x}/qt6ct/qt6ct.conf", "[Appearance]\ncolor_scheme_path=/x\ncustom_palette=true\n")
        put(self.p.sys("/etc/greetd/config.toml"), '[terminal]\nvt = 1\n\n[default_session]\ncommand = "/usr/bin/noctalia-greeter-session"\nuser = "greeter"\n')
        os.makedirs(self.p.sys("/var/lib"))
        os.makedirs(self.p.sys("/usr/local/bin"))
        self.said = []

    def tearDown(self):
        shellctl.procs, tools.procs, system.procs, hypr.running = self.keep
        theme.roles, theme.paint, hypr.verify = self.fns
        shutil.rmtree(self.tmp)

    def opts(self, **kw):
        o = Options(self.p, have=set(), repo=set(), paru=True)
        o.classics = False
        o.greeter = True
        o.extras = {"noise", "camera"}
        for k, v in kw.items():
            setattr(o, k, v)
        return o

    def install(self, **kw):
        i = actions.Install(self.opts(**kw), say=self.said.append, sudo=fake_root, run=lambda c: True, skip_packages=True)
        return i, i.go()

    def restore(self, **kw):
        return actions.restore(self.p, say=self.said.append, sudo=fake_root, run=lambda c: True, **kw)

    def snap(self):
        return snapshot(self.tmp, OWN)


@unittest.skipUnless(REAL, "necesita matugen, magick y Hyprland")
class Install(Base):
    def test_ida_y_vuelta(self):
        b = self.snap()
        i, ok = self.install()
        self.assertTrue(ok, i.failed)
        self.assertEqual(i.failed, [])
        self.assertNotEqual(b, self.snap())
        self.assertIn('scale = "auto"', open(f"{self.p.hypr}/config/carried.lua").read())
        self.assertEqual(settings.load(self.p)["apps"]["terminal"], "kitty.desktop")
        self.assertIn(greeter.SESSION, open(self.p.sys(greeter.CONF)).read())
        sh = open(self.p.sys(greeter.SESSION)).read()
        self.assertIn("sh -c 'exec /usr/bin/noctalia-greeter-session'", sh)
        self.assertEqual(subprocess.run(["sh", "-n"], input=sh, text=True).returncode, 0)
        self.assertTrue(os.path.exists(self.p.sys("/var/lib/mosaiku-greeter/theme/colors.json")))
        self.assertTrue(os.access(f"{self.p.bin}/mosaiku", os.X_OK))
        r = self.restore()
        self.assertEqual((r.failed, r.edited), ([], []))
        self.assertEqual(b, self.snap())
        self.assertTrue(os.path.exists(self.p.settings))
        self.assertFalse(os.path.exists(self.p.app))

    def test_corte_en_cada_paso(self):
        b = self.snap()
        for stop in ("do_files", "do_hypr", "do_walls", "do_colors", "do_extras", "do_greeter", "do_verify"):
            with self.subTest(stop=stop):
                i = actions.Install(self.opts(), say=self.said.append, sudo=fake_root, run=lambda c: True, skip_packages=True)
                setattr(i, stop, lambda: (_ for _ in ()).throw(KeyboardInterrupt()))
                with self.assertRaises(KeyboardInterrupt):
                    i.go()
                self.restore()
                self.assertEqual(b, self.snap())

    def test_reinstalar_conserva_y_no_pisa_lo_editado(self):
        b = self.snap()
        self.install()
        settings.update(self.p, **{"bar.shape": "notch"})
        put(f"{self.p.hypr}/config/user.lua", "-- lo mio\n")
        put(f"{self.p.hypr}/config/rules.lua", "-- editado\n")
        i, ok = self.install()
        self.assertTrue(ok, i.failed)
        self.assertEqual(open(f"{self.p.hypr}/config/user.lua").read(), "-- lo mio\n")
        self.assertEqual(open(f"{self.p.hypr}/config/rules.lua").read(), "-- editado\n")
        self.assertIn("mosaiku-ventanas", open(f"{self.p.hypr}/config/rules.lua.nuevo").read())
        self.assertEqual(settings.load(self.p)["bar"]["shape"], "notch")
        # la pantalla de acceso sigue recordando la de antes, no a sí misma
        self.assertIn("noctalia-greeter-session", open(self.p.sys(greeter.SESSION)).read())
        self.restore()
        self.assertEqual(b, self.snap())

    def test_actualizar_varias_veces_no_quita_nada_de_la_persona(self):
        b, h = self.snap(), self.p.hypr
        kw = {"greeter": False, "extras": set()}
        self.install(**kw)
        put(f"{self.tmp}/dot/user.lua", "-- mio\n")
        put(f"{h}/config/rules.lua", "-- editado\n")
        put(f"{h}/hypridle.conf", "idle\n")
        put(f"{h}/scripts/a.sh", "#!/bin/sh\n", 0o755)
        os.remove(f"{h}/config/user.lua")
        os.symlink(f"{self.tmp}/dot/user.lua", f"{h}/config/user.lua")
        carried = open(f"{h}/config/carried.lua").read()
        for _ in range(3):
            i, ok = self.install(**kw)
            self.assertTrue(ok, i.failed)
            self.assertEqual(i.edited, ["config/rules.lua"])
            self.assertEqual(open(f"{h}/config/rules.lua").read(), "-- editado\n")
            self.assertIn("mosaiku-ventanas", open(f"{h}/config/rules.lua.nuevo").read())
            self.assertEqual(open(f"{h}/hypridle.conf").read(), "idle\n")
            self.assertTrue(os.access(f"{h}/scripts/a.sh", os.X_OK))
            self.assertEqual(os.readlink(f"{h}/config/user.lua"), f"{self.tmp}/dot/user.lua")
            self.assertEqual(open(f"{h}/config/carried.lua").read(), carried)
        r = self.restore()
        self.assertEqual({os.path.relpath(s, h) for s, _ in r.edited}, {"config/rules.lua", "hypridle.conf", "scripts/a.sh"})
        shutil.rmtree(f"{self.tmp}/dot")
        self.assertEqual(b, self.snap())

    def test_las_notas_se_quedan_al_restaurar(self):
        self.install(greeter=False)
        put(f"{self.p.state}/desk.json", '{"n": "hola"}')
        self.restore()
        self.assertEqual(os.listdir(self.p.state), ["desk.json"])

    def test_desinstalar_saca_lo_editado_de_las_copias(self):
        self.install(greeter=False)
        put(f"{self.p.hypr}/config/mio.lua", "mio\n")
        r = self.restore(forget=True)
        self.assertFalse(os.path.exists(self.p.data) or os.path.exists(self.p.state))
        self.assertEqual([open(q).read() for _, q in r.edited], ["mio\n"])

    def test_un_error_cualquiera_se_cuenta_y_no_revienta(self):
        i = actions.Install(self.opts(), say=self.said.append, sudo=fake_root, run=lambda c: True, skip_packages=True)
        i.do_hypr = lambda: None + 1
        self.assertFalse(i.go())
        put(self.p.settings, '{"apps": 5}')
        settings.update(self.p, **{"apps.terminal": "kitty"})
        self.assertEqual(settings.load(self.p)["apps"]["terminal"], "kitty")

    def test_ajustes_rotos_se_apartan_una_vez(self):
        put(self.p.settings, "{mal")
        for t in (1, 2):
            with mock.patch("time.time", lambda: t):
                settings.load(self.p)
        self.assertEqual(len(os.listdir(self.p.conf)), 2)

    def test_app_sin_permiso_no_para(self):
        os.chmod(f"{self.p.xdg}/kitty", 0o555)
        i, ok = self.install(greeter=False)
        os.chmod(f"{self.p.xdg}/kitty", 0o755)
        self.assertTrue(ok)
        self.assertEqual([(f[0], f[1]) for f in i.failed], [(actions.T("Colores de %1", "kitty"), False)])
        self.assertIn("mosaiku.css", open(f"{self.p.xdg}/gtk-4.0/gtk.css").read())

    def test_lo_que_no_es_utf8(self):
        for f in (f"{self.p.xdg}/kitty/kitty.conf", f"{self.p.hypr}/config/binds.lua"):
            with open(f, "wb") as h:
                h.write("# tama\u00f1o\n".encode("latin-1"))
        b = self.snap()
        self.opts().warnings()
        i, ok = self.install(greeter=False)
        self.assertEqual((ok, i.failed), (True, []))
        with open(f"{self.p.xdg}/kitty/kitty.conf", "rb") as h:
            self.assertIn(b"tama\xf1o", h.read())
        self.restore()
        self.assertEqual(b, self.snap())

    def test_la_orden_no_carga_modulos_de_la_carpeta_actual(self):
        self.install(greeter=False)
        put(f"{self.tmp}/raro/json.py", "raise SystemExit(9)\n")
        r = subprocess.run([f"{self.p.bin}/mosaiku", "version"], cwd=f"{self.tmp}/raro", capture_output=True, text=True, env={**os.environ, "HOME": self.tmp})
        self.assertEqual((r.returncode, r.stdout.strip()), (0, actions.version()))

    def test_conservar_la_mia(self):
        b = snapshot(self.p.hypr)
        i, ok = self.install(hypr="keep", terminal=False, greeter=False, extras=set())
        self.assertTrue(ok)
        self.assertEqual(b, snapshot(self.p.hypr))
        self.assertEqual(open(f"{self.p.xdg}/kitty/kitty.conf").read(), "font_size 11\n")
        self.assertTrue(any("mosaiku start" in t for t in i.todo))

    def test_hypr_es_un_enlace(self):
        shutil.move(self.p.hypr, f"{self.tmp}/dot")
        os.symlink("../dot", self.p.hypr)
        b = self.snap()
        self.install()
        self.assertFalse(os.path.islink(self.p.hypr))
        self.restore()
        self.assertEqual(b, self.snap())

    def test_equipo_limpio(self):
        shutil.rmtree(self.p.xdg)
        os.remove(self.p.sys(greeter.CONF))
        b = self.snap()
        i, ok = self.install()
        self.assertTrue(ok, i.failed)
        self.assertIn("agreety", open(self.p.sys(greeter.SESSION)).read())
        self.restore(forget=True)
        after = self.snap()
        after.pop(".config", None)
        self.assertEqual(b, after)
        self.assertFalse(os.path.exists(self.p.data))

    def test_un_opcional_que_falla_no_para(self):
        i = actions.Install(self.opts(greeter=False), say=self.said.append, sudo=fake_root, run=lambda c: True, skip_packages=True)
        i.do_walls = lambda: (_ for _ in ()).throw(actions.Failed("sin red"))
        self.assertTrue(i.go())
        self.assertEqual([f[1] for f in i.failed], [False])

    def test_un_esencial_que_falla_para(self):
        i = actions.Install(self.opts(), say=self.said.append, sudo=fake_root, run=lambda c: True, skip_packages=True)
        i.do_colors = lambda: (_ for _ in ()).throw(actions.Failed("x"))
        self.assertFalse(i.go())
        self.assertFalse(os.path.exists(self.p.sys(greeter.SESSION)))


class Plan(Base):
    def test_nada_se_escribe_al_planear(self):
        b = snapshot(self.tmp)
        o = self.opts()
        o.files(), o.warnings(), o.missing(), o.steps(), system.checks(self.p)
        self.assertEqual(b, snapshot(self.tmp))

    def test_lo_de_aur_va_con_paru_y_si_falta_se_trae(self):
        o = Options(self.p, have={"git", "base-devel"}, repo=set(), paru=False)
        o.extras, o.apps = set(), {"strata", "zen"}
        o.have |= {n for n, a in o.wanted() if not a}
        ran, keep = [], system.packages
        system.packages = lambda: o.have
        try:
            i = actions.Install(o, say=self.said.append, run=lambda c: ran.append(c) or True)
            i.do_packages()
        finally:
            system.packages = keep
        self.assertEqual([c[:2] for c in ran], [["git", "clone"], ["sh", "-c"], ["paru", "-S"], ["paru", "-S"]])
        self.assertIn("paru-bin.git", ran[0][-2])
        self.assertEqual([c[-1] for c in ran[2:]], ["strata-bin", "zen-browser-bin"])
        o.paru = True
        self.assertNotIn(("base-devel", False), Options(self.p, have=set(), repo=set(), paru=True).wanted())

    def test_apps_por_defecto_y_vuelta(self):
        put(f"{self.tmp}/.zshrc", "alias x=y\n", 0o600)
        put(f"{self.p.xdg}/mimeapps.list", "[Default Applications]\ntext/html=firefox.desktop\n")
        put(self.p.sys("/etc/passwd"), f"{getpass.getuser()}:x:1000:1000::/x:/bin/bash\n")
        ROOT.clear()
        before = self.snap()
        self.assertIn(("create", f"{self.p.bin}/{apps.BROWSER_OPEN}"), apps.files(self.p, {"zen"}))
        i, ok = self.install()
        self.assertTrue(ok, self.said)
        with open(f"{self.p.xdg}/mimeapps.list") as f:
            m = f.read()
        self.assertIn("text/html=zen.desktop;firefox.desktop;", m)
        self.assertIn("inode/directory=io.github.lgse.Strata.desktop;", m)
        with open(f"{self.tmp}/.zshrc") as f:
            z = f.read()
        self.assertTrue(z.startswith("alias x=y\n") and "mosaiku.zsh" in z)
        self.assertEqual(settings.load(self.p)["apps"], {"terminal": "kitty.desktop", "files": "io.github.lgse.Strata.desktop", "browser": "zen.desktop", "editor": "mosaiku-nvim.desktop"})
        self.assertTrue(os.path.exists(f"{self.p.xdg}/nvim/colors/mosaiku.lua") and os.path.exists(f"{self.p.xdg}/strata/themes/mosaiku.toml"))
        w = f"{self.p.bin}/{apps.BROWSER_OPEN}"
        self.assertTrue(os.access(w, os.X_OK))
        with open(w) as f:
            self.assertIn("setsid", f.read())   # Zen en primer plano no debe hacer esperar a gh/xdg-open
        r = self.restore()
        self.assertEqual(r.failed, [])
        self.assertEqual(self.snap(), before)
        self.assertEqual([c[2] for c in ROOT if c[0] == "usermod"], ["/usr/bin/zsh", "/bin/bash"])

    def test_el_cargador_de_zen_va_y_vuelve(self):
        top = self.p.sys("/opt/zen-browser-bin")
        self.assertEqual(apps.zen_loader(self.p), [])
        put(f"{top}/application.ini", "[App]\nName=Zen\n")
        put(f"{top}/defaults/pref/channel-prefs.js", "")
        put(f"{top}/distribution/policies.json", '{"policies": {"DisableAppUpdate": true}}')
        before = self.snap()
        self.assertTrue(Options(self.p).sudo())
        i, ok = self.install()
        self.assertTrue(ok, self.said)
        self.assertIn("mosaiku.js", theme.read(f"{top}/{apps.ZEN_PREFS}"))
        self.assertTrue(os.path.exists(f"{top}/mosaiku.js"))
        self.assertEqual(apps.zen_system(self.p), [])
        with open(self.p.sys(apps.ZEN_POLICIES)) as f:
            pol = json.load(f)["policies"]
        self.assertEqual((pol["DisableAppUpdate"], pol["OverrideFirstRunPage"], pol["ExtensionSettings"][apps.BITWARDEN]["default_area"]), (True, "", "navbar"))
        self.assertEqual(self.restore().failed, [])
        self.assertEqual(self.snap(), before)
        put(f"{top}/defaults/pref/config-prefs.js", 'pref("general.config.filename", "config.js");')
        self.assertEqual(apps.zen_loader(self.p), [])       # ya tiene otro: se queda

    def test_las_politicas_de_zen_respetan_lo_que_hay(self):
        top, etc = "/opt/zen-browser-bin", self.p.sys(apps.ZEN_POLICIES)
        mine = {"x": 1, "policies": {"OverrideFirstRunPage": "https://a", "ExtensionSettings": {"*": {"a": 1}, apps.BITWARDEN: {"installation_mode": "blocked"}}}}
        put(etc, json.dumps(mine))
        new = json.loads(apps.zen_policies(self.p, top)[0][1])
        self.assertEqual(new, {"x": 1, "policies": {**mine["policies"], "OverridePostUpdatePage": ""}})
        for bad in ("{roto", "[]", '{"policies": 3}', '{"policies": {"ExtensionSettings": []}}'):
            put(etc, bad)
            self.assertEqual(apps.zen_policies(self.p, top), [], bad)

    def test_si_sudo_falla_al_volver_se_dice_y_se_puede_repetir(self):
        self.install(apps=set())
        os.makedirs(self.p.sys(theme.GREETER), exist_ok=True)

        def no(cmd, data=None):
            if cmd[:2] == ["rm", "-rf"]:
                raise subprocess.CalledProcessError(1, cmd)
            fake_root(cmd, data)
        r = actions.restore(self.p, say=self.said.append, sudo=no, run=lambda c: True)
        self.assertTrue(r.failed)
        self.assertTrue(os.path.isdir(self.p.app))
        self.assertEqual(self.restore().failed, [])
        self.assertFalse(os.path.exists(self.p.app))

    def test_sin_apps_no_toca_nada_de_ellas(self):
        i, ok = self.install(apps=set())
        self.assertTrue(ok)
        self.assertEqual(settings.load(self.p)["apps"]["terminal"], "kitty")       # la que ya usaba en su Hyprland
        for x in (f"{self.tmp}/.zshrc", f"{self.p.xdg}/mimeapps.list", f"{self.p.xdg}/nvim", f"{self.p.xdg}/strata"):
            self.assertFalse(os.path.lexists(x), x)

    def test_una_lista_de_paquetes_vieja(self):
        o = Options(self.p, have=set(), repo=set(), paru=True)
        o.extras, o.apps = set(), set()
        for yes in (False, True):
            ran = []
            i = actions.Install(o, say=self.said.append, ask=lambda q: yes, run=lambda c: ran.append(c) or c[2] == "-Syu" or len(ran) > 2)
            with mock.patch.object(system, "packages", lambda: {n for n, _ in o.wanted()} | {"pipewire-jack"}):
                if yes:
                    i.do_packages()
                else:
                    self.assertRaisesRegex(actions.Failed, "-Syu", i.do_packages)
            self.assertEqual([c[2] for c in ran if c[1] == "pacman"], ["-S", "-Syu", "-S"] if yes else ["-S"])
            o.have = set()

    def test_la_lista_de_paquetes_traidos_se_acumula(self):
        for n in ("hyprland", "quickshell"):
            o = Options(self.p, have=set(), repo=set(), paru=True)
            o.have = {x for x, _ in o.wanted()} - {n}
            with mock.patch.object(system, "packages", lambda: o.have | {n}):
                actions.Install(o, say=self.said.append, run=lambda c: True).do_packages()
        self.assertEqual(actions.brought(self.p), ["hyprland", "quickshell"])

    def test_jack_no_le_cambia_el_suyo_a_nadie(self):
        self.assertIn(("pipewire-jack", False), Options(self.p, have=set(), repo=set(), paru=True).wanted())
        self.assertNotIn(("pipewire-jack", False), Options(self.p, have={"jack2"}, repo=set(), paru=True).wanted())

    def test_la_red_solo_se_enciende_si_no_la_lleva_otro(self):
        for other in ("", "iwd"):
            did = []
            i = actions.Install(self.opts(greeter=False, extras=set()), say=self.said.append, sudo=fake_root, run=lambda c: did.append(c) or True, skip_packages=True)
            with mock.patch.object(system, "network", lambda p: other):
                self.assertTrue(i.go(), i.failed)
            self.assertEqual(["sudo", "systemctl", "enable", "--now", "NetworkManager.service"] in did, not other)
            self.assertEqual(any("iwd" in t for t in i.todo), bool(other))

    def test_zen_nace_al_instalar(self):
        ini = f"{self.p.xdg}/zen/profiles.ini"
        ran = []

        def zen(cmd):
            ran.append(cmd)
            put(ini, "[Profile0]\nPath=a\nDefault=1\n")
            os.makedirs(f"{self.p.xdg}/zen/a")
        self.assertFalse(apps.zen_birth(self.p, lambda c: False))
        self.assertTrue(apps.zen_birth(self.p, zen))
        self.assertTrue(apps.zen_birth(self.p, zen))
        self.assertEqual(len(ran), 1)       # con perfil no se vuelve a abrir

    def test_paquetes_que_no_existen(self):
        i = actions.Install(Options(self.p, have=set(), repo={"hyprland"}, paru=True), say=self.said.append)
        with self.assertRaises(actions.Failed):
            i.do_packages()

    def test_solo_se_apuntan_los_paquetes_que_trajo(self):
        o = Options(self.p, have=set(), repo=set(), paru=True)
        o.extras = set()
        want = [n for n, _ in o.wanted()]
        o.have = set(want[1:])
        i = actions.Install(o, say=self.said.append, run=lambda c: True)
        keep, system.packages = system.packages, lambda: set(want)
        try:
            i.do_packages()
        finally:
            system.packages = keep
        self.assertEqual(actions.brought(self.p), [want[0]])

    def test_actualizar_no_enciende_lo_que_no_se_eligio(self):
        """tener los paquetes no es haber elegido el extra"""
        got = []

        class Fake:
            failed, todo, edited, j = [], [], [], None

            def __init__(s, o, **kw):
                got.append(o.extras)

            def go(s, step):
                return True
        os.makedirs(self.p.app)
        put(f"{self.p.app}/VERSION", "1")
        every = {x for pk, aur, _ in EXTRAS.values() for x in pk + aur}
        with mock.patch.object(system, "packages", lambda: every), mock.patch.object(system, "repo_packages", set), mock.patch.object(actions, "Install", Fake), \
                mock.patch.object(system, "online", lambda: False), contextlib.redirect_stdout(io.StringIO()):
            cli.install(self.p, ["--yes", "--skip-packages"], True)
            put(self.p.sys("/etc/modules-load.d/mosaiku-camera.conf"))
            settings.update(self.p, **{"noise.on": True})
            cli.install(self.p, ["--yes", "--skip-packages"], True)
        self.assertEqual(got, [{"text", "rec", "light", "music"}, set(EXTRAS)])

    def test_lee_cualquier_config_de_greetd(self):
        put(self.p.sys(greeter.CONF), "[default_session]\ncommand = 'tuigreet --cmd \"uwsm start\"'\nuser = 'greeter'\n[initial_session]\ncommand = \"x\"\n")
        self.assertEqual(greeter.current(self.p), ('tuigreet --cmd "uwsm start"', "greeter"))
        put(self.p.sys(greeter.CONF), "roto = [")
        self.assertEqual(greeter.current(self.p), ("", "greeter"))

    def test_la_salida_de_texto_deja_entrar(self):
        """el $SHELL del usuario de greetd es nologin: con él, agreety echaría a quien acaba de entrar"""
        d = f"{self.tmp}/b"
        put(f"{d}/agreety", '#!/bin/sh\necho "$@"\n', 0o755)
        put(f"{d}/ses", greeter.script(""))
        r = subprocess.run(["/bin/sh", f"{d}/ses"], env={"PATH": f"{d}:/usr/bin", "SHELL": "/usr/bin/nologin"}, capture_output=True, text=True, timeout=10)
        self.assertEqual(r.stdout.strip(), "--cmd /bin/sh")

    def test_la_anterior_arranca_aunque_lleve_comillas(self):
        d = f"{self.tmp}/b"
        put(f"{d}/tui", f'#!/bin/sh\nprintf "%s|" "$@" > {d}/log\n', 0o755)
        put(f"{d}/ses", greeter.script("tui --greeting 'Hola, tú' --cmd \"uwsm start\""))
        subprocess.run(["/bin/sh", f"{d}/ses"], env={"PATH": f"{d}:/usr/bin"}, capture_output=True, timeout=10)
        self.assertEqual(open(f"{d}/log").read(), "--greeting|Hola, tú|--cmd|uwsm start|")

    def test_apagar_el_ruido_no_apaga_lo_que_ya_estaba(self):
        """filter-chain ya lo usaba la persona: al restaurar tiene que quedar encendido"""
        put(f"{self.tmp}/on", "1")
        put(f"{self.tmp}/b/systemctl", f'#!/bin/sh\ncase "$*" in *is-enabled*) [ -f {self.tmp}/on ];; *disable*) rm -f {self.tmp}/on;; *enable*) echo 1 > {self.tmp}/on;; esac\n', 0o755)
        with mock.patch.dict(os.environ, PATH=f"{self.tmp}/b:{os.environ['PATH']}"), mock.patch.object(tools, "noise_ready", lambda: True):
            for what in ("on", "off"):
                tools.noise(self.p, what)
            actions.restore(self.p, say=self.said.append, sudo=fake_root)
        self.assertTrue(os.path.exists(f"{self.tmp}/on"))

    def test_letra_con_titulo_larguisimo(self):
        with mock.patch.object(tools, "fetch", lambda u: []), contextlib.redirect_stdout(io.StringIO()) as o:
            self.assertEqual(tools.lyrics(self.p, "\u5b87" * 50, "\u591a" * 70), 0)
        self.assertEqual(o.getvalue().strip(), "[]")

    def test_guion_de_acceso_aguanta_ordenes_raras(self):
        for cmd in ("agreety --cmd /bin/sh", 'tuigreet --cmd "uwsm start hyprland"', "a 'b' c", ""):
            s = greeter.script(cmd)
            self.assertEqual(subprocess.run(["sh", "-n"], input=s, text=True).returncode, 0, cmd)

    def test_guion_de_acceso_cuenta_los_fallos(self):
        """con un Hyprland de mentira: sin señal o con tres caídas arranca la pantalla anterior; si se vio, no"""
        d = self.p.home + "/acceso"
        put(f"{d}/share/greeter/shell.qml")
        os.makedirs(f"{d}/run")
        put(f"{d}/bin/quickshell", "#!/bin/sh\n", 0o755)
        keep = greeter.SHARE, greeter.GREETER
        greeter.SHARE, greeter.GREETER = f"{d}/share", d
        try:
            put(f"{d}/ses", greeter.script(f"echo antes >> {d}/log"))
        finally:
            greeter.SHARE, greeter.GREETER = keep

        def go(hypr, fails):
            put(f"{d}/bin/Hyprland", f"#!/bin/sh\ncd {d}/run\n{hypr}\n", 0o755)
            put(f"{d}/run/fails", str(fails))
            put(f"{d}/log", "")
            subprocess.run(["sh", f"{d}/ses"], env={"PATH": f"{d}/bin:/usr/bin"}, timeout=10)
            return open(f"{d}/log").read().strip(), open(f"{d}/run/fails").read().strip()
        self.assertEqual(go("touch ok; echo 0 > fails", 1), ("", "0"))
        self.assertEqual(go("exit 1", 0), ("antes", "1"))
        self.assertEqual(go("touch ok bad; echo 0 > fails", 0), ("antes", "1"))
        put(f"{d}/run/ok")      # una señal vieja (un apagón) no cuenta como vista
        self.assertEqual(go("exit 1", 1), ("antes", "2"))
        self.assertEqual(go("touch ok", 2), ("antes", "2"))

    def test_arranque_con_la_sesion_bloqueada(self):
        import tomllib
        c = tomllib.loads(greeter.config("greeter", "ana"))
        self.assertEqual(c["initial_session"], {"command": greeter.BOOT, "user": "ana"})
        self.assertEqual(c["default_session"]["command"], greeter.SESSION)
        self.assertNotIn("initial_session", tomllib.loads(greeter.config("greeter")))
        # el guion: sin Mosaiku o con un Hyprland que no sabe nacer cerrado, no abre nada
        h = self.p.home + "/ana"
        put(f"{h}/ses", greeter.BOOT_SCRIPT)
        for f in ("Hyprland", "quickshell", "start-hyprland"):
            put(f"{h}/bin/{f}", '#!/bin/sh\n[ "$1" = --help ] && echo "  --locked-cmd [COMMAND]" || printf "%s|" "$@"\n', 0o755)
        run = lambda: subprocess.run(["sh", f"{h}/ses"], env={"PATH": f"{h}/bin:/usr/bin", "HOME": h}, capture_output=True, text=True)
        self.assertEqual((run().returncode, run().stdout), (1, ""))
        put(f"{h}/.local/bin/mosaiku", "#!/bin/sh\n", 0o755)
        put(f"{h}/.local/share/mosaiku/app/shell/lock.qml")
        put(f"{h}/.config/hypr/hyprland.lua", 'try(home .. "/.local/state/mosaiku/hypr.lua")')
        self.assertEqual(run().stdout, f"--|--locked-cmd|'{h}/.local/bin/mosaiku' lock boot|")
        put(f"{h}/bin/Hyprland", "#!/bin/sh\n", 0o755)
        self.assertEqual((run().returncode, run().stdout), (1, ""))

    def test_encender_y_apagar_el_arranque_directo(self):
        self.install()
        conf = self.p.sys(greeter.CONF)
        self.assertNotIn("initial_session", open(conf).read())
        with mock.patch.object(journal.Journal.__init__, "__defaults__", ("install", fake_root)), contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(cli.greeter_cmd(self.p, ["direct", "on"]), 0)
            self.assertIn("initial_session", open(conf).read())
            self.assertTrue(settings.load(self.p)["lock"]["boot"])
            self.assertEqual(cli.greeter_cmd(self.p, ["direct", "off"]), 0)
        self.assertNotIn("initial_session", open(conf).read())
        self.assertIn(greeter.SESSION, open(conf).read())
        settings.update(self.p, lock__boot=True)
        self.install()      # al actualizar se conserva
        self.assertIn("initial_session", open(conf).read())
        actions.restore(self.p, say=self.said.append, sudo=fake_root, run=lambda c: True)
        self.assertIn("noctalia-greeter-session", open(conf).read())
        self.assertFalse(os.path.exists(self.p.sys(greeter.BOOT)))

    def test_monitores_del_acceso(self):
        s = {"monitors": {"DP-4": {"mode": "3840x2160@143.99", "position": "0x0", "scale": 1, "vrr": "on", "hdr": True}, "DP-1": {"enabled": False}, "x y": {}}}
        self.assertEqual(theme.monitors(s), "DP-4 3840x2160@143.99 0x0 1 0 1 10\n")

    def test_bluetooth_se_enciende_solo_si_llega_con_mosaiku(self):
        self.assertIn("bluetooth", [x[0] for x in self.opts().steps()])
        o = self.opts(have={"bluez"})
        o.have = {"bluez"}
        self.assertNotIn("bluetooth", [x[0] for x in o.steps()])
        did, root = [], []
        i = actions.Install(self.opts(greeter=False, extras=set()), say=self.said.append, sudo=fake_root, run=lambda c: did.append(c) or True, skip_packages=True)
        self.assertTrue(i.go(), i.failed)
        self.assertIn(["sudo", "systemctl", "enable", "--now", "bluetooth.service"], did)
        actions.restore(self.p, say=self.said.append, sudo=lambda c, d=None: root.append(c), run=lambda c: True)
        self.assertIn(["systemctl", "disable", "--now", "bluetooth.service"], root)

    def test_blueman_aporta_el_agente(self):
        self.assertIn(("blueman", False), self.opts().wanted())
        ran = []
        with mock.patch.object(shellctl, "spawn", ran.append), mock.patch.object(shellctl.shutil, "which", lambda n: "/usr/bin/blueman-applet"):
            with mock.patch.object(shellctl, "procs", lambda n: [(1, [])]):
                shellctl.agent()
            self.assertEqual(ran, [])
            with mock.patch.object(shellctl, "procs", lambda n: []):
                shellctl.agent()
            self.assertEqual(ran, [["blueman-applet"]])
        with mock.patch.object(shellctl, "spawn", ran.append), mock.patch.object(shellctl.shutil, "which", lambda n: None), mock.patch.object(shellctl, "procs", lambda n: []):
            shellctl.agent()
        self.assertEqual(ran, [["blueman-applet"]])

    def test_tmux_respeta_lo_que_habia(self):
        for name in (".tmux.conf", ".config/tmux/tmux.conf"):
            with self.subTest(name):
                f = f"{self.tmp}/{name}"
                put(f, "set -g mouse off\n")
                self.install(greeter=False, extras=set(), apps={"tmux"})
                t = open(f).read()
                self.assertLess(t.index("config/tmux/tmux.conf"), t.index("mouse off"))        # lo suyo, después: manda
                self.install(greeter=False, extras=set(), apps={"tmux"})
                self.assertEqual(open(f).read(), t)
                self.restore()
                self.assertEqual(open(f).read(), "set -g mouse off\n")
                os.remove(f)

    def test_abrir_tmux(self):
        ran = []
        with mock.patch.object(tools, "launch", ran.append), mock.patch.object(tools, "app", lambda p, k: "foot"):
            for there in ({"tmux", "kitty"}, {"tmux"}, set()):
                with mock.patch.object(tools, "have", lambda *n: set(n) <= there):
                    tools.open_(self.p, "tmux")
        do = "-e sh -c 'tmux attach || tmux new -s Work'"
        self.assertEqual(ran, [f"kitty {do}", f"foot {do}", "foot"])       # en kitty; sin tmux, la terminal de siempre

    def test_fondos_de_un_repositorio(self):
        src = self.tmp + "/origen"
        big = "x" * 30000
        for f in ("backgrounds/1-uno.jpg", "backgrounds/2-dos.png", "backgrounds/intros/1-uno.mp4", "backgrounds/preview.png", "otra/no.jpg"):
            put(f"{src}/{f}", big)
        put(f"{src}/backgrounds/icono.png", "x")
        put(f"{src}/backgrounds/instala.sh", "touch /tmp/no")
        os.symlink("/etc/passwd", f"{src}/backgrounds/3-tres.jpg")
        g = lambda *a: subprocess.run(["git", "-c", "user.name=x", "-c", "user.email=x@x", "-C", src, *a], check=True, capture_output=True)
        g("init", "-q"), g("add", "-A"), g("commit", "-qm", "x")
        put(f"{self.tmp}/gitconfig", f'[url "file://{src}"]\n\tinsteadOf = https://github.com/a/fondos\n')

        def go(url):
            with contextlib.redirect_stdout(io.StringIO()) as o:
                r = tools.add_walls(self.p, url)
            return r, json.loads(o.getvalue())
        with mock.patch.object(tools, "out", lambda *a, **k: self.tmp + "/Fotos\n"), mock.patch.dict(os.environ, {"GIT_CONFIG_GLOBAL": self.tmp + "/gitconfig"}):
            r, j = go("https://github.com/a/fondos.git")
            for bad in ("https://malo.example/a/b", "file:///etc", "--upload-pack=x", "https://github.com/a/b/../c", ""):
                self.assertEqual(go(bad)[0], 1, bad)
        self.assertEqual((r, j["ok"], j["intros"]), (0, 2, 1))
        got = sorted(os.path.relpath(os.path.join(d, f), self.tmp + "/Fotos") for d, _, fs in os.walk(self.tmp + "/Fotos") for f in fs)
        self.assertEqual(got, ["fondos/1-uno.jpg", "fondos/2-dos.png", "fondos/intros/1-uno.mp4"])       # ni guiones, ni enlaces, ni capturas
        self.assertEqual(theme.intro(self.tmp + "/Fotos/fondos/1-uno.jpg"), self.tmp + "/Fotos/fondos/intros/1-uno.mp4")
        self.assertEqual(theme.intro(self.tmp + "/Fotos/fondos/2-dos.png"), "")
        # se añadió después de elegir el fondo: se sabe al entrar
        put(f"{self.p.state}/wall.json", json.dumps({"source": self.tmp + "/Fotos/fondos/1-uno.jpg", "image": "/x.jpg"}))
        theme.sync_intro(self.p)
        self.assertTrue(json.load(open(f"{self.p.state}/wall.json"))["intro"].endswith("intros/1-uno.mp4"))

    def test_fondos_hechos_aqui(self):
        from mosaiku import theme, tools
        ok = {"style": "dunas", "pal": "violeta", "seed": 9068, "size": 0, "light": False, "live": True, "colors": ["#15132b"] * 6, "w": 64, "h": 36}
        shot = self.tmp + "/mosaiku-made.bmp"

        def go(r):
            put(shot, "P3 2 1 255 0 0 0 255 255 255")
            with contextlib.redirect_stdout(io.StringIO()) as o:
                code = tools.keep_wall(self.p, shot, r if isinstance(r, str) else json.dumps(r))
            return code, json.loads(o.getvalue())
        for bad in ("{", {}, {**ok, "style": "../x"}, {**ok, "pal": "a/b"}, {**ok, "colors": ["red"] * 6}, {**ok, "seed": -1}):
            self.assertEqual(go(bad)[0], 1, bad)
        self.assertFalse(os.path.exists(self.p.walls + "/creados"))
        if not shutil.which("magick"):
            return
        code, j = go(ok)
        self.assertEqual((code, os.path.basename(j["path"])), (0, "dunas-violeta-9068-0-oscuro.jpg"))
        self.assertFalse(os.path.exists(shot))
        self.assertTrue(json.load(open(theme.intro(j["path"])))["live"])
        # de qué material es: por su dibujo, digan lo que digan; una escena, por el que había
        self.assertEqual(json.load(open(theme.intro(j["path"])))["material"], "flat")
        self.assertEqual(json.load(open(theme.intro(go({**ok, "style": "losas", "material": "brutal"})[1]["path"])))["material"], "relief")
        put(self.p.walls + "/creados/escenas/faro_ab12.qsb", "x")
        self.assertEqual(json.load(open(theme.intro(go({**ok, "style": "faro_ab12", "material": "brutal"})[1]["path"])))["material"], "brutal")
        self.assertEqual(go({**ok, "style": "faro_ab12", "material": "otro"})[0], 1)
        self.assertNotEqual(go({**ok, "pal": "tema"})[1], go({**ok, "pal": "tema", "colors": ["#000000"] * 6})[1])
        other = self.tmp + "/mia.jpg"
        put(other, "x")
        self.assertEqual((tools.drop_wall(self.p, other), os.path.exists(other)), (1, True))        # los de la persona no se tocan
        self.assertEqual(tools.drop_wall(self.p, j["path"]), 0)
        self.assertEqual((os.path.exists(j["path"]), theme.intro(j["path"])), (False, ""))

    def test_escenas_de_una_ia(self):
        from mosaiku import scenes
        from mosaiku.paths import REPO
        ok = "vec3 scene(vec2 p){float v=0.;for(int i=0;i<9;i++){v+=sin(p.x+L);}return C[1]*v;}"
        scenes.check(ok)
        self.assertEqual(scenes.clean("Aquí va:\n```glsl\n" + ok + " // fin\n```\nListo"), ok + "\n")
        for n in scenes.OURS:       # las nuestras cumplen las mismas reglas y están compiladas
            with open(f"{REPO}/shell/desk/scenes/{n}.glsl") as f:
                scenes.check(scenes.clean(f.read()))
            self.assertGreater(os.path.getsize(f"{REPO}/shell/desk/scenes/{n}.qsb"), 2000)
        for bad in ("", "vec3 otra(vec2 p){return C[0];}", "#extension x\n" + ok, ok.replace("v+=", "while(true)v+="), ok.replace("i<9", "i<int(p.x)"), ok.replace("i<9", "i<9000"),
                    ok.replace("C[1]", "texture(a,p).rgb"), "uniform float q;" + ok,
                    "float s_a(vec2 p){float v=0.;for(int i=0;i<40;i++){v+=1.;}return v;}vec3 scene(vec2 p){for(int i=0;i<40;i++)p+=s_a(p);return C[0];}"):
            with self.assertRaises(scenes.Bad, msg=bad):
                scenes.check(bad)
        # dos bucles seguidos y sin llaves se suman, no se multiplican
        self.assertEqual(scenes.turns("vec3 scene(vec2 p){for(int i=0;i<9;i++)p+=1.;for(int j=0;j<9;j++)p+=1.;return C[0];}"), 18)

        # una IA de mentira: la primera vez contesta algo que no vale
        ai, mark = self.tmp + "/ia", self.tmp + "/marca"
        put(ai, f"#!/bin/sh\ncat >> {self.tmp}/pedido\n[ -e {self.tmp}/ya ] && echo '{ok}' || echo 'no sé'\ntouch {self.tmp}/ya\n")
        os.chmod(ai, 0o755)

        def go(*a):
            with contextlib.redirect_stdout(io.StringIO()) as o:
                code = scenes.new(self.p, *a)
            return code, json.loads(o.getvalue().strip().split("\n")[-1])
        self.assertIn("error", go("un bosque")[1])      # sin programa elegido
        settings.update(self.p, wall_ai=ai)
        with mock.patch.object(scenes, "qsb", lambda: "qsb"), mock.patch.object(scenes, "compile_", lambda c, out: put(out, c)), mock.patch.object(scenes, "probe", lambda out: None):
            code, j = go(f"Un ñandú; $(touch {mark})")
            self.assertEqual(code, 0)
            self.assertRegex(j["done"], r"^un_nandu_touch_[a-z0-9_]*_[0-9a-f]{4}$")
            self.assertFalse(os.path.exists(mark))      # lo que se escribe es texto, nunca una orden
            with open(self.tmp + "/pedido") as f:
                self.assertIn("Tiene este fallo", f.read())
            self.assertEqual([e["id"] for e in scenes.mine(self.p)], [j["done"]])
            self.assertEqual(go("más niebla", "../../x")[0], 1)
            settings.update(self.p, wall_ai=self.tmp + "/no-existe")
            self.assertEqual(go("otro")[0], 1)
        self.assertEqual(scenes.drop(self.p, "../x"), 1)
        scenes.drop(self.p, j["done"])
        self.assertEqual(scenes.mine(self.p), [])

    def test_wallhaven(self):
        from mosaiku import wallhaven as w
        self.assertEqual([w.ratio(*x) for x in ((3840, 2160), (3440, 1440), (1440, 2560), (2880, 1920), (1000, 100))], ["16x9", "21x9", "9x16", "3x2", ""])
        u = w.query("bosque & mar", 2, 3840, 2160)
        for x in ("purity=100", "atleast=3840x2160", "ratios=16x9", "page=2", "q=bosque+%26+mar"):
            self.assertIn(x, u)
        self.assertNotIn("q=", w.query("", 1, 10, 10).replace("page=", ""))
        with contextlib.redirect_stdout(io.StringIO()) as o, mock.patch.object(w, "save") as sv:
            for id_, url in (("abc", "https://malo.example/full/a.jpg"), ("../x", "https://w.wallhaven.cc/a.jpg"), ("abc", "file:///etc/passwd"), ("abc", "https://w.wallhaven.cc/a.sh")):
                self.assertEqual(w.get(self.p, id_, url), 1)
        sv.assert_not_called()
        self.assertEqual(o.getvalue().count("error"), 4)

    def test_wallhaven_no_espera_a_un_dns_que_calla(self):
        import threading
        import time
        from mosaiku import wallhaven as w
        n, stop = [], threading.Event()

        def ask(host, port, *a):
            n.append(host)
            if len(n) == 1:
                stop.wait(5)        # la primera consulta se pierde
            return [(2, 1, 6, "", ("192.0.2.1", port))]
        t = time.time()
        self.assertEqual(w.address("x", patience=.05, ask=ask), [("192.0.2.1", 443)])
        self.assertLess(time.time() - t, 2)
        stop.set()

        def no(*a):
            raise OSError("sin red")
        with self.assertRaises(OSError):
            w.address("x", ask=no)

    def test_wallhaven_dice_la_lista_antes_que_las_miniaturas(self):
        from mosaiku import wallhaven as w
        row = lambda i: {"id": i, "path": f"https://w.wallhaven.cc/{i}.jpg", "thumbs": {"large": f"https://th.wallhaven.cc/{i}.jpg"}, "resolution": "3840x2160", "file_size": 9}

        def save(url, path, web=None):
            if "/b" in url:
                raise OSError
            put(path)
        with mock.patch.object(w, "fetch", lambda u: {"data": [row("a"), row("b")], "meta": {"last_page": 3}}), mock.patch.object(w, "save", save), \
                mock.patch.object(w, "Web", lambda h: h), mock.patch.object(w, "screen", lambda n: (3840, 2160)):
            def go():
                with contextlib.redirect_stdout(io.StringIO()) as o:
                    self.assertEqual(w.search(self.p), 0)
                return [json.loads(x) for x in o.getvalue().splitlines()]
            r = go()
            self.assertEqual([x["got"] for x in r[0]["list"]], [False, False])
            self.assertEqual(sorted(map(str, r[1:])), ["{'got': 'a'}", "{'lost': 'b'}"])
            self.assertEqual([x["got"] for x in go()[0]["list"]], [True, False])


if __name__ == "__main__":
    unittest.main()
