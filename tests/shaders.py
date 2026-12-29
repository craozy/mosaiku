#!/usr/bin/env python3
"""Cada sombreador compila y su .qsb está al día: se olvida fácil volver a compilarlo después de tocarlo. Necesita qt6-shadertools"""
import glob
import json
import os
import re
import subprocess
import sys
import tempfile

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, REPO)
from mosaiku import scenes  # noqa: E402


def spirv(path):
    """el código intermedio, sin lo que cambia de una versión de qsb a otra"""
    t = subprocess.run([scenes.qsb(), "-d", path], capture_output=True, text=True, check=True).stdout
    i = t.index("Reflection info:")
    refl = json.JSONDecoder().raw_decode(t[t.index("{", i):])[0]
    # el GLSL de escritorio, que es texto: dice si cambió algo de verdad
    m = re.search(r"Shader \d+: GLSL (?:330|150)[^\n]*\n.*?\n(#version.*?)(?=\n\*{4}|\nShader \d+:|\Z)", t, re.S)
    return refl.get("uniformBlocks"), re.sub(r"\s+", " ", m[1]) if m else ""


def main():
    if not scenes.qsb():
        print("falta qt6-shadertools")
        return 2
    bad = 0
    with tempfile.TemporaryDirectory() as d:
        out = d + "/x.qsb"
        for f in sorted(glob.glob(f"{REPO}/shell/**/*.frag", recursive=True) + glob.glob(f"{REPO}/shell/desk/scenes/*.glsl")):
            name = os.path.relpath(f, REPO)
            try:
                if f.endswith(".glsl"):
                    with open(f) as h:
                        scenes.compile_(scenes.clean(h.read()), out)
                    old = f[:-5] + ".qsb"
                else:
                    subprocess.run([scenes.qsb(), "--qt6", "-o", out, f], check=True, capture_output=True, text=True)
                    old = f + ".qsb"
                said = "bien" if spirv(out) == spirv(old) else "el .qsb no está al día"
            except subprocess.CalledProcessError as e:
                said = (e.stderr or str(e)).strip()
            except scenes.Bad as e:
                said = str(e)
            bad += said != "bien"
            print(f"{name}: {said}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
