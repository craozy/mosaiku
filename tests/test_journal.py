import json
import os
import random
import shutil
import sys
import tempfile
import time
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mosaiku import journal  # noqa: E402
from mosaiku.journal import Journal, restore, tidy # noqa: E402
from mosaiku.paths import Paths  # noqa: E402
from util import put, snapshot  # noqa: E402

SKIP = (".local/share/mosaiku",)


class Base(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        self.p = Paths(home=self.tmp, root=self.tmp + "/sys")
        self.h = self.tmp
        os.makedirs(f"{self.h}/.local/share")
        put(f"{self.h}/.config/kitty/kitty.conf", "font 12\n", 0o640)
        put(f"{self.h}/.config/hypr/hyprland.lua", "original\n")
        put(f"{self.h}/.config/hypr/config/a.lua", "a\n", 0o600)
        os.symlink("a.lua", f"{self.h}/.config/hypr/config/link.lua")
        put(f"{self.h}/src/hyprland.lua", "nuevo\n")
        put(f"{self.h}/src/config/b.lua", "b\n")

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def snap(self):
        return snapshot(self.tmp, SKIP + ("src",))

    def back(self, before):
        rep = restore(self.p)
        self.assertEqual(before, self.snap())
        return rep


class Journals(Base):
    def everything(self, j):
        yield j.write(f"{self.h}/.config/kitty/kitty.conf", "otra\n")
        yield j.write(f"{self.h}/.config/nuevo/x/y.conf", "hola\n", 0o755)
        yield j.replace_tree(f"{self.h}/src", f"{self.h}/.config/hypr")
        yield j.remove(f"{self.h}/.config/kitty/kitty.conf")
        yield j.copy(f"{self.h}/src/hyprland.lua", f"{self.h}/.local/bin/cosa")

    def test_todo_vuelve(self):
        b = self.snap()
        for _ in self.everything(Journal(self.p, "install")):
            pass
        self.assertNotEqual(b, self.snap())
        self.assertEqual(open(f"{self.h}/.config/hypr/hyprland.lua").read(), "nuevo\n")
        self.assertFalse(os.path.exists(f"{self.h}/.config/hypr/config/a.lua"))
        self.back(b)

    def test_corte_tras_cada_paso(self):
        for stop in range(5):
            with self.subTest(stop=stop):
                b = self.snap()
                for i, _ in enumerate(self.everything(Journal(self.p, "install"))):
                    if i == stop:
                        break
                self.back(b)

    def test_corte_entre_anotar_y_aplicar(self):
        b = self.snap()
        j = Journal(self.p, "install")
        j.note("replaced", f"{self.h}/.config/kitty/kitty.conf")      # anotado, sin aplicar
        j.note("created", f"{self.h}/.config/fantasma")
        self.back(b)

    def test_linea_a_medias(self):
        b = self.snap()
        j = Journal(self.p, "install")
        j.write(f"{self.h}/.config/kitty/kitty.conf", "z")
        with open(j.file, "a") as f:
            f.write('{"n": 9, "act": "crea')
        self.back(b)

    def test_dos_veces_seguidas(self):
        b = self.snap()
        for _ in self.everything(Journal(self.p, "install")):
            pass
        self.back(b)
        self.back(b)

    def test_instalar_dos_veces_vuelve_al_principio(self):
        b = self.snap()
        for _ in range(2):
            for _ in self.everything(Journal(self.p, "install")):
                pass
        self.back(b)

    def test_actualizar_sin_cambios_no_guarda_copias(self):
        """la fuente, 4 MB, se guardaba dos veces en cada actualización"""
        f, b = f"{self.h}/.local/share/fonts/x.ttf", self.snap()
        root = lambda cmd, data=None: put(cmd[-1], data.decode(), 0o644)
        for _ in range(4):
            j = Journal(self.p, "install", root_run=root)
            j.write(f, "letra" * 100, 0o644)
            j.root_write("/usr/x.ttf", "letra" * 100)
        self.assertEqual([n for d, _, fs in os.walk(self.p.installs) for n in fs if "/files" in d], [])
        # con otro permiso o editado por la persona, sí
        os.chmod(f, 0o600)
        Journal(self.p, "install").write(f, "letra" * 100, 0o644)
        self.assertEqual(os.stat(f).st_mode & 0o777, 0o644)
        put(f, "mía")
        Journal(self.p, "install").write(f, "letra" * 100, 0o644)
        rep = restore(self.p, root_run=lambda cmd, data=None: os.remove(cmd[-1]) if cmd[0] == "rm" else os.rmdir(cmd[-1]))
        self.assertEqual([open(dst).read() for _, dst in rep.edited], ["mía"])
        self.assertEqual({k: v for k, v in self.snap().items() if "edited" not in k and "installs" not in k}, {k: v for k, v in b.items()})

    def test_lo_que_ya_estaba_igual_es_de_la_persona(self):
        b = self.snap()
        Journal(self.p, "install").write(f"{self.h}/.config/kitty/kitty.conf", "font 12\n")
        self.back(b)

    def test_las_copias_repetidas_comparten_sitio(self):
        f, b = f"{self.h}/.config/kitty/kitty.conf", self.snap()
        for t in ("a", "b", "a", "b", "a"):
            Journal(self.p, "install").write(f, t * 5000)
        saved = lambda: [os.path.join(d, n) for d, _, fs in os.walk(self.p.installs) for n in fs if d.endswith("/files")]
        was = {p: (open(p).read(), os.stat(p).st_mode) for p in saved()}
        self.assertEqual(tidy(self.p), 10000)
        self.assertEqual({p: (open(p).read(), os.stat(p).st_mode) for p in saved()}, was)
        self.assertEqual(len({os.stat(p).st_ino for p in saved()}), 3)
        self.assertEqual(tidy(self.p), 0)
        self.back(b)

    def test_reinstalar_tras_restaurar(self):
        b = self.snap()
        for _ in range(3):
            for _ in self.everything(Journal(self.p, "install")):
                pass
            self.back(b)

    def test_archivo_enlace_vuelve_a_ser_enlace(self):
        put(f"{self.h}/dot/k.conf", "mio\n")
        os.remove(f"{self.h}/.config/kitty/kitty.conf")
        os.symlink("../../dot/k.conf", f"{self.h}/.config/kitty/kitty.conf")
        b = self.snap()
        Journal(self.p, "install").write(f"{self.h}/.config/kitty/kitty.conf", "nuevo\n")
        self.assertEqual(open(f"{self.h}/dot/k.conf").read(), "mio\n")
        self.back(b)

    def test_carpeta_enlace(self):
        shutil.move(f"{self.h}/.config/hypr", f"{self.h}/dot-hypr")
        os.symlink("../dot-hypr", f"{self.h}/.config/hypr")
        b = self.snap()
        Journal(self.p, "install").replace_tree(f"{self.h}/src", f"{self.h}/.config/hypr")
        self.assertFalse(os.path.islink(f"{self.h}/.config/hypr"))
        self.assertEqual(open(f"{self.h}/dot-hypr/hyprland.lua").read(), "original\n")
        self.back(b)

    def test_lo_editado_a_mano_se_guarda(self):
        b = self.snap()
        j = Journal(self.p, "install")
        j.replace_tree(f"{self.h}/src", f"{self.h}/.config/hypr")
        j.write(f"{self.h}/.config/kitty/kitty.conf", "m\n")
        put(f"{self.h}/.config/hypr/config/b.lua", "editado por mi\n")
        put(f"{self.h}/.config/hypr/config/mio.lua", "nuevo mio\n")
        put(f"{self.h}/.config/kitty/kitty.conf", "tambien\n")
        rep = self.back(b)
        kept = {os.path.relpath(p, self.h): open(q).read() for p, q in rep.edited}
        self.assertEqual(kept, {".config/hypr/config/b.lua": "editado por mi\n", ".config/hypr/config/mio.lua": "nuevo mio\n",
                                ".config/kitty/kitty.conf": "tambien\n"})

    def test_lo_generado_no_cuenta_como_editado(self):
        b = self.snap()
        j = Journal(self.p, "runtime")
        for i in range(3):
            j.write(f"{self.h}/.config/kitty/mosaiku.conf", f"color {i}\n", generated=True)
        put(f"{self.h}/.config/kitty/mosaiku.conf", "otro color\n")
        self.assertEqual(self.back(b).edited, [])

    def test_runtime_se_reabre_y_no_crece(self):
        for i in range(20):
            Journal(self.p, "runtime").write(f"{self.h}/.config/kitty/mosaiku.conf", str(i), generated=True)
        self.assertEqual(len(os.listdir(self.p.installs)), 1)
        self.assertLess(len(open(Journal(self.p, "runtime").file).read().splitlines()), 4)

    def test_no_borra_carpetas_con_cosas_ajenas(self):
        j = Journal(self.p, "install")
        j.write(f"{self.h}/.config/nuevo/a", "1")
        put(f"{self.h}/.config/nuevo/ajeno", "no me borres")
        restore(self.p)
        self.assertTrue(os.path.exists(f"{self.h}/.config/nuevo/ajeno"))
        self.assertFalse(os.path.exists(f"{self.h}/.config/nuevo/a"))

    def test_raiz_y_servicios(self):
        calls = []
        put(self.p.sys("/etc/greetd/config.toml"), "viejo\n")
        b = self.snap()
        j = Journal(self.p, "install", root_run=lambda cmd, data=None: calls.append(cmd) or self.fake_root(cmd, data))
        j.root_write("/etc/greetd/config.toml", "nuevo\n", 0o644)
        j.root_write("/etc/modules-load.d/x.conf", "v4l2loopback\n", 0o644)
        self.assertEqual(open(self.p.sys("/etc/greetd/config.toml")).read(), "nuevo\n")
        j.service("filter-chain.service", True, was=False, run=lambda c: calls.append(c))
        restore(self.p, root_run=self.fake_root, run=lambda c: calls.append(c))
        self.assertEqual(b, self.snap())
        self.assertIn(["systemctl", "--user", "disable", "--now", "filter-chain.service"], calls)

    @staticmethod
    def fake_root(cmd, data=None):
        import subprocess
        subprocess.run(cmd, input=data.encode() if isinstance(data, str) else data, check=True)

    def test_raiz_enlace_dueno_y_edicion(self):
        c = self.p.sys("/etc/greetd/config.toml")
        put(self.p.sys("/etc/greetd/real.toml"), "viejo\n")
        os.symlink("real.toml", c)
        b = self.snap()
        Journal(self.p, "install", root_run=self.fake_root).root_write("/etc/greetd/config.toml", "nuevo\n")
        put(c, "retocado\n")
        rep = restore(self.p, root_run=self.fake_root)
        self.assertEqual(b, self.snap())
        self.assertEqual([open(q).read() for _, q in rep.edited], ["retocado\n"])

    def test_raiz_sin_su_carpeta(self):
        """quitar el paquete se lleva /etc/greetd: restaurar tiene que poder terminar"""
        put(self.p.sys("/etc/greetd/config.toml"), "viejo\n")
        Journal(self.p, "install", root_run=self.fake_root).root_write("/etc/greetd/config.toml", "nuevo\n")
        shutil.rmtree(self.p.sys("/etc/greetd"))
        self.assertEqual(restore(self.p, root_run=self.fake_root).failed, [])
        self.assertEqual(open(self.p.sys("/etc/greetd/config.toml")).read(), "viejo\n")

    def test_lo_editado_sobrevive_a_un_cambio_de_fondo(self):
        f = f"{self.h}/.config/kitty/kitty.conf"
        b = self.snap()
        j = Journal(self.p, "runtime")
        j.write(f, "font 12\nnuestro\n")
        put(f, "font 12\nnuestro\nmio\n")
        for i in range(2):
            Journal(self.p, "runtime").write(f, f"font 12\nmio\nnuestro {i}\n")
        rep = self.back(b)
        self.assertEqual([open(q).read() for _, q in rep.edited], ["font 12\nmio\nnuestro 1\n"])

    def test_restaurar_en_dos_intentos_no_pisa_lo_editado(self):
        """el primero falla en lo que pide contraseña; el segundo no puede tomar el original por una edición"""
        f = f"{self.h}/.config/kitty/kitty.conf"
        b = self.snap()
        j = Journal(self.p, "install", root_run=self.fake_root)
        j.write(f, "nuestro\n")
        j.root_write("/etc/x.conf", "x\n")
        put(f, "mio\n")

        def no(cmd, data=None):
            raise OSError("contraseña")
        rep = restore(self.p, root_run=no)
        self.assertEqual(len(rep.failed), 1)
        kept = rep.edited[0][1]
        rep = restore(self.p, root_run=self.fake_root)
        self.assertEqual((rep.failed, rep.edited), ([], []))
        self.assertEqual(open(kept).read(), "mio\n")
        self.assertEqual(b, self.snap())

    def test_reloj_que_se_atrasa(self):
        b, now = self.snap(), time.time_ns
        for k in range(3):
            with mock.patch.object(journal.time, "time_ns", lambda: now() - k * 7200 * 10**9):
                Journal.last = 0        # cada vez es otro proceso
                Journal(self.p, "install").write(f"{self.h}/.config/kitty/kitty.conf", f"{k}\n")
        self.back(b)

    def test_ajuste_de_gnome(self):
        put(f"{self.h}/bin/gsettings", f'#!/bin/sh\nf={self.h}/gs\n[ "$1" = get ] && exec cat $f\necho "$4" > $f\n', 0o755)
        put(f"{self.h}/gs", "'default'\n")
        with mock.patch.dict(os.environ, PATH=f"{self.h}/bin:{os.environ['PATH']}"):
            for v in ("prefer-dark", "prefer-light"):
                Journal(self.p, "runtime").gsetting("org.x", "color-scheme", v)
                self.assertEqual(open(f"{self.h}/gs").read(), v + "\n")
            restore(self.p)
        self.assertEqual(open(f"{self.h}/gs").read(), "'default'\n")

    def cut(self, n, fn):
        """Ctrl-C al llegar a la línea n del registro; False si terminó antes"""
        left = [n]

        def line(frame, what, arg):
            if what == "line":
                left[0] -= 1
                if not left[0]:
                    raise KeyboardInterrupt
            return line
        skip = ("sha", "tree_sums", "<genexpr>")
        sys.settrace(lambda f, *a: line if f.f_code.co_filename == journal.__file__ and f.f_code.co_name not in skip else None)
        try:
            fn()
            return False
        except KeyboardInterrupt:
            return True
        finally:
            sys.settrace(None)

    @mock.patch.object(journal.os, "fsync", lambda fd: None)
    def test_corte_en_cualquier_linea(self):
        b, n = self.snap(), 1
        while self.cut(n, lambda: list(self.everything(Journal(self.p, "install")))):
            self.back(b)
            shutil.rmtree(self.p.data, ignore_errors=True)
            n += 1
        self.back(b)
        self.assertGreater(n, 200)

    @mock.patch.object(journal.os, "fsync", lambda fd: None)
    def test_corte_al_restaurar_en_cualquier_linea(self):
        b, n, more = self.snap(), 1, True
        while more:
            for _ in self.everything(Journal(self.p, "install")):
                pass
            put(f"{self.h}/.config/hypr/config/b.lua", "mio\n")
            more = self.cut(n, lambda: restore(self.p))
            if more:
                self.back(b)
            self.assertEqual(b, self.snap())
            kept = [f"{d}/b.lua" for d, _, fs in os.walk(self.p.installs) if "/edited" in d and "b.lua" in fs]
            self.assertEqual([open(k).read() for k in kept], ["mio\n"], n)
            shutil.rmtree(self.p.data)
            n += 1
        self.assertGreater(n, 200)

    def test_azar(self):
        """operaciones al azar sobre pocos archivos, con registros mezclados: siempre vuelve"""
        for seed in range(40):
            with self.subTest(seed=seed):
                self.azar(random.Random(seed))

    def azar(self, r):
        b = self.snap()
        names = [f"{self.h}/.config/{d}/{n}" for d in ("kitty", "z", "z/w", "hypr/config") for n in ("a.lua", "k", "kitty.conf")]
        for k in range(8):
            j = Journal(self.p, r.choice(["install", "runtime"]))
            for _ in range(25):
                n = r.choice(names)
                r.choice([lambda: j.write(n, str(r.random()), r.choice([None, 0o600, 0o755])), lambda: j.remove(n),
                          lambda: j.copy(f"{self.h}/src/hyprland.lua", n), lambda: j.replace_tree(f"{self.h}/src", f"{self.h}/.config/hypr")])()
        self.back(b)


if __name__ == "__main__":
    unittest.main()
