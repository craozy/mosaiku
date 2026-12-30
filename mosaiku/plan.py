"""Las elecciones y lo que suponen: paquetes, archivos y avisos. No cambia nada."""
import os

from . import apps, greeter, hypr, system
from .i18n import T
from .theme import app_table

CORE = ["hyprland", "quickshell", "matugen", "imagemagick", "ttf-material-symbols-variable", "qt6-imageformats", "qt6-multimedia-ffmpeg", "qt6-shadertools", "librsvg", "grim", "slurp", "wl-clipboard", "cliphist",
        "playerctl", "networkmanager", "upower", "bluez", "bluez-utils", "blueman", "wireplumber", "pipewire-pulse", "libpulse", "libnotify", "xdg-utils", "xdg-user-dirs", "brightnessctl",
        "hyprpicker", "hyprsunset", "pacman-contrib", "xdg-desktop-portal-hyprland", "xdg-desktop-portal-gtk", "adw-gtk-theme", "noto-fonts", "noto-fonts-emoji"]
# extra -> (paquetes, los que vienen de AUR, de entrada)
EXTRAS = {
    "noise": (["noise-suppression-for-voice"], [], True),
    "camera": (["obs-studio", "cameractrls"], ["obs-backgroundremoval"], False),
    "text": (["tesseract", "tesseract-data-eng", "tesseract-data-spa", "zbar"], [], True),
    "rec": (["wf-recorder"], [], False),
    "light": (["ddcutil"], [], False),
    "music": (["cava"], [], False),
}


class Options:
    def __init__(self, paths, have=None, repo=None, paru=None):
        self.p = paths
        self.have = system.packages() if have is None else have
        self.repo = system.repo_packages() if repo is None else repo
        self.paru = system.paru() if paru is None else paru
        self.hypr = "new"           # new | keep
        self.wall = "all"           # all | mine | builtin
        self.light = False
        self.terminal = True
        self.greeter = False
        self.classics = True
        self.extras = {k for k, v in EXTRAS.items() if v[2]}
        self.apps = set(apps.APPS)

    def wanted(self):
        """[(paquete, viene de AUR)]"""
        out = [(p, False) for p in CORE]
        # algo pide «jack» y pacman elegiría jack2, que no se entiende con PipeWire. Quien ya tenga uno se queda con el suyo
        if not {"jack", "jack2", "pipewire-jack"} & self.have:
            out.append(("pipewire-jack", False))
        if self.greeter:
            out.append(("greetd", False))
        for k in EXTRAS:
            if k in self.extras:
                out += [(p, False) for p in EXTRAS[k][0]] + [(p, True) for p in EXTRAS[k][1]]
        for k in apps.APPS:
            if k in self.apps:
                out += [(p, False) for p in apps.APPS[k][0]] + [(p, True) for p in apps.APPS[k][1]]
        if any(a and p not in self.have for p, a in out) and not self.paru:
            out += [(p, False) for p in ("git", "base-devel") if (p, False) not in out]
        if "camera" in self.extras and not os.path.isdir("/sys/module/v4l2loopback") and not system.out("modinfo", "-n", "v4l2loopback").strip():
            out.append(("v4l2loopback-dkms", False))
        return out

    def missing(self):
        return [(p, a) for p, a in self.wanted() if p not in self.have]

    def files(self):
        """[(qué pasa, ruta)]: crear, reemplazar o modificar; lo mismo que luego anota el registro"""
        p, out = self.p, []
        has = os.path.lexists
        out.append(("replace" if has(f"{p.bin}/mosaiku") else "create", f"{p.bin}/mosaiku"))
        out.append(("create" if not has(p.app) else "replace", p.data))
        out.append(("create", f"{p.home}/.local/share/fonts/mosaiku"))
        if self.hypr == "new":
            out.append(("replace" if has(p.hypr) else "create", p.hypr))
        table = app_table(p)
        for name, (where, _) in table.items():
            if not os.path.isdir(where) or name in ("kitty", "alacritty", "foot") and not self.terminal:
                continue
            out.append(("modify", {"gtk": f"{p.xdg}/gtk-4.0, gtk-3.0"}.get(name, where)))
        out += apps.files(p, self.apps)
        if "noise" in self.extras:
            out.append(("create", f"{p.xdg}/pipewire/filter-chain.conf.d/mosaiku-mic.conf"))
        if "camera" in self.extras:
            out.append(("create", "/etc/modules-load.d/mosaiku-camera.conf"))
            out.append(("create", "/etc/modprobe.d/mosaiku-camera.conf"))
        if self.greeter:
            out += [("replace" if has(p.sys(greeter.CONF)) else "create", greeter.CONF), ("create", greeter.SHARE), ("create", greeter.SESSION)]
        return out

    def warnings(self):
        out = []
        if self.hypr == "new" and os.path.isdir(self.p.hypr) and not hypr.ours(self.p):
            _, warn, _ = hypr.carry(self.p)
            for w in warn:
                if w[0] == "rules":
                    out.append(T("%1 reglas de ventanas tuyas no se trasladan; quedan en la copia", w[1]))
            ks = [w for w in warn if w[0] == "key"]
            if ks:
                names = {k["id"]: k for k in hypr.keys()}
                from .i18n import LANG
                out.append(T("%1 atajos cambian de función, entre ellos:", len(ks)))
                pick = [w for w in ks if w[2] in ("tmux", "close", "panel", "launcher", "files")][:3] or ks[:3]
                out += ["  " + w[1].replace("SUPER", "Super").replace(" + ", "+") + "  →  " + names[w[2]]["en" if LANG == "en" else "es"] for w in pick]
        if self.greeter:
            out.append(T("La pantalla de acceso cambia; si falla, arranca sola la de antes"))
        return out

    def sudo(self):
        return bool(self.missing()) or self.greeter or "camera" in self.extras or "zsh" in self.apps and apps.needs_shell(self.p) or "zen" in self.apps and bool(apps.zen_system(self.p))

    def steps(self):
        """los pasos, en orden: (id, título, esencial)"""
        out = [("packages", T("Paquetes"), True), ("files", T("Archivos"), True)]
        if self.hypr == "new":
            out.append(("hypr", "Hyprland", True))
        if self.apps:
            out.append(("apps", T("Apps"), False))
        out += [("walls", T("Fondos"), False), ("colors", T("Colores"), True)]
        if self.extras & {"noise", "camera"}:
            out.append(("extras", T("Extras"), False))
        # solo cuando el servicio llega con Mosaiku: si ya estaba y la persona lo tiene apagado, sus motivos tendrá
        if ("bluez", False) in self.missing():
            out.append(("bluetooth", "Bluetooth", False))
        if ("networkmanager", False) in self.missing():
            out.append(("network", T("Red"), False))
        if self.greeter:
            out.append(("greeter", T("Pantalla de acceso"), False))
        out.append(("verify", T("Comprobación"), True))
        return out
