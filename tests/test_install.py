import getpass
import contextlib
import io
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mosaiku import actions, cli, greeter, hypr, settings, shellctl, system, theme, tools  # noqa: E402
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
    if cmd[0] == "usermod":         # el intérprete de la cuenta de verdad no se toca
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
        r = self.restore()
        self.assertEqual(r.failed, [])
        self.assertEqual(self.snap(), before)
        self.assertEqual([c[2] for c in ROOT], ["/usr/bin/zsh", "/bin/bash"])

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


if __name__ == "__main__":
    unittest.main()
