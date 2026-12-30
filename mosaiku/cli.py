"""mosaiku: instalar, volver atrás y manejar el escritorio.

  mosaiku install [--yes] [--dry-run] [--no-animation] [--keep-hyprland] [--greeter] [--light] [--extras a,b] [--apps a,b]
  mosaiku update | restore | uninstall | status
  mosaiku start | stop | restart | session

  mosaiku launcher | panel [pestaña] | notifs | settings [página] | wall | clip | overview | dock | media | widgets | welcome | news
  mosaiku theme [imagen] [--light|--dark] [--palette nombre] [--scheme expressive|tonal] [--tone duo|original] [--material flat|relief|brutal]
  mosaiku shot area|window|full|edit    mosaiku rec [area|full] [mute]    mosaiku capture | pick | ocr | qr
  mosaiku vol +5|-5|mute|micmute    mosaiku bright +5|-5|N    mosaiku night | noise | camera | awake | game [on|off|toggle]
  mosaiku lock    mosaiku power [off|reboot|sleep|logout]    mosaiku open terminal|files|browser|editor|tmux
  mosaiku upgrade    mosaiku profile NOMBRE    mosaiku export [archivo]    mosaiku import archivo.mosaiku | --undo
  mosaiku webapp add ejemplo.com [nombre] | list | open | rename | remove
  mosaiku greeter preview|reset|direct on|off    mosaiku walls    mosaiku add-walls https://github.com/…
"""
import json
import os
import subprocess
import sys

from . import actions, cursors, hypr, i18n, journal, pkg, scenes, settings, share, shellctl, system, terminal, theme, tools, wallhaven, webapps
from .apps import APPS
from .i18n import T
from .paths import REPO, Paths
from .plan import EXTRAS, Options

IPC = {"launcher": "launcher", "panel": "panel", "notifs": "notifs", "settings": "settings", "wall": "wall", "clip": "clip", "overview": "overview", "dock": "dock",
       "media": "media", "widgets": "widgets", "welcome": "welcome", "news": "news", "capture": "capture", "awake": "awake", "game": "game", "calendar": "calendar", "timer": "timer", "unlocked": "unlocked", "profile": "profile"}


def flag(args, name, value=False):
    if name in args:
        i = args.index(name)
        if value:
            v = args[i + 1] if i + 1 < len(args) else ""
            del args[i:i + 2]
            return v
        del args[i]
        return True
    return "" if value else False


