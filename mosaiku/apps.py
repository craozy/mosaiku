"""Las apps de cada día que ofrece el instalador: cuáles son, cómo quedan por defecto y su primera configuración."""
import getpass
import json
import os
import re
import shutil
import tempfile

from . import settings
from .paths import REPO
from .theme import read, with_block

# app -> (paquetes, los que vienen de AUR, su programa)
APPS = {
    "strata": ([], ["strata-bin"], "strata"),
    "zen": ([], ["zen-browser-bin"], "zen-browser"),
    "nvim": (["neovim"], [], "nvim"),
    "kitty": (["kitty"], [], "kitty"),
    "zsh": (["zsh", "zsh-autosuggestions", "zsh-syntax-highlighting", "zsh-history-substring-search"], [], "zsh"),
    "tmux": (["tmux"], [], "tmux"),
}
EDIT = "mosaiku-nvim.desktop"
# app -> (para qué queda puesta en Mosaiku, su lanzador, los tipos de archivo que abre)
ROLE = {
    "strata": ("files", "io.github.lgse.Strata.desktop", ["inode/directory"]),
    "zen": ("browser", "zen.desktop", ["text/html", "application/xhtml+xml", "x-scheme-handler/http", "x-scheme-handler/https", "x-scheme-handler/about", "x-scheme-handler/unknown"]),
    "nvim": ("editor", EDIT, ["text/plain", "text/markdown", "text/css", "text/x-python", "text/x-lua", "text/x-csrc", "text/rust", "application/json", "application/toml", "application/yaml",
                              "application/x-shellscript", "application/javascript", "application/xml"]),
    "kitty": ("terminal", "kitty.desktop", []),
}
BROWSER_OPEN = "mosaiku-browser"
# Zen en primer plano no devuelve el control: quien abre el navegador (gh, xdg-open) espera a que salga y el login no sigue.
# Este lanzador lo suelta en segundo plano y sale ya; BROWSER/GH_BROWSER apuntan a él (ver config/env.lua y config/zsh)
BROWSER_OPEN_SCRIPT = """#!/bin/sh
z=""
for c in /opt/zen-browser-bin/zen-bin /usr/lib/zen-browser/zen-bin /opt/zen-browser/zen-bin; do
    if [ -x "$c" ]; then z=$c; break; fi
done
[ -n "$z" ] || z=$(command -v zen-browser || true)
[ -n "$z" ] || exit 1
setsid "$z" "$@" </dev/null >/dev/null 2>&1 &
exit 0
"""

ZSHRC = '[ -r "$HOME/.local/share/mosaiku/app/config/zsh/mosaiku.zsh" ] && source "$HOME/.local/share/mosaiku/app/config/zsh/mosaiku.zsh"'

TMUX = "source-file -q ~/.local/share/mosaiku/app/config/tmux/tmux.conf"


def tmux_conf(paths):
    """el archivo que tmux ya lee, o el de siempre"""
    old = f"{paths.home}/.tmux.conf"
    return old if os.path.lexists(old) else f"{paths.xdg}/tmux/tmux.conf"


def defaults(text, types):
    """mimeapps.list con esas apps por defecto; lo demás se queda como está"""
    lines, out, inside, left = text.splitlines(), [], False, dict(types)

    def rest():
        return [f"{k}={v};" for k, v in left.items()]
    for ln in lines:
        if ln.startswith("["):
            if inside:
                while out and not out[-1].strip():
                    out.pop()
                out += [*rest(), ""]
                left.clear()
            inside = ln.strip() == "[Default Applications]"
        key = ln.split("=")[0].strip()
        if inside and key in types:
            if key in left:
                # la que había queda detrás, por si un día falta la nuestra
                old = [x for x in ln.partition("=")[2].split(";") if x.strip() and x != types[key]]
                out.append(f"{key}=" + "".join(f"{x};" for x in [left.pop(key), *old]))
            continue
        out.append(ln)
    if left:
        out += rest() if inside else [*([""] if out else []), "[Default Applications]", *rest()]
    return "\n".join(out) + "\n"


