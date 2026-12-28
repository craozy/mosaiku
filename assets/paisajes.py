"""Los fondos de Mosaiku: paisajes hechos de piezas. python3 assets/paisajes.py los vuelve a crear (rsvg-convert y magick)."""
import colorsys
import math
import os
import random
import subprocess
import tempfile

W, H, TILE = 3840, 2160, 60
HERE = os.path.dirname(os.path.abspath(__file__))


def mix(a, b, t):
    t = min(1, max(0, t))
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def rgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))


def ramp(stops, t):
    for (a, ca), (b, cb) in zip(stops, stops[1:]):
        if t <= b:
            return mix(rgb(ca), rgb(cb), (t - a) / (b - a))
    return rgb(stops[-1][1])


def ridge(x, seed, rough):
    """la silueta de una sierra: unas pocas ondas que no se repiten"""
    r = random.Random(seed)
    return sum(math.sin(x * f * rough + r.uniform(0, 6.3)) / f for f in (1.0, 2.3, 4.1, 7.7)) / 1.7


def amanecer(x, y):
    sun = math.hypot((x - .66) * 16 / 9, y - .47)
    if y < .56:
        c = ramp([(0, "#2b3a86"), (.35, "#7f6fb4"), (.62, "#f08f7a"), (1, "#ffd2a0")], y / .56)
        return rgb("#fff0cf") if sun < .1 else mix(c, rgb("#ffcf9a"), .55 * math.exp(-((sun - .1) * 7) ** 2))
    c = ramp([(0, "#f0a080"), (.25, "#8a6aa8"), (1, "#1f2a66")], (y - .56) / .44)
    path = abs(x - .66 - .012 * math.sin(y * 71)) < (.02 + (y - .56) * .3) * abs(math.sin(y * 97))
    return mix(c, rgb("#ffe2b0"), .7 - (y - .56)) if path else c


def sierra(x, y):
    c = ramp([(0, "#143c4a"), (.5, "#4f9c94"), (1, "#f4e3b0")], y / .62)
    for i, (base, tall, color) in enumerate([(.5, .1, "#6fae9e"), (.6, .11, "#3f8580"), (.72, .1, "#235a60"), (.86, .08, "#10343f")]):
        if y > base - tall * ridge(x, 11 + i, 5 + 2 * i):
            c = mix(rgb(color), rgb("#f4e3b0"), .22 * max(0, 1 - (y - base + tall) * 5) * (1 - i / 4))
    return c


def noche(x, y):
    veil = math.sin(x * 7 + 1.2) * .05 + math.sin(x * 17) * .02
    c = ramp([(0, "#0b1030"), (.7, "#1c2a6b"), (1, "#3b3f8f")], y / .8)
    for at, color, wide in ((.3, "#58e0b8", .1), (.42, "#8f7bff", .08)):
        c = mix(c, rgb(color), .6 * math.exp(-((y - at - veil) / wide) ** 2) * (.6 + .4 * math.sin(x * 23)))
    if math.hypot((x - .2422) * 16 / 9, y - .2083) < .068:
        return rgb("#fff3d8")
    for i, (base, tall, color) in enumerate([(.78, .07, "#141a45"), (.88, .06, "#0a0e2a")]):
        if y > base - tall * ridge(x, 31 + i, 6 + 3 * i):
            c = rgb(color)
    return c


def piece(cx, cy, s, kind, turn):
    r = s / 2
    if kind == 0:
        return f'<circle cx="{cx:.0f}" cy="{cy:.0f}" r="{r:.1f}"'
    if kind == 1:       # una flor de ocho pétalos
        pts = []
        for i in range(48):
            a = i / 48 * 2 * math.pi
            q = r * (.93 + .07 * math.cos(8 * a + turn))
            pts.append(f"{cx + q * math.sin(a):.1f},{cy - q * math.cos(a):.1f}")
        return f'<polygon points="{" ".join(pts)}"'
    soft = (r * .3, r * .62)[kind - 2]
    return f'<rect x="{cx - r:.1f}" y="{cy - r:.1f}" width="{s:.1f}" height="{s:.1f}" rx="{soft:.1f}"'


def make(name, scene, ground):
    r = random.Random(name)
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}"><rect width="100%" height="100%" fill="{ground}"/>']
    for row in range(H // TILE):
        for col in range(W // TILE):
            cx, cy = (col + .5) * TILE, (row + .5) * TILE
            h, l, s = colorsys.rgb_to_hls(*scene(cx / W, cy / H))
            red, green, blue = colorsys.hls_to_rgb(h + r.uniform(-.008, .008), min(1, max(0, l + r.uniform(-.028, .028))), s)
            out.append(piece(cx, cy, TILE - 6, r.choices(range(4), (2, 1, 5, 3))[0], r.uniform(0, 6)) + f' fill="#{round(red * 255):02x}{round(green * 255):02x}{round(blue * 255):02x}"/>')
    out.append("</svg>")
    with tempfile.TemporaryDirectory() as t:
        with open(f"{t}/a.svg", "w") as f:
            f.write("".join(out))
        subprocess.run(["rsvg-convert", f"{t}/a.svg", "-o", f"{t}/a.png"], check=True)
        subprocess.run(["magick", f"{t}/a.png", "-quality", "90", f"{HERE}/wallpapers/{name}.jpg"], check=True)


if __name__ == "__main__":
    make("mosaiku-amanecer", amanecer, "#1b1f45")
    make("mosaiku-sierra", sierra, "#0d2a33")
    make("mosaiku-noche", noche, "#070a1e")
