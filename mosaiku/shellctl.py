"""Arrancar, parar y hablar con la interfaz."""
import json
import os
import re
import shutil
import signal
import subprocess
import time

OTHER = {"noctalia": "noctalia", "waybar": "waybar", "swaync": "swaync", "dunst": "dunst", "mako": "mako"}


def spawn(cmd, env=None):
    """un proceso suelto, que sobrevive a este"""
    return subprocess.Popen(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True, env=env)


def qml(paths):
    return f"{paths.app}/shell"


def procs(name):
    """los procesos de la persona con ese nombre exacto: [(pid, línea de comandos)]"""
    out = []
    for p in filter(str.isdigit, os.listdir("/proc")):
        try:
            if os.stat(f"/proc/{p}").st_uid != os.getuid():
                continue
            with open(f"/proc/{p}/comm") as f:
                if f.read().strip() != name[:15]:
                    continue
            with open(f"/proc/{p}/cmdline", "rb") as f:
                out.append((int(p), [a.decode(errors="replace") for a in f.read().split(b"\0") if a]))
        except OSError:
            continue
    return out


def pids(paths):
    """las interfaces de Mosaiku en marcha (el bloqueo es otro proceso y no cuenta)"""
    want = qml(paths)
    return [p for n in ("quickshell", "qs", ".quickshell-wra") for p, cmd in procs(n) if want in cmd or want + "/shell.qml" in cmd]


def end(ps, wait=3.0):
    for p in ps:
        try:
            os.kill(p, signal.SIGTERM)
        except OSError:
            pass
    t = time.time() + wait
    while time.time() < t and any(os.path.exists(f"/proc/{p}") for p in ps):
        time.sleep(.05)
    for p in ps:
        if os.path.exists(f"/proc/{p}"):
            try:
                os.kill(p, signal.SIGKILL)
            except OSError:
                pass


def ipc(paths, fn, *args):
    r = subprocess.run(["quickshell", "ipc", "-p", qml(paths), "call", "mosaiku", fn, *map(str, args)], capture_output=True, text=True, stdin=subprocess.DEVNULL)
    return r.returncode == 0, r.stdout.strip()


# quickshell usa jemalloc, que por defecto guarda la memoria libre por si acaso: así la devuelve (de 490 a 300 MB)
SLIM = {"MALLOC_CONF": "dirty_decay_ms:300,muzzy_decay_ms:0,background_thread:true,narenas:2"}


def icon_theme(home, root="", light=False):
    """el tema de iconos de la persona: sin decírselo, Qt no encuentra los de las apps"""
    def read(path, pattern):
        try:
            with open(f"{home}/{path}", errors="replace") as f:
                m = re.search(pattern, f.read(), re.M)
            return m.group(1).strip().strip('"') if m else ""
        except OSError:
            return ""
    want = [os.environ.get("QS_ICON_THEME", ""), read(".config/qt6ct/qt6ct.conf", r"^icon_theme=(.+)$"), read(".config/kdeglobals", r"^\[Icons\]\s*(?:^(?!\[).*\n)*?^Theme=(.+)$"),
            read(".config/gtk-3.0/settings.ini", r"^gtk-icon-theme-name\s*=\s*(.+)$"), "Papirus", "breeze", "Adwaita"]
    dirs = (f"{home}/.local/share/icons", f"{home}/.icons", f"{root}/usr/share/icons")
    there = lambda n: n and "/" not in n and any(os.path.exists(f"{d}/{n}/index.theme") for d in dirs)
    n = next(filter(there, want), "hicolor")
    # con colores oscuros, la variante oscura si la hay: los iconos de línea no se pierden en el fondo
    return n if light or "dark" in n.lower() else next(filter(there, (f"{n}-dark", f"{n}-Dark")), n)


def bluetooth(sys="/sys/class/bluetooth", unit="/etc/systemd/system/dbus-org.bluez.service"):
    """la interfaz solo busca el servicio de Bluetooth al nacer: si hay adaptador, que ya esté en marcha"""
    if not (os.path.isdir(sys) and os.listdir(sys) and os.path.lexists(unit)):
        return
    try:
        subprocess.run(["busctl", "--system", "--timeout=2", "call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "StartServiceByName", "su", "org.bluez", "0"],
                       stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3)
    except (OSError, subprocess.TimeoutExpired):
        pass


def agent():
    """sin un agente registrado, BlueZ no puede confirmar ningún emparejamiento («No agent available»): blueman-applet lo es"""
    if procs("blueman-applet") or not shutil.which("blueman-applet"):
        return
    try:
        spawn(["blueman-applet"])
    except OSError:
        pass


def start(paths, quiet=False, intro=""):
    """cierra la otra barra (se apunta para volver a abrirla) y arranca Mosaiku"""
    if pids(paths):
        return True
    was = []
    for n in OTHER:
        ps = procs(n)
        if ps:
            was.append(ps[0][1])
            end([p for p, _ in ps])
    if was:
        os.makedirs(paths.state, exist_ok=True)
        with open(f"{paths.state}/other-bar.json", "w") as f:
            json.dump(was, f)
    try:
        with open(paths.colors) as f:
            light = json.load(f).get("light", False)
    except (OSError, ValueError):
        light = False
    env = {**os.environ, **SLIM, "QT_QPA_PLATFORM": "wayland", "QS_NO_RELOAD_POPUP": "1", "MOSAIKU_INTRO": intro, "QS_ICON_THEME": icon_theme(paths.home, light=light), "PATH": f"{paths.bin}:{os.environ.get('PATH', '/usr/bin')}"}
    bluetooth()
    agent()
    os.makedirs(paths.state, exist_ok=True)
    with open(f"{paths.state}/shell.log", "w") as log:
        subprocess.Popen(["quickshell", "-p", qml(paths)], stdin=subprocess.DEVNULL, stdout=log, stderr=log, start_new_session=True, env=env)
    for _ in range(60):
        time.sleep(.1)
        if ipc(paths, "ping")[1] == "pong":
            return True
    return False


def stop(paths, back=True):
    end(pids(paths))
    try:
        with open(f"{paths.state}/other-bar.json") as f:
            was = json.load(f)
        os.remove(f"{paths.state}/other-bar.json")
    except (OSError, ValueError):
        was = []
    if back:
        for cmd in was:
            try:
                spawn(cmd)
            except OSError:
                pass