def there(paths, name):
    return bool(shutil.which(APPS[name][2]))


def files(paths, chosen):
    """[(qué pasa, ruta)] de lo que toca `setup`"""
    x, has = paths.xdg, os.path.lexists
    out = []
    if chosen & ROLE.keys() - {"kitty"}:
        out.append(("modify" if has(f"{x}/mimeapps.list") else "create", f"{x}/mimeapps.list"))
    if "strata" in chosen:
        out.append(("modify" if has(f"{x}/strata/settings.toml") else "create", f"{x}/strata"))
    if "nvim" in chosen:
        out += [("create", f"{paths.home}/.local/share/applications/{EDIT}"), *([] if has(f"{x}/nvim") else [("create", f"{x}/nvim")])]
    if "kitty" in chosen and not has(f"{x}/kitty"):
        out.append(("create", f"{x}/kitty"))
    if "zen" in chosen:
        w = f"{paths.bin}/{BROWSER_OPEN}"
        out.append(("modify" if has(w) else "create", w))
        out += [("modify" if has(paths.sys(f)) else "create", f) for f, _ in zen_system(paths)]
    if "tmux" in chosen:
        out.append(("modify" if has(tmux_conf(paths)) else "create", tmux_conf(paths)))
    if "zsh" in chosen:
        out.append(("modify" if has(f"{paths.home}/.zshrc") else "create", f"{paths.home}/.zshrc"))
    return out


def shell_of(paths, user):
    for ln in read(paths.sys("/etc/passwd")).splitlines():
        f = ln.split(":")
        if f[0] == user and len(f) > 6:
            return f[6]
    return ""


def needs_shell(paths):
    return os.path.basename(shell_of(paths, getpass.getuser())) != "zsh"


ZEN = ("/opt/zen-browser-bin", "/usr/lib/zen-browser", "/opt/zen-browser")
ZEN_PREFS = "defaults/pref/mosaiku-prefs.js"


def zen_dir(paths):
    return next((d for d in ZEN if os.path.isfile(paths.sys(d) + "/application.ini")), "")


def zen_loader(paths):
    """[(ruta del sistema, texto)] que falta en la carpeta de Zen para que cambie de colores sin reiniciarse.
    Si ya hay otro cargador se queda el suyo: Zen solo admite uno, y los colores se ven al reabrirlo"""
    top = zen_dir(paths)
    if not top:
        return []
    pref = paths.sys(top) + "/defaults/pref"
    for n in os.listdir(pref) if os.path.isdir(pref) else []:
        if n != os.path.basename(ZEN_PREFS) and "general.config.filename" in read(f"{pref}/{n}"):
            return []
    want = [(f"{top}/mosaiku.js", read(f"{REPO}/config/zen/mosaiku.js")), (f"{top}/{ZEN_PREFS}", read(f"{REPO}/config/zen/mosaiku-prefs.js"))]
    return [(f, t) for f, t in want if read(paths.sys(f)) != t]


ZEN_POLICIES = "/etc/zen/policies/policies.json"
BITWARDEN = "{446900e4-71c2-419f-a6a7-df9c091e268b}"


