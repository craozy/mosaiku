"""Las apps de cada día que ofrece el instalador: cuáles son, cómo quedan por defecto y su primera configuración."""
import getpass
import os
import re
import shutil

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
ZSHRC = '[ -r "$HOME/.local/share/mosaiku/app/config/zsh/mosaiku.zsh" ] && source "$HOME/.local/share/mosaiku/app/config/zsh/mosaiku.zsh"'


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
    if chosen - {"kitty", "zsh"}:
        out.append(("modify" if has(f"{x}/mimeapps.list") else "create", f"{x}/mimeapps.list"))
    if "strata" in chosen:
        out.append(("modify" if has(f"{x}/strata/settings.toml") else "create", f"{x}/strata"))
    if "nvim" in chosen:
        out += [("create", f"{paths.home}/.local/share/applications/{EDIT}"), *([] if has(f"{x}/nvim") else [("create", f"{x}/nvim")])]
    if "kitty" in chosen and not has(f"{x}/kitty"):
        out.append(("create", f"{x}/kitty"))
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
    if "zsh" in chosen:
        j.write(f"{paths.home}/.zshrc", with_block(read(f"{paths.home}/.zshrc"), ZSHRC))
        if needs_shell(paths):
            j.login_shell(getpass.getuser(), shell_of(paths, getpass.getuser()), "/usr/bin/zsh")
