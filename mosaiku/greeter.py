"""La pantalla de acceso: greetd con la interfaz de Mosaiku.

Regla de oro: nunca dejar a nadie fuera. greetd arranca un guion que, si la interfaz falla o se cierra enseguida,
lanza la pantalla de acceso que había antes, y si no había ninguna, la de texto.
"""
import os
import re
import shlex
import shutil
import tomllib

from .paths import REPO
from .theme import GREETER

SHARE = "/usr/local/share/mosaiku-greeter"
SESSION = "/usr/local/bin/mosaiku-greeter-session"
CONF = "/etc/greetd/config.toml"
BOOT = "/usr/local/bin/mosaiku-boot-session"

SCRIPT = """#!/bin/sh
# Mosaiku: pantalla de acceso. Si no llega a funcionar, arranca la que había antes.
state={greeter}/run
fallback() {{
{fallback}
  exec agreety --cmd /bin/sh      # no $SHELL: aquí es el del usuario de greetd, que suele ser nologin
}}
# dos fallos seguidos: ni se intenta hasta que alguien borre el contador (mosaiku greeter reset)
n=$(cat "$state/fails" 2>/dev/null || echo 0)
[ "$n" -ge 2 ] 2>/dev/null && fallback
command -v quickshell >/dev/null && command -v Hyprland >/dev/null && [ -f {share}/greeter/shell.qml ] || fallback
echo $((n + 1)) > "$state/fails" 2>/dev/null
rm -f "$state/ok" "$state/bad"
[ -n "$LANG" ] || {{ [ -r /etc/locale.conf ] && . /etc/locale.conf && export LANG; }}
export XDG_SESSION_TYPE=wayland XDG_CURRENT_DESKTOP=Hyprland HYPRLAND_NO_SD_NOTIFY=1 MOSAIKU_GREETER={greeter}
start=$(date +%s)
Hyprland --config {share}/hypr.lua > "$state/greeter.log" 2>&1
# la interfaz escribe "ok" al mostrarse, y "bad" queda si se cayó tres veces; si duró un rato, no fue un fallo
if [ ! -f "$state/bad" ] && {{ [ -f "$state/ok" ] || [ $(($(date +%s) - start)) -gt 20 ]; }}; then
  rm -f "$state/ok"; echo 0 > "$state/fails"; exit 0
fi
echo $((n + 1)) > "$state/fails" 2>/dev/null
fallback
"""

# Al encender, la sesión carga detrás del bloqueo: Hyprland nace cerrado (--locked-cmd) y no hay cambio de compositor al entrar.
# greetd solo la lanza una vez por arranque; si falta algo o termina, sale la pantalla de acceso
BOOT_SCRIPT = """#!/bin/sh
# Mosaiku: al encender, la sesión arranca ya bloqueada. Si algo falta, sale la pantalla de acceso.
bin="$HOME/.local/bin/mosaiku"
[ -x "$bin" ] && [ -f "$HOME/.local/share/mosaiku/app/shell/lock.qml" ] || exit 1
grep -q mosaiku/hypr.lua "$HOME/.config/hypr/hyprland.lua" 2>/dev/null || exit 1
command -v quickshell >/dev/null && command -v start-hyprland >/dev/null || exit 1
Hyprland --help 2>/dev/null | grep -q -e --locked-cmd || exit 1      # sin esto nacería abierta
export XDG_SESSION_TYPE=wayland XDG_SESSION_DESKTOP=hyprland DESKTOP_SESSION=hyprland XDG_CURRENT_DESKTOP=Hyprland
exec start-hyprland -- --locked-cmd "'$bin' lock boot"
"""


def current(paths):
    """la orden de greetd que hay ahora y su usuario"""
    try:
        with open(paths.sys(CONF), "rb") as f:
            s = tomllib.load(f).get("default_session", {})
    except (OSError, ValueError):
        return "", "greeter"
    return s.get("command", ""), s.get("user", "greeter")


