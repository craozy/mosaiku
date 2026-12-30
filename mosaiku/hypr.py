"""Hyprland: genera lo que se cambia en Ajustes, lo aplica en vivo y traslada lo que la persona ya tenía."""
import gettext
import json
import os
import re
import subprocess
import tempfile
import sys
import time

from .paths import REPO
from .shellctl import spawn

KEYS = f"{REPO}/shell/keys.json"
MODS = ("SUPER", "CTRL", "ALT", "SHIFT")


def hyprctl(*a, timeout=5):
    try:
        r = subprocess.run(["hyprctl", *a], capture_output=True, text=True, timeout=timeout)
        return r.stdout.strip() if r.returncode == 0 else ""
    except (OSError, subprocess.TimeoutExpired):
        return ""


def ask(*a):
    try:
        return json.loads(hyprctl(*a, "-j") or "null")
    except ValueError:
        return None


def running():
    return bool(os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")) and bool(hyprctl("version"))


def q(v):
    """un valor de Python escrito en Lua"""
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(v)
    return '"' + str(v).replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def verify(path):
    """lo que Hyprland opina de una configuración, sin arrancarla: "config ok" o el error"""
    env = {k: v for k, v in os.environ.items() if k != "HYPRLAND_INSTANCE_SIGNATURE"}
    with tempfile.TemporaryDirectory() as d:
        # sin ella (con su, o desde una consola mínima) Hyprland se niega a mirar nada
        if not os.path.isdir(env.get("XDG_RUNTIME_DIR") or ""):
            env["XDG_RUNTIME_DIR"] = d
        try:
            r = subprocess.run(["Hyprland", "--config", path, "--verify-config"], capture_output=True, text=True, stdin=subprocess.DEVNULL, env=env, timeout=30)
        except (OSError, subprocess.TimeoutExpired) as e:
            return str(e)
    if "result:" in r.stdout:
        return r.stdout.split("result:")[-1].strip()
    # no llegó a mirarla: lo último que dijo, sin colores
    said = [x.strip() for x in re.sub(r"\x1b\[[0-9;]*m", "", r.stdout + r.stderr).split("\n") if x.strip()]
    return said[-1] if said else "Hyprland no contesta"


# ---------------------------------------------------------------- atajos
def keys():
    with open(KEYS) as f:
        return json.load(f)


def norm(combo):
    """SHIFT + super + r -> SUPER + SHIFT + R; "" si no es una combinación válida"""
    parts = [p.strip() for p in re.split(r"\s*\+\s*", combo.strip()) if p.strip()]
    if not parts:
        return ""
    *mods, key = parts
    mods = {{"CONTROL": "CTRL", "MOD": "SUPER", "WIN": "SUPER", "META": "SUPER"}.get(m.upper(), m.upper()) for m in mods}
    if not mods <= set(MODS) or key.upper() in MODS or not re.fullmatch(r"[A-Za-z0-9_:]+", key):
        return ""
    return " + ".join([m for m in MODS if m in mods] + [key.upper() if len(key) == 1 else key])


def bound(s):
    """los atajos con los cambios de la persona; "" = quitado"""
    out = []
    for k in keys():
        o = s.get("keys", {}).get(k["id"])
        out.append({**k, "keys": k["keys"] if o is None else norm(o) if o else "", "changed": o is not None})
    return out


def bind_lines(s):
    rows = ["mosaiku = mosaiku or {}",
            # cada monitor tiene su puesto por el nombre, apuntado en un archivo que también lee la interfaz (services/Hypr.qml):
            # el número que le da Hyprland cambia al apagarlo o reconectarlo, y sus ventanas quedarían en espacios a los que ya no se llega
            'local screens, slots = os.getenv("HOME") .. "/.local/state/mosaiku/screens", {}',
            'do local f = io.open(screens, "r"); if f then for n in f:lines() do if n ~= "" then slots[#slots + 1] = n end end f:close() end end',
            "local function slot(name)",
            "  for i, n in ipairs(slots) do if n == name then return i - 1 end end",
            "  local all, had = hl.get_monitors(), {}",
            "  for _, n in ipairs(slots) do had[n] = true end",
            "  table.sort(all, function(a, b) return a.id < b.id end)",
            "  for _, m in ipairs(all) do if not had[m.name] then slots[#slots + 1] = m.name end end",
            '  local f = io.open(screens, "w"); if f then f:write(table.concat(slots, "\\n") .. "\\n"); f:close() end',
            "  for i, n in ipairs(slots) do if n == name then return i - 1 end end",
            "  return 0",
            "end",
            "local function base() local m = hl.get_active_monitor(); return m and slot(m.name) * 10 or 0 end",
            "local function cur() local m = hl.get_active_monitor(); local w = m and m.active_workspace; local i = w and w.id and w.id - base() or 1; return (i < 1 or i > 10) and 1 or i end",
            "function mosaiku.go(i) hl.dispatch(hl.dsp.focus({ workspace = base() + i })) end",
            "function mosaiku.send(i) hl.dispatch(hl.dsp.window.move({ workspace = base() + i })) end",
            "function mosaiku.step(d) mosaiku.go(math.max(1, math.min(10, cur() + d))) end",
            # por código físico: en AZERTY y otros la fila de números no da cifras sin Mayús
            "for i = 1, 10 do",
            '  hl.bind("SUPER + code:" .. (9 + i), function() mosaiku.go(i) end)',
            '  hl.bind("SUPER + SHIFT + code:" .. (9 + i), function() mosaiku.send(i) end)',
            "end",
            'hl.bind("SUPER + mouse_down", function() mosaiku.step(1) end)',
            'hl.bind("SUPER + mouse_up", function() mosaiku.step(-1) end)',
            'hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true })',
            'hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })']
    media = []
    for k in bound(s):
        if not k["keys"]:
            continue
        do = k["do"]
        act = f"function() {do[4:]} end" if k.get("fn") else do[4:] if do.startswith("lua:") else f"hl.dsp.exec_cmd({q(do)})"
        opts = ", ".join(f"{n} = true" for n in ("locked", "repeat") if k.get(n)).replace("repeat =", "repeating =")
        line = f"hl.bind({q(k['keys'])}, {act}{', { ' + opts + ' }' if opts else ''})"
        rows.append(line)
        if k["group"] == "media" or k["id"] == "game":
            media.append(line)
    # modo juego: todas las teclas van al juego menos estas
    rows += ['hl.define_submap("game", function()', *("  " + m for m in media), "end)"]
    return rows


# ---------------------------------------------------------------- monitores
def monitors():
    """lo que hay enchufado y lo que admite"""
    out = []
    for m in ask("monitors", "all") or []:
        hw = m.get("hardwareDetails") or {}
        modes = []
        for t in m.get("availableModes", []):
            t = t.replace("Hz", "")
            if t not in modes:
                modes.append(t)
        out.append({"name": m["name"], "label": " ".join(x for x in (m.get("make", ""), m.get("model", "")) if x and x != "Unknown") or m["name"],
                    "enabled": not m.get("disabled"), "width": m["width"], "height": m["height"], "rate": round(m["refreshRate"], 2),
                    "x": m["x"], "y": m["y"], "scale": m["scale"] or 1, "transform": m["transform"], "modes": modes,
                    "can_hdr": bool(hw.get("hdr")), "can_vrr": bool(hw.get("vrrCapable")),
                    "hdr": m.get("colorManagementPreset", "").startswith("hdr"), "sdr": m.get("sdrBrightness", 1)})
    return out


VRR = {"off": 0, "on": 1, "games": 2}


def monitor_line(name, t):
    if t.get("enabled") is False:
        return f"hl.monitor({{ output = {q(name)}, disabled = true }})"
    d = {"output": name, "disabled": False, "mode": t.get("mode") or "preferred", "position": t.get("position") or "auto",
         "scale": str(t.get("scale") or 1), "transform": int(t.get("transform") or 0), "vrr": VRR.get(t.get("vrr"), 2)}
    if t.get("hdr"):
        d |= {"bitdepth": 10, "cm": "hdr", "sdrbrightness": round(1 + float(t.get("sdr", 40)) / 100, 2)}
    else:
        d |= {"cm": "srgb", "bitdepth": 8}
    return "hl.monitor({ " + ", ".join(f"{k} = {q(v)}" for k, v in d.items()) + " })"


# ---------------------------------------------------------------- ratón y teclado
INPUT = {"layout": "kb_layout", "variant": "kb_variant", "options": "kb_options", "repeat_rate": "repeat_rate", "repeat_delay": "repeat_delay",
         "sensitivity": "sensitivity", "accel": "accel_profile", "natural": "natural_scroll", "left": "left_handed", "scroll": "scroll_factor", "follow": "follow_mouse",
         "pad_natural": "touchpad.natural_scroll", "pad_tap": "touchpad.tap_to_click", "pad_typing": "touchpad.disable_while_typing"}


def input_now():
    """lo que usa Hyprland ahora mismo, con los nombres de Ajustes; {} sin sesión"""
    out = {}
    for k, name in INPUT.items():
        o = ask("getoption", "input:" + name.replace(".", ":"))
        v = next((o[t] for t in ("str", "int", "float", "bool") if t in o), None) if isinstance(o, dict) else None
        if v is not None:
            out[k] = "" if v == "[[EMPTY]]" else v
    return out


def layouts(lang="es", path="/usr/share/X11/xkb/rules/evdev.lst"):
    """las distribuciones de teclado del equipo, con el nombre en el idioma de la persona"""
    say = gettext.translation("xkeyboard-config", languages=[lang], fallback=True).gettext
    out, part = {"layouts": [], "variants": {}}, ""
    for ln in read(path).splitlines():
        if ln.startswith("!"):
            part = ln[1:].strip()
        elif part == "layout" and len(x := ln.split(None, 1)) == 2 and x[0] != "custom":
            out["layouts"].append([x[0], say(x[1].strip())])
        elif part == "variant" and (m := re.match(r"\s*(\S+)\s+(\w+):\s*(.+)", ln)):
            out["variants"].setdefault(m[2], []).append([m[1], say(m[3].strip())])
    out["layouts"].sort(key=lambda x: x[1].casefold())
    return out


def input_line(d):
    top, pad = [], []
    for k, v in d.items():
        name = INPUT.get(k)
        if name:
            (pad if "." in name else top).append(f"{name.split('.')[-1]} = {q(v)}")
    if pad:
        top.append("touchpad = { " + ", ".join(pad) + " }")
    return "hl.config({ input = { " + ", ".join(top) + " } })" if top else ""


def cursor_lines(c):
    """el puntero: el tema va por el entorno, que es de donde lo leen Hyprland al nacer y las apps"""
    out = [f"hl.config({{ cursor = {{ hide_on_key_press = {q(c['typing'])}, inactive_timeout = {int(c['idle'])} }}, misc = {{ middle_click_paste = {q(c['paste'])} }} }})"]
    if c["theme"]:
        out += [f'hl.env("XCURSOR_THEME", {q("Mosaiku" if c["theme"].startswith("auto:") else c["theme"])})', f'hl.env("XCURSOR_SIZE", "{int(c["size"])}")']
    return out


# ---------------------------------------------------------------- el archivo generado
def look_lines(s, c):
    rgb = lambda k: f'"rgb({c[k][1:]})"' if c.get(k) else '"rgb(888888)"'
    gap = int(s["gap"])
    out = [f"hl.config({{ general = {{ gaps_in = {gap // 2}, gaps_out = {gap}, float_gaps = {gap}, col = {{ active_border = {rgb('primary')}, inactive_border = {rgb('outline_variant')} }} }}, "
           f"decoration = {{ rounding = {int(s['round'])} }}, misc = {{ background_color = {rgb('surface')}, vrr = {VRR['games']} }} }})"]
    # en relieve las ventanas también tienen canto: una sombra dura, justo debajo
    if c.get("material") == "relief":
        out.append(f"hl.config({{ decoration = {{ shadow = {{ enabled = true, sharp = true, range = 1, render_power = 4, offset = {{ 0, 7 }}, color = {rgb('edge')}, color_inactive = {rgb('edge')} }} }} }})")
    # en brutal, contorno para todas y sombra dura en diagonal solo para la que se usa
    if c.get("material") == "brutal":
        out.append(f"hl.config({{ general = {{ col = {{ active_border = {rgb('edge')}, inactive_border = {rgb('edge')} }} }}, decoration = {{ shadow = {{ enabled = true, sharp = true, range = 1, render_power = 4, offset = {{ 7, 7 }}, color = {rgb('edge')}, color_inactive = \"rgba(00000000)\" }} }} }})")
    # el editor que usan git, sudoedit y los demás
    if s["apps"].get("editor") in ("mosaiku-nvim.desktop", "nvim.desktop"):
        out += ['hl.env("EDITOR", "nvim")', 'hl.env("VISUAL", "nvim")']
    if s["motion"] == "none":
        out.append("hl.config({ animations = { enabled = false } })")
    return out


def text(s, c):
    mons = [monitor_line(n, t) for n, t in s["monitors"].items() if isinstance(t, dict)]
    return "\n".join(["-- generado por Mosaiku desde Ajustes; se reescribe entero", *look_lines(s, c), *mons, *filter(None, [input_line(s["input"])]), *cursor_lines(s["cursor"]), *bind_lines(s), ""])


def write(paths, s):
    """escribe ~/.local/state/mosaiku/hypr.lua; True si cambió"""
    try:
        with open(paths.colors) as f:
            c = json.load(f)
    except (OSError, ValueError):
        c = {}
    new, path = text(s, c), f"{paths.state}/hypr.lua"
    try:
        with open(path) as f:
            if f.read() == new:
                return False
    except OSError:
        pass
    os.makedirs(paths.state, exist_ok=True)
    with open(path + ".tmp", "w") as f:
        f.write(new)
    os.replace(path + ".tmp", path)
    return True


def ours(paths):
    """¿la configuración en marcha es la nuestra?"""
    try:
        with open(f"{paths.hypr}/hyprland.lua") as f:
            return "mosaiku/hypr.lua" in f.read()
    except OSError:
        return False


def apply_live(paths, s, only_look=False):
    """en vivo: con nuestra configuración basta recargar; con la de la persona solo se tocan los colores del borde"""
    if not running():
        return ""
    if ours(paths):
        return hyprctl("reload")
    return ""


def try_monitors(setup):
    """pone los monitores sin guardar nada; devuelve el error o "" """
    for name, t in sorted(setup.items(), key=lambda kv: kv[1].get("enabled") is False):
        r = hyprctl("eval", monitor_line(name, t))
        if r != "ok":
            return (r or "Hyprland no respondió").split("\n")[0][:200]
    return ""


# Probar monitores: se aplica sin guardar y un vigilante aparte lo deshace si nadie confirma, aunque la interfaz se haya caído
def trial_mark(paths):
    return f"{paths.state}/monitors-trial"


def trial(paths, setup, wait=17):
    token, was = str(time.time_ns()), monitors()
    os.makedirs(paths.state, exist_ok=True)
    with open(trial_mark(paths), "w") as f:
        json.dump({"token": token, "was": was}, f)
    spawn([sys.executable, "-P", "-B", "-m", "mosaiku", "monitors-guard", token, str(wait)], env={**os.environ, "PYTHONPATH": REPO})
    err = try_monitors(setup)
    if err:
        trial_end(paths)
    return err


def trial_end(paths, keep=False, token=None):
    """cierra la prueba; sin keep, todo vuelve. Con token (el vigilante), solo si la prueba sigue siendo la suya"""
    mark = trial_mark(paths)
    try:
        t = json.loads(read(mark))
    except ValueError:
        t = {}
    if token and t.get("token") != token:
        return
    try:
        os.remove(mark)
    except OSError:
        pass
    if keep:
        return
    # recargar devuelve lo guardado; lo que aun así no quede como estaba se pone a mano
    hyprctl("reload")
    same_ = ("enabled", "width", "height", "x", "y", "scale", "transform")
    if t.get("was"):
        time.sleep(.6)
        now = {m["name"]: m for m in monitors()}
        for m in t["was"]:
            n = now.get(m["name"])
            if n and any(n[k] != m[k] for k in same_):
                hyprctl("eval", monitor_line(m["name"], {"enabled": m["enabled"], "mode": f"{m['width']}x{m['height']}@{m['rate']}", "position": f"{m['x']}x{m['y']}",
                                                         "scale": m["scale"], "transform": m["transform"], "hdr": m["hdr"], "sdr": round((m["sdr"] - 1) * 100)}))


def trial_guard(paths, token, wait):
    time.sleep(float(wait))
    trial_end(paths, token=token)


# ---------------------------------------------------------------- traslado
def read(path):
    try:
        with open(path, errors="replace") as f:
            return f.read()
    except OSError:
        return ""


def sources(top):
    """los .lua y .conf de una configuración, en orden"""
    out = []
    for d, dirs, fs in os.walk(top, followlinks=True):
        dirs.sort()
        out += [os.path.join(d, f) for f in sorted(fs) if f.endswith((".lua", ".conf"))]
        if len(out) > 200:
            break
    return out


def calls(text, name):
    """las llamadas hl.name({...}) o hl.name("...", ...) enteras de un texto Lua, sin las comentadas"""
    out, text = [], re.sub(r"(?m)^\s*--.*$", "", re.sub(r"(?s)--\[\[.*?\]\]", "", text))
    for m in re.finditer(rf"\bhl\.{name}\s*\(", text):
        depth, i, quote = 1, m.end(), ""
        while i < len(text) and depth:
            ch = text[i]
            if quote:
                if ch == "\\":
                    i += 1
                elif ch == quote:
                    quote = ""
            elif ch in "\"'":
                quote = ch
            elif ch in "({[":
                depth += 1
            elif ch in ")}]":
                depth -= 1
            i += 1
        out.append(text[m.start():i])
    return out


def carry(paths):
    """lo que se lleva de la configuración anterior: (texto de carried.lua, avisos, {terminal, files, browser})"""
    top, warn, apps = paths.hypr, [], {}
    lines, var = [], {}
    texts = {p: read(p) for p in sources(top)}
    for t in texts.values():
        for m in re.finditer(r'(?m)^\s*(?:local\s+)?([A-Za-z_]\w*)\s*=\s*("[^"\n]*"|\'[^\'\n]*\'|-?\d+(?:\.\d+)?|[A-Za-z_]\w*)\s*(?:--.*)?$', t):
            var.setdefault(m[1], m[2])
    # monitores y entorno: las llamadas tal cual, con las variables que usan
    body = []
    for p, t in texts.items():
        if p.endswith(".lua"):
            body += calls(t, "monitor") + [x for x in calls(t, "env") if re.search(r"NVIDIA|GBM|LIBVA|AQ_|WLR_|GLX|CURSOR", x)] + calls(t, "gesture")
    used, busy = [], set()

    def need(src):
        for w in re.findall(r"\b[A-Za-z_]\w*\b", re.sub(r'"[^"]*"', "", src)):
            if w in var and w not in used and w not in busy:
                busy.add(w)         # «local hl = hl» y otras vueltas en redondo
                need(var[w])
                used.append(w)
    for b in body:
        need(b)
    # un monitor puesto con cálculos o en un bucle no se puede copiar suelto: valen los de ahora mismo
    bare = lambda b: set(re.findall(r"(?<![.\w])[A-Za-z_]\w*\b(?!\s*=[^=])", re.sub(r"\"[^\"]*\"|'[^']*'", "", b))) - {"hl", "true", "false", "nil"} - set(var)
    if any("hl.monitor" in b and bare(b) for b in body) and (now := monitors()):
        body = [b for b in body if "hl.monitor" not in b]
    else:
        now = None
    # cada una por su cuenta: si una falla, las demás y el teclado siguen
    lines += [f"local {w} = {var[w]}" for w in used] + [f"pcall(function() {b} end)" for b in body]
    if not any("hl.gesture" in b for b in body):
        lines.append('hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })')
    if not any("hl.monitor" in b for b in body):
        for m in now or monitors():
            lines.append(monitor_line(m["name"], {"mode": f"{m['width']}x{m['height']}@{m['rate']}", "position": f"{m['x']}x{m['y']}", "scale": m["scale"], "transform": m["transform"], "vrr": "off"}))
    # teclado: lo que Hyprland dice que usa; si no hay sesión, lo que pone el archivo
    kb = {}
    for k in ("kb_layout", "kb_variant", "kb_options", "kb_model"):
        o = ask("getoption", "input:" + k) if running() else None
        v = (o or {}).get("str", "")
        if not o:
            m = next((m for t in texts.values() for m in [re.search(rf"(?m)^(?!\s*--).*?\b{k}\s*=\s*([\"']?)([^\"'\n,#}}]+)", t)] if m), None)
            v = m[2].strip() if m else ""
            if m and not m[1] and v in var:
                v = var[v].strip("\"'")
        if v and v != "[[EMPTY]]":
            kb[k] = v
    if kb:
        lines.append("hl.config({ input = { " + ", ".join(f"{k} = {q(v)}" for k, v in kb.items()) + " } })")
    for key, names in (("terminal", ("TERMINAL", "terminal", "term")), ("files", ("FILE_MANAGER", "fileManager", "file_manager")), ("browser", ("BROWSER", "browser"))):
        v = next((var[n].strip("\"'") for n in names if n in var and var[n][:1] in "\"'"), "")
        if v:
            apps[key] = v
    n = sum(len(calls(t, "window_rule")) for t in texts.values())
    if n:
        warn.append(("rules", n))
    warn += clashes(texts)
    head = "-- trasladado de tu configuración anterior al instalar Mosaiku (monitores, teclado, gráfica y gestos)\n"
    return head + "\n".join(lines) + "\n", warn, apps


def clashes(texts):
    """atajos que ya usabas y que con Mosaiku hacen otra cosa"""
    new = {norm(k["keys"]): k for k in keys()}
    out, seen = [], set()
    for t in texts.values():
        mod = next((m[1] for m in [re.search(r'mainMod\s*=\s*"(\w+)"', t)] if m), "SUPER")
        for c in calls(t, "bind"):
            m = re.match(r'hl\.bind\s*\(\s*(?:(?:mainMod|M|mod)\s*\.\.\s*)?"\s*\+?\s*([^"]+?)\s*"\s*,\s*(.*)', c, re.S)
            if not m:
                continue
            combo = norm((mod + " + " if re.match(r"hl\.bind\s*\(\s*(mainMod|M|mod)\b", c) else "") + m[1].strip(" +"))
            if combo in new and new[combo]["group"] != "media" and combo not in seen and not same(new[combo]["do"], m[2]):
                seen.add(combo)
                out.append(("key", combo, new[combo]["id"]))
    return out


def same(ours_, theirs):
    """¿hacen lo mismo? misma función de Hyprland y misma dirección"""
    fn = lambda x: re.findall(r"hl\.dsp\.[\w.]+", x)[:1]
    way = lambda x: [d[0] for d in re.findall(r'direction\s*=\s*"(\w+)"', x)]
    return bool(fn(ours_)) and fn(ours_) == fn(theirs) and way(ours_) == way(theirs) and ("maximized" in ours_) == ("mode = 1" in theirs or "maximized" in theirs)
