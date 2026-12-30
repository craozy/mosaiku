#!/usr/bin/env python3
"""Abre la interfaz de verdad, sin placa de vídeo ni Hyprland, y falla si algo de QML se queja.

Un sway sin pantalla hace de compositor y un hyprctl de mentira contesta por Hyprland. Todo en una carpeta de paso, sin los buses del sistema:
no toca nada del equipo. Pasa por todos los paneles y todas las páginas de Ajustes, en oscuro y en claro, en español y en inglés.

  python3 tests/smoke.py [carpeta para las capturas]        (necesita sway, quickshell, grim, dbus, matugen y magick)
"""
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PANELS = [("launcher", ""), ("clip", ""), ("panel", "quick"), ("panel", "sound"), ("panel", "wifi"), ("panel", "bt"), ("panel", "screen"), ("panel", "tools"), ("notifs", ""), ("calendar", ""), ("timer", ""), ("activity", ""),
          ("media", ""), ("wall", ""), ("overview", ""), ("capture", ""), ("powermenu", ""), ("welcome", ""), ("news", ""), ("widgets", "")]
# lo que falta en una máquina sin servicios no es un fallo de la interfaz
FINE = re.compile(r"quickshell\.(wayland\.buffer|dbus|service|io\.socket|bluetooth|networking|network|upower)|pipewire|built against Qt|locale|^\s*$|StatusNotifier|No such file or directory|QML QQuickImage|Cannot open: file://|libEGL|MESA|dri2|ZINK|vulkan|ALSA|QtMultimedia|ffmpeg|VAAPI", re.I)
BAD = re.compile(r"\b(WARN|ERROR|FATAL|CRITICAL)\b|TypeError|ReferenceError")

MON = {"id": 0, "name": "HEADLESS-1", "description": "", "make": "", "model": "", "width": 1920, "height": 1080, "refreshRate": 60.0, "x": 0, "y": 0, "scale": 1, "transform": 0, "focused": True, "reserved": [0, 0, 0, 0],
       "activeWorkspace": {"id": 1, "name": "1"}, "specialWorkspace": {"id": 0, "name": ""}, "availableModes": ["1920x1080@60.00Hz"], "vrr": False, "dpmsStatus": True, "disabled": False, "currentFormat": "XRGB8888"}
WIN = {"address": "0x1", "mapped": True, "hidden": False, "at": [100, 100], "size": [800, 600], "workspace": {"id": 1, "name": "1"}, "floating": True, "monitor": 0, "class": "kitty", "title": "prueba", "initialClass": "kitty",
       "initialTitle": "prueba", "pid": 1, "xwayland": False, "pinned": False, "fullscreen": 0, "grouped": [], "tags": [], "focusHistoryID": 0}
SPACE = {"id": 1, "name": "1", "monitor": "HEADLESS-1", "windows": 1, "hasfullscreen": False}


# uno que cambia lo que se puede ver en settings.json, y otro que llega a su hora: la de la última medianoche
PROFILES = [{"id": "a", "name": "Trabajo", "icon": "work", "at": "", "set": {"notifs.dnd": True, "sounds.vol": 33}}, {"id": "b", "name": "Noche", "icon": "nightlight", "at": "00:00", "set": {"sounds.vol": 11}}, {"id": "c", "name": "Al revés", "icon": "palette", "at": "", "set": {"light": True}}]


def script(path, text):
    with open(path, "w") as f:
        f.write(text)
    os.chmod(path, 0o755)


def pages():
    with open(f"{REPO}/shell/settings/Settings.qml") as f:
        t = f.read()
    t = t[t.index("readonly property var groups"):t.index("readonly property var pages")]
    return re.findall(r'\["(\w+)", "\w+", Tr\.t', t)