def previous(paths):
    """la que había antes de Mosaiku (al reinstalar, la que apunta nuestro guion)"""
    cmd, user = current(paths)
    if SESSION in cmd:
        try:
            with open(paths.sys(SESSION)) as f:
                m = re.search(r"(?m)^  # antes: (.*)$", f.read())
            return (m[1] if m else ""), user
        except OSError:
            return "", user
    return cmd, user


def config(user, boot=""):
    """boot = la persona cuya sesión arranca bloqueada al encender; "" = siempre la pantalla de acceso"""
    first = f'\n[initial_session]\ncommand = "{BOOT}"\nuser = "{boot}"\n' if boot else ""
    return f'# Mosaiku: pantalla de acceso (la configuración anterior vuelve con "mosaiku restore")\n[terminal]\nvt = 1\n\n[default_session]\ncommand = "{SESSION}"\nuser = "{user}"\n' + first


def script(before):
    before = " ".join(before.split("\n"))
    fb = f"  # antes: {before}\n  sh -c {shlex.quote('exec ' + before)} && exit 0" if before else "  :"
    return SCRIPT.format(fallback=fb, share=SHARE, greeter=GREETER)


def boot(paths, j, me, on):
    """enciende o apaga el arranque con la sesión bloqueada; False si la pantalla de acceso no es la nuestra"""
    cmd, user = current(paths)
    if SESSION not in cmd:
        return False
    if on:
        j.root_write(BOOT, BOOT_SCRIPT, 0o755)
    j.root_write(CONF, config(user, me if on else ""), 0o644)
    return True


def install(paths, j, me, direct=False):
    """escribe todo a través del registro; no arranca ni para nada: se verá al cerrar sesión o reiniciar"""
    before, user = previous(paths)
    for d, _, fs in os.walk(f"{REPO}/greeter"):
        for f in fs:
            if f.endswith((".pyc",)):
                continue
            src = os.path.join(d, f)
            with open(src, "rb") as h:
                dst = f"{SHARE}/greeter/{os.path.relpath(src, f'{REPO}/greeter')}"
                j.root_write(dst if not f.endswith("hypr.lua") else f"{SHARE}/hypr.lua", h.read(), 0o644)
    # comparte el núcleo de la interfaz: colores, formas, movimiento y textos
    for sub in ("core", "ui"):
        for f in sorted(os.listdir(f"{REPO}/shell/{sub}")):
            if f.endswith((".qml", ".js")):
                with open(f"{REPO}/shell/{sub}/{f}", "rb") as h:
                    j.root_write(f"{SHARE}/greeter/{sub}/{f}", h.read(), 0o644)
    for f in ("defaults.json", "en.json"):
        with open(f"{REPO}/shell/{f}", "rb") as h:
            j.root_write(f"{SHARE}/greeter/{f}", h.read(), 0o644)
    for n in ("GoogleSansFlex.ttf", "Rubik.ttf"):
        font = f"{REPO}/assets/fonts/{n}"
        if os.path.exists(font):
            with open(font, "rb") as h:
                j.root_write(f"/usr/local/share/fonts/mosaiku/{n}", h.read(), 0o644)
    # la carpeta del tema es de la persona (para teñir sin contraseña); la de estado, del usuario de greetd
    base = paths.sys(GREETER)
    j.root_run(["install", "-dm755", base])
    j.root_run(["install", "-dm755", *(["-o", me] if not paths.root else []), base + "/theme"])
    j.root_run(["install", "-dm755", *(["-o", user] if not paths.root else []), base + "/run"])
    j.root_write(SESSION, script(before), 0o755)
    if direct:
        j.root_write(BOOT, BOOT_SCRIPT, 0o755)
    j.root_write(CONF, config(user, me if direct else ""), 0o644)
    return before


def remove_state(paths, root_run):
    if os.path.isdir(paths.sys(GREETER)):
        root_run(["rm", "-rf", paths.sys(GREETER)])


def available():
    return bool(shutil.which("greetd") or os.path.exists("/usr/lib/systemd/system/greetd.service"))
