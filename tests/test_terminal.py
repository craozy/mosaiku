"""la terminal desde Ajustes: los prompts de zsh, de verdad, y lo que se escribe para kitty"""
import json
import os
import pty
import re
import select
import shutil
import sys
import tempfile
import time
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mosaiku import journal, settings, terminal  # noqa: E402
from mosaiku.paths import REPO, Paths  # noqa: E402
from util import put  # noqa: E402


class Kitty(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.d)
        self.p = Paths(home=self.d)
        x = mock.patch.object(terminal.subprocess, "run")      # nada de avisar a la kitty de verdad
        x.start()
        self.addCleanup(x.stop)

    def test_solo_lo_que_se_toca(self):
        k = f"{self.p.xdg}/kitty"
        put(f"{k}/kitty.conf", "font_size 14\n")
        put(f"{k}/mosaiku.conf", "# x\nbackground #111111\n")
        terminal.apply(self.p, settings.load(self.p))
        self.assertEqual(open(f"{k}/mosaiku.conf").read(), "# x\nbackground #111111\n")
        settings.update(self.p, term__size=18, term__font="Adwaita Mono", term__pad=0, term__trail=0)
        for _ in range(2):
            terminal.apply(self.p, settings.load(self.p))
        self.assertEqual(open(f"{k}/mosaiku.conf").read().splitlines()[2:], ['font_family family="Adwaita Mono"', "font_size 18", "window_padding_width 0", "cursor_trail 0"])
        self.assertEqual(open(f"{k}/kitty.conf").read().count("include mosaiku.conf"), 1)
        journal.restore(self.p)
        self.assertEqual(open(f"{k}/kitty.conf").read(), "font_size 14\n")

    def test_valores_raros(self):
        t = {"font": 'x"\ninclude /etc/passwd', "size": 900, "pad": 5000, "opacity": 1, "cursor": "; rm", "trail": -1}
        self.assertEqual(terminal.kitty_lines({"term": t}), ["font_size 40", "window_padding_width 60", "background_opacity 0.3"])
        terminal.write_prompt(self.p, {"term": {"prompt": "$(rm x)"}, "light": True})
        self.assertEqual(open(terminal.prompt_file(self.p)).read(), "ruta light\n")

    def test_la_pagina_y_zsh_conocen_los_mismos(self):
        def read(f):
            with open(f"{REPO}/{f}") as h:
                return h.read()
        page = re.findall(r'\{ v: "(\w+)", t: Tr\.t\([^)]*\), s:', read("shell/settings/TerminalPage.qml"))
        self.assertEqual(tuple(page), terminal.PROMPTS)
        z, line = read("config/zsh/mosaiku.zsh"), read("shell/settings/PromptLine.qml")
        for x in terminal.PROMPTS:
            self.assertIn(f'"{x}"', line)
            self.assertRegex(z, rf"(?m)^#   {x} ")
        self.assertIn(json.loads(read("shell/defaults.json"))["term"]["prompt"], terminal.PROMPTS)


@unittest.skipUnless(shutil.which("zsh") and shutil.which("git"), "necesita zsh y git")
class Zsh(unittest.TestCase):
    WANT = {"ruta": r"~/caja on ma\$\(id\)in \?1 \$ ", "minimo": r"caja ma\$\(id\)in\* ❯ ", "lineas": r"╭─ ~/caja on ma\$\(id\)in \?1\n╰─ ❯ ",
            "bloques": r" ~/caja \ue0b0 ma\$\(id\)in \?1 \ue0b0 ", "capsulas": r"\ue0b6~/caja\ue0b4 \ue0b6ma\$\(id\)in \?1\ue0b4 ", "": r"~/caja on ma\$\(id\)in \?1 \$ "}

    def ask(self, kind):
        """abre una zsh de verdad en un repositorio con una rama de nombre malintencionado y devuelve lo que pinta"""
        d = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, d, True)
        put(f"{d}/.zshrc", f"source {REPO}/config/zsh/mosaiku.zsh\n")
        os.makedirs(f"{d}/caja")
        put(f"{d}/caja/nuevo")
        if kind:
            put(f"{d}/.local/state/mosaiku/prompt", f"{kind} dark\n")
        put(f"{d}/caja/.git/HEAD", "ref: refs/heads/ma$(id)in\n")
        for x in ("objects", "refs/heads"):
            os.makedirs(f"{d}/caja/.git/{x}")
        pid, fd = pty.fork()
        if not pid:
            os.chdir(d + "/caja")
            os.execvpe("zsh", ["zsh", "-i"], {"HOME": d, "ZDOTDIR": d, "TERM": "xterm-256color", "PATH": "/usr/bin", "LANG": "C.UTF-8"})
        out, end = b"", time.time() + 6
        text = lambda: re.sub(r"\x1b\[[0-9;?]*[a-zA-Z]|\x1b[=>]|\x1b\][^\x07]*\x07|\r", "", out.decode(errors="replace"))
        while time.time() < end and not re.search(self.WANT[kind], text()):
            if select.select([fd], [], [], .1)[0]:
                try:
                    out += os.read(fd, 65536)
                except OSError:
                    break
        os.close(fd)
        os.waitpid(pid, 0)
        return text()

    def test_los_cinco_y_sin_elegir(self):
        from concurrent.futures import ThreadPoolExecutor
        with ThreadPoolExecutor(6) as pool:
            for kind, got in zip(self.WANT, pool.map(self.ask, self.WANT)):
                with self.subTest(kind):
                    self.assertRegex(got, self.WANT[kind])
                    self.assertNotRegex(got, "uid=|no such file|parse error")


if __name__ == "__main__":
    unittest.main()