def run(d, shots, lang, light, stuff):
    home, rt, bins = f"{d}/casa", f"{d}/run", f"{d}/bin"
    for x in (f"{home}/.config/mosaiku", f"{home}/.local/bin", bins):
        os.makedirs(x)
    os.makedirs(rt, mode=0o700)
    # nada que cambie el equipo ni salga a la red
    for c in ("systemctl", "pw-play", "cliphist", "wl-paste", "wl-copy", "systemd-inhibit", "gdbus", "sudo", "pkexec", "notify-send", "hyprsunset", "curl", "loginctl", "swaybg", "cava", "checkupdates", "paru", "pacman"):
        script(f"{bins}/{c}", "#!/bin/sh\nexit 0\n")
    script(f"{bins}/hyprctl", f"""#!{sys.executable}
import json, sys
mon, win, space = {MON!r}, {WIN!r}, {SPACE!r}
a = sys.argv
if "--batch" in a: print("\\n\\n\\n".join(json.dumps(x) for x in ([mon], [space], [win], win)))
elif "monitors" in a: print(json.dumps([mon]))
elif "clients" in a: print(json.dumps([win]))
elif "-j" in a: print("[]")
else: print("ok")
""")
    script(f"{home}/.local/bin/mosaiku", f'#!/bin/sh\nPYTHONPATH={REPO} exec {sys.executable} -P -m mosaiku "$@"\n')
    with open(f"{home}/.config/mosaiku/settings.json", "w") as f:
        json.dump({"lang": lang, "light": light, "material": stuff, "guide_done": True, "bar": {"mods": {"workspaces": 1 if light else 3}}, "news_seen": open(f"{REPO}/VERSION").read().strip(), "profiles": [*PROFILES[:2], {**PROFILES[2], "set": {"light": not light}}], "sounds": {"on": False}}, f)
    with open(f"{d}/sway.conf", "w") as f:
        f.write("output * resolution 1920x1080\nexec true\n")
    # un bus propio y sin servicios: con los de siempre se despertaban los del equipo (gvfs, portales)
    with open(f"{d}/bus.conf", "w") as f:
        f.write('<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">\n<busconfig><type>session</type><listen>unix:dir=' + rt
                + '</listen><policy context="default"><allow send_destination="*" eavesdrop="true"/><allow eavesdrop="true"/><allow own="*"/></policy></busconfig>\n')
    env = {"HOME": home, "XDG_RUNTIME_DIR": rt, "PATH": f"{bins}:{os.environ['PATH']}", "LANG": "C.UTF-8", "LC_ALL": "C.UTF-8", "USER": "prueba", "SHELL": "/bin/sh",
           "DBUS_SYSTEM_BUS_ADDRESS": f"unix:path={rt}/no-hay", "WLR_BACKENDS": "headless", "WLR_RENDERER": "pixman", "WLR_LIBINPUT_NO_DEVICES": "1", "LIBGL_ALWAYS_SOFTWARE": "1", "QS_NO_RELOAD_POPUP": "1",
           **{k: os.environ[k] for k in ("LD_LIBRARY_PATH",) if k in os.environ}}
    # los colores salen del tema: sin hacerlo, el claro se veía oscuro
    made = subprocess.run([sys.executable, "-P", "-c", "import sys; from mosaiku import theme; from mosaiku.paths import Paths; print(theme.apply(Paths(), sys.argv[1], apps=False, light=sys.argv[2] == '1', material=sys.argv[3])['colors']['surface'])",
                           f"{REPO}/assets/wallpapers/" + {"relief": "relieve-colinas.webp", "brutal": "personaje-tesela.webp"}.get(stuff, f"mosaiku-{'amanecer' if light else 'noche'}.jpg"), "01"[light], stuff], env={**env, "PYTHONPATH": REPO}, capture_output=True, text=True)
    if made.returncode or (int(made.stdout.strip()[1:3], 16) > 128) != light:
        return [f"el tema no salió: {made.stdout} {made.stderr[-800:]}"]
    log, bad, procs = f"{d}/qs.log", [], []
    try:
        with open(f"{d}/sway.log", "w") as o:
            procs.append(subprocess.Popen(["sway", "-c", f"{d}/sway.conf"], env=env, stdout=o, stderr=o, start_new_session=True))
        for _ in range(100):
            time.sleep(.1)
            way = next((n for n in os.listdir(rt) if re.fullmatch(r"wayland-\d+", n)), "")
            if way:
                break
        else:
            return [f"sway no arrancó:\n{open(f'{d}/sway.log').read()[-1500:]}"]
        env.update(WAYLAND_DISPLAY=way, QT_QPA_PLATFORM="wayland", HYPRLAND_INSTANCE_SIGNATURE="mentira")
        with open(log, "w") as o:
            bus = subprocess.Popen(["dbus-run-session", f"--config-file={d}/bus.conf", "--", "quickshell", "-p", f"{REPO}/shell"], env=env, stdout=o, stderr=o, start_new_session=True)
        procs.append(bus)

        def ask(*a):
            return subprocess.run(["quickshell", "ipc", "-p", f"{REPO}/shell", "call", "mosaiku", *a], env=env, capture_output=True, text=True, timeout=20).stdout
        for _ in range(60):
            time.sleep(.5)
            if "pong" in ask("ping") or bus.poll() is not None:
                break
        if "pong" not in ask("ping"):
            return [f"la interfaz no arrancó:\n{open(log).read()[-3000:]}"]

        seen = 0

        def look(what):
            nonlocal seen
            time.sleep(.9)
            with open(log, errors="replace") as f:
                f.seek(seen)
                new = f.read()
                seen = f.tell()
            for line in re.sub(r"\x1b\[[0-9;]*m", "", new).split("\n"):
                if BAD.search(line) and not FINE.search(line):
                    bad.append(f"{what}: {line.strip()[:300]}")
            if shots:
                subprocess.run(["grim", f"{shots}/{stuff}-{'claro' if light else 'oscuro'}-{what.replace(' ', '-')}.png"], env=env, capture_output=True)
            if bus.poll() is not None:
                raise RuntimeError(f"{what}: la interfaz se cayó ({bus.returncode})")
        # MOSAIKU_TEST_LOOK: solo lo que encaje, para repartir las pantallas o mirar una
        want = re.compile(os.environ.get("MOSAIKU_TEST_LOOK", "."))
        part = want.pattern != "."
        if want.search("inicio"):
            look("inicio")
        for name, arg in PANELS:
            if not want.search(f"{name} {arg}".strip()):
                continue
            ask(name, arg)
            look(f"{name} {arg}".strip())
            ask(name, arg) if name not in ("panel", "welcome", "news") else ask("clip", "") or ask("clip", "")
        def saved():
            time.sleep(1)
            with open(f"{home}/.config/mosaiku/settings.json") as f:
                return json.load(f)
        if not part and saved()["sounds"].get("vol") != 11:
            bad.append("perfiles: el de su hora no se puso")
        if not part:
            ask("profile", "trabajo")
        s = saved()
        if not part and (s["sounds"].get("vol") != 33 or s.get("notifs", {}).get("dnd") is not True):
            bad.append(f"perfiles: no se puso el pedido: {s['sounds']} {s.get('notifs')}")
        for p in pages():
            if not want.search(f"ajustes {p}"):
                continue
            ask("settings", p)
            look(f"ajustes {p}")
        if part:
            return bad
        ask("profile", "al reves")        # el que cambia el tema: lo último, que da la vuelta a los colores
        for _ in range(30):
            time.sleep(.5)
            with open(f"{home}/.local/state/mosaiku/colors.json") as f:
                if json.load(f)["light"] is not light:
                    break
        else:
            bad.append("perfiles: no cambió el tema")
        look("perfil al revés")
    except RuntimeError as e:
        bad.append(str(e))
    finally:
        for p in reversed(procs):
            for sig in (signal.SIGTERM, signal.SIGKILL):        # con todo lo que hayan abierto
                try:
                    os.killpg(p.pid, sig)
                    p.wait(4)
                except (ProcessLookupError, subprocess.TimeoutExpired):
                    pass
    return bad


def main():
    lost = [c for c in ("sway", "quickshell", "grim", "dbus-run-session", "matugen", "magick") if not shutil.which(c)]
    if lost:
        print("falta", ", ".join(lost))
        return 2
    shots = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else ""
    if shots:
        os.makedirs(shots, exist_ok=True)
    def one(way):
        with tempfile.TemporaryDirectory() as d:
            return run(d, shots, *way)
    n, ways = 0, [w for w in (("es", False, "flat"), ("en", True, "flat"), ("es", True, "relief"), ("en", False, "relief"), ("es", True, "brutal"), ("en", False, "brutal")) if os.environ.get("MOSAIKU_TEST_ONLY", "") in w[2] + ("-claro" if w[1] else "-oscuro")]
    with ThreadPoolExecutor() as many:
        for (lang, light, stuff), bad in zip(ways, many.map(one, ways)):
            n += len(bad)
            print(f"{lang}, {'claro' if light else 'oscuro'}, { {'relief': 'en relieve', 'brutal': 'brutal'}.get(stuff, 'plano')}: {'bien' if not bad else ''}")
            for b in bad:
                print("  " + b)
    return 1 if n else 0


if __name__ == "__main__":
    sys.exit(main())
