"""Lo que hay en el equipo, sin tocar nada."""
import os
import re
import shutil
import socket
import subprocess

from .i18n import T
from .shellctl import OTHER, procs


def out(*cmd):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, stdin=subprocess.DEVNULL, timeout=20).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


def os_release():
    try:
        with open("/etc/os-release") as f:
            return dict(x.rstrip("\n").split("=", 1) for x in f if "=" in x)
    except OSError:
        return {}


def packages():
    return set(out("pacman", "-Qq").split())


def repo_packages():
    return set(out("pacman", "-Ssq").split())


def paru():
    """lo de AUR va siempre con paru; si falta, el instalador trae paru-bin"""
    return bool(shutil.which("paru"))


def hyprland_version():
    m = re.search(r"(\d+)\.(\d+)", out("Hyprland", "--version") or out("pacman", "-Q", "hyprland"))
    return (int(m[1]), int(m[2])) if m else None


def online():
    for host in ("archlinux.org", "cachyos.org"):
        try:
            socket.create_connection((host, 443), 3).close()
            return True
        except OSError:
            continue
    return False


def network(paths):
    """quién lleva la red si no es NetworkManager, o "" """
    if paths.root:
        return ""
    return next((n for n in ("systemd-networkd", "iwd", "dhcpcd", "connman", "netctl-auto@*", "wpa_supplicant@*") if out("systemctl", "list-units", "--no-legend", "--state=active", n + ".service").strip()), "").split("@")[0]


def greeter_on():
    """si al encender sale una pantalla de acceso, la que sea"""
    return os.path.lexists("/etc/systemd/system/display-manager.service")


OK, WARN, STOP = "ok", "warn", "stop"


def checks(paths):
    """[(estado, texto, cómo se arregla)]"""
    r = []
    rel = os_release()
    name = rel.get("PRETTY_NAME", "?").strip('"')
    r.append((OK, name, "") if shutil.which("pacman") else (STOP, T("%1 no usa pacman", name), T("Mosaiku funciona en Arch y derivados, como CachyOS.")))
    r.append((OK, T("Usuario normal"), "") if os.geteuid() else (STOP, T("Estás como root"), T("Ejecútalo con tu usuario: pedirá la contraseña cuando haga falta.")))
    v = hyprland_version()
    if v is None:
        r.append((OK, T("Se instalará Hyprland"), ""))
    elif v < (0, 57):
        r.append((STOP, T("Hyprland %1 es antiguo", "%d.%d" % v), T("Actualiza el sistema: hace falta la 0.57 o posterior.")))
    else:
        r.append((OK, "Hyprland %d.%d" % v, ""))
    d = paths.home
    free = shutil.disk_usage(d).free / 1e9
    r.append((OK, T("%1 GB libres", int(free)), "") if free >= 3 else (STOP, T("Queda poco espacio"), T("Hacen falta 3 GB libres en tu carpeta personal.")))
    r.append((OK, T("Conexión a internet"), "") if online() else (WARN, T("Sin conexión"), T("Solo se podrá instalar si los paquetes ya están.")))
    r.append((OK, T("AUR con paru") if paru() else T("AUR: se instalará paru-bin"), ""))
    bars = [n for n in OTHER if procs(n)]
    if bars:
        r.append((WARN, T("Ya hay otra barra: %1", ", ".join(bars)), T("Se cerrará al entrar en Mosaiku y volverá si restauras.")))
    return r