def install(p, args, update=False):
    from . import tui
    yes, dry, still, keep, greet, light, extras, nopk = (flag(args, "--yes"), flag(args, "--dry-run"), flag(args, "--no-animation"), flag(args, "--keep-hyprland"),
                                                         flag(args, "--greeter"), flag(args, "--light"), flag(args, "--extras", True), flag(args, "--skip-packages"))
    offline, apps_ = flag(args, "--no-classics"), flag(args, "--apps", True)
    if not dry and not yes and not (sys.stdin.isatty() and sys.stdout.isatty()):
        print(T("Ábrelo en una terminal, o usa --yes para instalar sin preguntas."))
        return 1
    if update and os.path.realpath(REPO) == os.path.realpath(p.app):
        # la orden instalada se copiaría a sí misma: lo nuevo está en la carpeta desde la que se instaló
        d = actions.source(p)
        if not d:
            print(T("No se encuentra la carpeta de Mosaiku. Descárgala y ejecuta ./install.sh en ella."))
            return 1
        sys.stdout.flush()
        os.execvpe(sys.executable, [sys.executable, "-P", "-m", "mosaiku", "update", *sys.argv[2:]], {**os.environ, "PYTHONPATH": d})
    was = actions.installed_version(p)
    o = Options(p)
    if was:
        s = settings.load(p)
        o.hypr = "new" if hypr.ours(p) else "keep"
        o.light, o.terminal, o.wall = s["light"], "kitty" not in s["apps_off"], "builtin"
        from .greeter import SESSION, current
        o.greeter = SESSION in current(p)[0]
        o.extras = {k for k, (pk, aur, _) in EXTRAS.items() if all(x in o.have for x in pk + aur)}
        # estos dos, además de paquetes, encienden cosas: tener el paquete no es haberlos elegido
        o.extras -= {k for k, on in (("noise", s["noise"]["on"]), ("camera", os.path.exists(p.sys("/etc/modules-load.d/mosaiku-camera.conf")))) if not on}
    asked = actions.chosen(p)
    if apps_:
        o.apps = set(apps_.split(",")) & set(APPS)
    elif asked is not None or was and (update or yes):
        o.apps = asked or set()       # al actualizar sin preguntas no se añade nada que no se eligiera
    if keep:
        o.hypr = "keep"
    o.greeter = o.greeter or greet
    o.light = o.light or light
    o.classics = not offline
    if extras:
        o.extras = set(extras.split(",")) & set(EXTRAS)
    checks = system.checks(p)
    if nopk:
        checks = [c for c in checks if c[0] != "stop" or "root" in c[1]]
    stop = [c for c in checks if c[0] == "stop"]
    if not (yes or dry or update):
        g = tui.Guide(o, checks, was, actions.version(), motion=not still)
        r = g.show()
        if r == "exit":
            return 0
        if r == "restore":
            return restore(p, [])
    elif stop:
        tui.lines([(c[0], c[1] + ". " + c[2]) for c in stop])
        return 1
    if dry:
        print(T("Paquetes por instalar: %1", ", ".join(x + ("*" if a else "") for x, a in o.missing()) or "-"))
        for what, path in o.files():
            print(f"  {({'create': T('crear'), 'replace': T('reemplazar'), 'modify': T('modificar')})[what]:<12}{path.replace(p.home, '~')}")
        for w in o.warnings():
            print("  ! " + w)
        print(T("No se ha cambiado nada."))
        return 0
    ins = actions.Install(o, skip_packages=nopk, ask=None if yes else tui.ask)
    with tui.Progress(T("actualizando") if was else T("instalando")) as pr:
        try:
            ok = ins.go(pr.step)
        except KeyboardInterrupt:
            ok = False
            ins.failed.append((T("Interrumpido"), True, ""))
    print()
    opt = [(n, w) for n, core, w in ins.failed if not core]
    if not ok:
        name, _, why = next(x for x in reversed(ins.failed) if x[1])
        tui.lines([("stop", T("No se pudo terminar: %1", name) + (f". {why}" if why else ""))])
        if ins.j and not yes and tui.ask(T("¿Dejarlo todo como estaba?")):
            actions.restore(p)
            tui.lines([("ok", T("Todo está como antes."))])
        elif ins.j:
            tui.lines([("", T("Puedes volver a intentarlo con «%1» o deshacerlo con «mosaiku restore».", "./install.sh"))])
        return 1
    done = [("ok", T("Mosaiku %1 está listo", actions.version(p.app)))]
    done += [("warn", T("%1 no quedó: %2", n, w)) for n, w in opt]
    done += [("", s) for s in ins.todo]
    live = hypr.running()
    if o.hypr == "new" and not live:
        done.append(("", T("Cierra la sesión y entra en Hyprland: Mosaiku arranca con ella.") if system.greeter_on() else
                     T("Para entrar, escribe en la consola: %1", "start-hyprland")))
    done.append(("", T("Atajos para empezar: Super+Espacio apps, Super+D panel, Super+Tab ventanas, Super+K todos.")))
    tui.lines(done)
    if live and not nopk:
        if was and shellctl.pids(p):
            hypr.apply_live(p, settings.load(p))
            shellctl.stop(p, back=False)
            shellctl.start(p)
        elif not was and not yes and tui.ask(T("¿Entrar ahora en Mosaiku?")):
            hypr.apply_live(p, settings.load(p))
            session(p)
    return 0


def restore(p, args, forget=False):
    from . import tui
    if not journal.journals(p) and not any(map(os.path.isdir, (p.app, *((p.data, p.conf) if forget else ())))):
        print(T("No hay nada que restaurar."))
        return 0
    if "--yes" not in args:
        print(T("Vuelve la configuración que tenías antes de Mosaiku.") + (" " + T("También se borran tus ajustes, tus notas y las copias.") if forget else " " + T("Tus ajustes de Mosaiku se guardan por si vuelves.")))
        if not tui.ask(T("¿Seguir?")):
            return 0
    pk = actions.brought(p)
    T("¿Seguir?")       # carga los textos: el programa que los trae está a punto de borrarse
    rep = actions.restore(p, forget=forget)
    if rep.failed:
        tui.lines([("stop", T("Algo no se pudo devolver; está dicho arriba. Vuelve a intentarlo: es seguro."))])
        return 1
    tui.lines([("ok", T("Todo está como antes: %1 devueltos, %2 quitados", len(rep.restored), len(rep.removed)))])
    for src, dst in rep.edited:
        tui.lines([("", T("%1 lo habías cambiado; tu versión está en %2", src.replace(p.home, "~"), dst.replace(p.home, "~")))])
    pk = [x for x in pk if x in system.packages()] if pk and "--quiet" not in args else []
    if pk:
        tui.lines([("", T("Los paquetes se quedan. Si no los usas: %1", "sudo pacman -Rs " + " ".join(pk)))])
    return 0