def zen_policies(paths, top):
    """[(ruta, texto)] si faltan las nuestras: Bitwarden a la vista en la barra y sin páginas de bienvenida ni de novedades.
    Zen lee /etc en vez de las del paquete, así que las del paquete van también. Lo que ya estuviera dicho manda"""
    def load(path):
        if not os.path.exists(path):
            return {}
        with open(path) as f:
            return json.loads(f.read().strip() or "{}")
    try:
        now = load(paths.sys(ZEN_POLICIES))
        pack, mine = load(f"{paths.sys(top)}/distribution/policies.json").get("policies", {}), now.get("policies", {})
        url = "https://addons.mozilla.org/firefox/downloads/latest/bitwarden-password-manager/latest.xpi"
        # normal_installed: se puede desactivar
        ext = {BITWARDEN: {"installation_mode": "normal_installed", "install_url": url, "default_area": "navbar"}, **pack.get("ExtensionSettings", {}), **mine.get("ExtensionSettings", {})}
        new = {**now, "policies": {"OverrideFirstRunPage": "", "OverridePostUpdatePage": "", **pack, **mine, "ExtensionSettings": ext}}
    except (OSError, ValueError, AttributeError, TypeError):
        return []           # no se entiende o no se puede leer: no se toca
    return [] if new == now else [(ZEN_POLICIES, json.dumps(new, indent=2) + "\n")]


def zen_system(paths):
    """todo lo que falta de Zen fuera de la carpeta personal"""
    top = zen_dir(paths)
    return zen_loader(paths) + zen_policies(paths, top) if top else []


def zen_birth(paths, run):
    """el perfil donde van los colores y las apps web no existe hasta que Zen se abre: se abre una vez, sin ventana. False si no salió"""
    from .theme import zen_profile
    if zen_profile(paths):
        return True
    with tempfile.TemporaryDirectory() as d:
        run(["timeout", "40", "zen-browser", "--headless", "--screenshot", f"{d}/zen.png", "about:blank"])
    return bool(zen_profile(paths))


def setup(paths, j, chosen):
    """deja las apps puestas; todo pasa por el registro `j`, así que restaurar lo devuelve"""
    x, types, roles = paths.xdg, {}, {}
    for name in chosen & ROLE.keys():
        kind, entry, mimes = ROLE[name]
        roles[f"apps.{kind}"] = entry
        types.update({m: entry for m in mimes})
    settings.update(paths, **roles)
    if types:
        j.write(f"{x}/mimeapps.list", defaults(read(f"{x}/mimeapps.list"), types))
    if "strata" in chosen:
        path = f"{x}/strata/settings.toml"
        text = read(path)
        for k, v in (("theme", "mosaiku"), ("mode", "theme")):
            text, n = re.subn(rf'(?m)\A((?:(?!\[).*\n)*?){k}\s*=.*$', rf'\g<1>{k} = "{v}"', text, count=1)
            text = text if n else f'{k} = "{v}"\n' + text
        j.write(path, text)
    if "nvim" in chosen:
        j.write(f"{paths.home}/.local/share/applications/{EDIT}", "\n".join([
            "[Desktop Entry]", "Type=Application", "Name=Neovim", "Icon=nvim", f"Exec={paths.bin}/mosaiku edit %F", "Terminal=false", "NoDisplay=true",
            "Categories=Utility;TextEditor;", "MimeType=" + "".join(f"{m};" for m in ROLE["nvim"][2]), ""]))
        if not os.path.lexists(f"{x}/nvim"):
            j.copy(f"{REPO}/config/nvim/init.lua", f"{x}/nvim/init.lua", 0o644)
    if "kitty" in chosen and not os.path.lexists(f"{x}/kitty"):
        j.write(f"{x}/kitty/kitty.conf", "window_padding_width 12\ncursor_trail 1\n")
    if "tmux" in chosen:
        # arriba del todo: lo que la persona tenga debajo manda
        j.write(tmux_conf(paths), with_block(read(tmux_conf(paths)), TMUX, top=True))
    if "zsh" in chosen:
        j.write(f"{paths.home}/.zshrc", with_block(read(f"{paths.home}/.zshrc"), ZSHRC))
        if needs_shell(paths):
            j.login_shell(getpass.getuser(), shell_of(paths, getpass.getuser()), "/usr/bin/zsh")
    if "zen" in chosen:
        j.write(f"{paths.bin}/{BROWSER_OPEN}", BROWSER_OPEN_SCRIPT, 0o755)
        for f, t in zen_system(paths):
            j.root_write(f, t)