def session(p):
    """al empezar Hyprland"""
    s = settings.load(p)
    if not os.path.exists(p.colors):
        try:
            theme.apply(p)
        except theme.ThemeError as e:
            print(e, file=sys.stderr)
    else:
        theme.refresh(p)
    hypr.write(p, s)
    if tools.have("wl-paste", "cliphist") and not any("cliphist" in " ".join(c) for _, c in shellctl.procs("wl-paste")):
        for t in ("text", "image"):
            shellctl.spawn(["wl-paste", "--type", t, "--watch", "cliphist", "store"])
    if s["night"]["on"]:
        tools.night(p, "apply")
    cursors.apply(p, s)
    # al encender, detrás del bloqueo: descubre el escritorio él, y la bienvenida suena al entrar
    shut = hypr.hyprctl("locked") == "true"
    theme.sync_intro(p)
    if not shellctl.start(p, intro="lock" if shut else "1"):
        return 1
    if not shut:
        shellctl.ipc(p, "sound", "inicio")
    return 0


def do_theme(p, args):
    ch = {}
    if flag(args, "--light"):
        ch["light"] = True
    if flag(args, "--dark"):
        ch["light"] = False
    for k in ("palette", "scheme", "tone", "material"):
        v = flag(args, "--" + k, True)
        if v:
            ch[k] = v
    try:
        r = theme.apply(p, args[0] if args else None, **ch)
    except theme.ThemeError as e:
        print(json.dumps({"error": str(e)}))
        return 1
    hypr.write(p, settings.load(p))
    hypr.apply_live(p, settings.load(p))
    if settings.load(p)["cursor"]["theme"].startswith(cursors.AUTO):       # tarda un par de segundos: aparte
        shellctl.spawn([sys.executable, "-P", "-B", "-m", "mosaiku", "cursors", "tint"], env={**os.environ, "PYTHONPATH": REPO})
    print(json.dumps({"image": r["image"], "source": r["source"]}))
    return 0


def preview(p, args):
    """la paleta que daría una imagen, sin aplicar nada"""
    s = settings.load(p)
    for a in args[1:]:
        k, _, v = a.partition("=")
        s[k] = {"true": True, "false": False}.get(v, v)
    try:
        c = theme.roles(theme.still(p, theme.night(args[0], s["light"])), s)
        c = theme.dress(c, s)
        print(json.dumps({k: c[k] for k in ("primary", "primary_container", "secondary", "secondary_container", "tertiary", "tertiary_container", "surface_container")}))
    except theme.ThemeError as e:
        print(json.dumps({"error": str(e)}))
    return 0


def still(p, args):
    try:
        print(theme.still(p, args[0]))
    except (theme.ThemeError, OSError, IndexError):
        return 1
    return 0


def status(p):
    v = actions.installed_version(p)
    s = settings.load(p)
    rows = [("ok" if v else "warn", T("Mosaiku %1", v) if v else T("Mosaiku no está instalado")),
            ("ok" if shellctl.pids(p) else "warn", T("La interfaz está en marcha") if shellctl.pids(p) else T("La interfaz está parada")),
            ("ok", T("Configuración de Hyprland: %1", T("la de Mosaiku") if hypr.ours(p) else T("la tuya"))),
            ("ok", T("Fondo: %1", s["wall"].replace(p.home, "~") or "-")),
            ("ok" if journal.installed(p) else "", T("Se puede volver a la configuración anterior") if journal.installed(p) else T("No hay copia de una configuración anterior"))]
    from . import tui
    tui.lines(rows)
    return 0


# si el bloqueo se cae, Hyprland deja la sesión cerrada y sin nada que la abra: se vuelve a levantar. 10 = PAM dijo que sí; 3 = ya hay otro bloqueo
LOCK = """n=0
while [ $n -lt 8 ]; do
  s=$(date +%s); quickshell -p "$1"; r=$?
  [ $r = 10 ] && exit 0
  [ -z "$3" ] && [ $r = 3 ] && hyprctl locked | grep -q true && exit 0
  [ $(($(date +%s) - s)) -gt 60 ] && n=0
  n=$((n + 1)); sleep .3
done
# al encender aún no hay nada abierto: mejor volver a la pantalla de acceso que quedarse fuera
[ -n "$3" ] && hyprctl dispatch 'hl.dsp.exit()'
notify-send -u critical Mosaiku "$2"
"""


def lock(p, args):
    qml, see, boot = f"{p.app}/shell/lock.qml", "preview" in args, "boot" in args
    if not see and any(qml in c and b"MOSAIKU_PREVIEW=1" not in tools.read_bytes(f"/proc/{i}/environ") for n in ("quickshell", ".quickshell-wra") for i, c in shellctl.procs(n)):
        return 0
    env = {**os.environ, **shellctl.SLIM, "QT_QPA_PLATFORM": "wayland", "MOSAIKU_PREVIEW": "1" if see else "", "MOSAIKU_BOOT": "1" if boot else ""}
    os.makedirs(p.state, exist_ok=True)
    relock = lambda: hypr.hyprctl("eval", "hl.config({ misc = { allow_session_lock_restore = true } })")
    if not see and not boot:
        relock()
    with open(f"{p.state}/lock.log", "a" if see else "w") as log:
        subprocess.Popen(["quickshell", "-p", qml] if see else ["sh", "-c", LOCK, "sh", qml, T("La pantalla de bloqueo no funciona"), "1" if boot else ""],
                         stdin=subprocess.DEVNULL, stdout=log, stderr=log, start_new_session=True, env=env)
    if boot:
        relock()        # después: Hyprland está arrancando y aún no contesta
    return 0


def greeter_cmd(p, args):
    from . import greeter
    from .greeter import SHARE
    if args[:1] == ["direct"] and args[1:] in (["on"], ["off"]):
        import getpass
        on = args[1] == "on"
        try:
            ok = greeter.boot(p, journal.Journal(p, "runtime"), getpass.getuser(), on)
        except (OSError, subprocess.CalledProcessError) as e:
            print(T("No se pudo cambiar el arranque: %1", e), file=sys.stderr)
            return 1
        if not ok:
            print(T("Antes hay que instalar la pantalla de acceso: «mosaiku install --greeter»"), file=sys.stderr)
            return 1
        settings.update(p, lock__boot=on)
        print(T("Al encender, tu sesión arrancará ya cargada y bloqueada.") if on else T("Al encender saldrá la pantalla de acceso."))
        return 0
    if args[:1] == ["reset"]:
        return subprocess.run(["sudo", "rm", "-f", f"{theme.GREETER}/run/fails"]).returncode
    if args[:1] == ["preview"]:
        q = f"{SHARE}/greeter" if os.path.isdir(f"{SHARE}/greeter") else f"{p.app}/greeter"
        d = theme.GREETER
        if not os.path.exists(d + "/theme/colors.json"):        # sin instalar: con los colores y el fondo de ahora
            d = f"{p.cache}/greeter"
            os.makedirs(d + "/theme", exist_ok=True)
            try:
                theme.sync_greeter(p, json.loads(tools.read(p.colors)), settings.load(p), json.loads(tools.read(f"{p.state}/wall.json"))["image"], d + "/theme")
            except (ValueError, KeyError):
                pass
        subprocess.Popen(["quickshell", "-p", q], env={**os.environ, "QT_QPA_PLATFORM": "wayland", "MOSAIKU_PREVIEW": "1", "MOSAIKU_GREETER": d}, start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return 0
    return 2


def main(argv=None):
    args = list(sys.argv[1:] if argv is None else argv)
    p = Paths()
    s = {}
    try:
        s = settings.load(p)
    except OSError:
        pass
    i18n.pick(s.get("lang", "auto") if os.path.exists(p.settings) else "auto")
    cmd = args.pop(0) if args else "help"
    if cmd in ("help", "-h", "--help"):
        print(__doc__)
        return 0
    if cmd == "version":
        print(actions.version())
        return 0
    if cmd in ("install", "update"):
        return install(p, args, cmd == "update")
    if cmd in ("restore", "uninstall"):
        return restore(p, args, cmd == "uninstall")
    if cmd in IPC:
        ok, r = shellctl.ipc(p, IPC[cmd], " ".join(args))
        if not ok:
            print(T("La interfaz no está en marcha: «mosaiku start»"), file=sys.stderr)
        return 0 if ok else 1
    simple = {"start": lambda: 0 if shellctl.start(p) else 1, "stop": lambda: shellctl.stop(p) or 0, "session": lambda: session(p), "status": lambda: status(p),
              "restart": lambda: (shellctl.stop(p, back=False), 0 if shellctl.start(p) else 1)[1], "lock": lambda: lock(p, args), "theme": lambda: do_theme(p, args),
              "shot": lambda: tools.shot(p, *args[:1]), "rec": lambda: tools.rec(p, *args[:2]), "ocr": lambda: tools.ocr(p, *args[:1]), "qr": lambda: tools.qr(p, *args[:1]), "pick": lambda: tools.pick(p),
              "vol": lambda: tools.vol(p, *args[:1]), "bright": lambda: tools.bright(p, *args[:2]), "night": lambda: tools.night(p, *args[:1]), "noise": lambda: tools.noise(p, *args[:1]),
              "noise-test": lambda: tools.noise_test(p), "camera": lambda: tools.camera(p, *args[:1]), "open": lambda: tools.open_(p, *args[:1]), "edit": lambda: tools.edit(p, args), "power": lambda: tools.power(p, args[0]) if args else 0 if shellctl.ipc(p, "powermenu", "")[0] else 1,
              "term": lambda: tools.term(p, *args) if args and args[0] in ("restore", "update", "upgrade", "status", "greeter") else 2,
              "greeter": lambda: greeter_cmd(p, args),
              "walls": lambda: (os.makedirs(p.walls, exist_ok=True), actions.classics(p, print))[1] and 1 or 0,
              # para la interfaz
              "preview": lambda: preview(p, args), "still": lambda: still(p, args), "updates": lambda: tools.updates(p), "weather": lambda: tools.weather(p, " ".join(args)), "lyrics": lambda: tools.lyrics(p, *args[:3]),
              "wallhaven": lambda: wallhaven.get(p, *args[1:3]) if args[:1] == ["get"] else wallhaven.search(p, *args[1:4]),
              "terminal": lambda: terminal.show(p, settings.load(p)) if args == ["show"] else terminal.apply(p, settings.load(p)),
              "add-walls": lambda: tools.add_walls(p, *args[:1]),
              "webapp": lambda: webapps.main(p, args), "export": lambda: share.main(p, "export", args), "import": lambda: share.main(p, "import", args), "release": lambda: tools.release(p, "--now" in args), "upgrade": lambda: tools.upgrade(p),
              "scene": lambda: scenes.main(p, args), "keep-wall": lambda: tools.keep_wall(p, *args[:2]), "adapt-wall": lambda: tools.adapt_wall(p, *args[:2]), "drop-wall": lambda: tools.drop_wall(p, *args[:1]),
              "cursors": lambda: cursors.main(p, args),
              "tmux-keys": lambda: tools.tmux_keys(p), "pkg": lambda: pkg.main(args),
              "apps": lambda: tools.apps_list(p), "activity": lambda: tools.activity(p), "launch": lambda: tools.launch(" ".join(args)) or 0,
              "monitors": lambda: print(json.dumps(hypr.monitors())) or 0, "try-monitors": lambda: print(json.dumps({"error": hypr.trial(p, json.loads(args[0]))})) or 0,
              "keep-monitors": lambda: hypr.trial_end(p, keep=True), "revert-monitors": lambda: hypr.trial_end(p), "monitors-guard": lambda: hypr.trial_guard(p, *args[:2]),
              "input": lambda: print(json.dumps(hypr.input_now())) or 0, "layouts": lambda: print(json.dumps(hypr.layouts(i18n.LANG), ensure_ascii=False)) or 0,
              "hypr": lambda: (hypr.write(p, settings.load(p)), hypr.apply_live(p, settings.load(p)), theme.resync(p), 0)[3], "ours": lambda: print(json.dumps(hypr.ours(p))) or 0,
              "keys": lambda: print(json.dumps(hypr.bound(settings.load(p)), ensure_ascii=False)) or 0, "norm": lambda: print(hypr.norm(" ".join(args))) or 0,
              "find-wall": lambda: print(actions.current_wallpaper(p) or "") or 0}
    if cmd not in simple:
        print(__doc__)
        return 2
    try:
        return simple[cmd]() or 0
    except TypeError as e:
        if "argument" in str(e):
            print(__doc__)
            return 2
        raise
    except KeyboardInterrupt:
        return 130
