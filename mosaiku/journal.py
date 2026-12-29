"""Registro de cambios: todo lo que Mosaiku toca fuera de sus carpetas pasa por aquí y se puede deshacer.

Antes de cada cambio se guarda el original y se anota una línea en journal.jsonl; después se aplica. Para deshacer
se recorren las anotaciones de la más nueva a la más vieja: la última en aplicarse dice cómo estaba todo al principio. Por eso restaurar no
depende de si la instalación terminó, ni de cuántas hubo, y se puede repetir.
"""
import hashlib
import json
import os
import re
import shutil
import stat
import subprocess
import time


def sha(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def kind(path):
    try:
        m = os.lstat(path).st_mode
    except (FileNotFoundError, NotADirectoryError):
        return None
    return "link" if stat.S_ISLNK(m) else "dir" if stat.S_ISDIR(m) else "file"


def sudo(cmd, data=None):
    subprocess.run(["sudo", *cmd], input=data.encode() if isinstance(data, str) else data, check=True)


def user_run(cmd):
    try:
        return subprocess.run(cmd, capture_output=True).returncode == 0
    except OSError:
        return False


def wipe(path):
    k = kind(path)
    if k == "dir":
        shutil.rmtree(path)
    elif k:
        os.remove(path)


def swap(new, path):
    """pone `new` en el sitio de `path` de golpe: quien mire ve lo de antes o lo de después, nunca un trozo"""
    old = path + OLD
    wipe(old)
    try:
        if os.path.lexists(path):
            os.rename(path, old)
        os.rename(new, path)
    except BaseException:
        mend(path)
        raise
    wipe(old)


def mend(path):
    """si un corte pilló a `swap` entre medias, vuelve lo de antes"""
    if os.path.lexists(path + OLD) and not os.path.lexists(path):
        os.rename(path + OLD, path)


def settle(path):
    """que la copia esté en el disco de verdad antes de anotarla: tras un apagón no sirve de nada una copia vacía"""
    for f in [path] if os.path.isfile(path) else [os.path.join(d, n) for d, _, fs in os.walk(path) for n in fs]:
        if not os.path.islink(f):
            fd = os.open(f, os.O_RDONLY)
            try:
                os.fsync(fd)
            finally:
                os.close(fd)


def same(path, data, mode=None):
    """ya está así: ni se escribe ni se guarda otra copia. Si lo puso Mosaiku, lo cuenta el registro que lo hizo; si no, es de la persona"""
    raw = data.encode(errors="surrogateescape") if isinstance(data, str) else data
    try:
        st = os.lstat(path)
        if not stat.S_ISREG(st.st_mode) or st.st_size != len(raw) or mode is not None and stat.S_IMODE(st.st_mode) != mode:
            return False
        with open(path, "rb") as f:
            return f.read() == raw
    except OSError:
        return False


NEW, OLD = ".mosaiku-nuevo", ".mosaiku-viejo"


class Journal:
    """kind "install": una carpeta por instalación. "runtime": una sola, para los cambios del día a día."""
    last = 0        # la última hora anotada: el orden no puede depender de que el reloj no se atrase

    def __init__(self, paths, what="install", root_run=sudo):
        self.p, self.root_run = paths, root_run
        name = "runtime" if what == "runtime" else time.strftime("%Y-%m-%d_%H%M%S")
        self.dir = f"{paths.installs}/{name}"
        if what == "runtime" and os.path.exists(f"{self.dir}/restored"):
            os.rename(self.dir, f"{self.dir}-{time.time_ns()}")
        n = 1
        while what != "runtime" and os.path.exists(self.dir):
            n += 1
            self.dir = f"{paths.installs}/{name}-{n:03d}"
        os.makedirs(f"{self.dir}/files", exist_ok=True)
        self.file = f"{self.dir}/journal.jsonl"
        Journal.last = max([Journal.last, *(e.get("t", e.get("start", 0)) for _, _, es in journals(paths) for e in es)])
        if not os.path.exists(self.file):
            with open(self.file, "w") as f:
                f.write(json.dumps({"start": self.tick(), "kind": what}) + "\n")
        es = entries(self.dir)
        self.seen = {e["path"]: e for e in es if "path" in e and not e.get("undone")}
        self.keys = {e["key"][1] for e in es if "key" in e}
        self.n = max([0, *(e["n"] for e in es if "n" in e)])

    @staticmethod
    def tick():
        Journal.last = max(time.time_ns(), Journal.last + 1)
        return Journal.last

    # ---- anotar
    def _line(self, d):
        line(self.dir, d)

    def note(self, act, path, root=False, generated=False):
        """guarda cómo está `path` ahora y lo anota; solo la primera vez que este registro lo ve"""
        old = self.seen.get(path)
        if old:
            return old
        self.n += 1
        e = {"n": self.n, "t": self.tick(), "act": act, "path": path, "was": kind(path), "root": root, "generated": generated}
        # las carpetas que habrá que crear, para quitarlas si quedan vacías
        d, new = os.path.dirname(path), []
        while d and not os.path.lexists(d):
            new.append(d)
            d = os.path.dirname(d)
        e["mkdirs"] = new
        if root and e["was"]:
            st = os.lstat(path)
            e["own"] = f"{st.st_uid}:{st.st_gid}"
        if e["was"] == "link":
            e["target"] = os.readlink(path)
        elif e["was"]:
            e["saved"] = f"{self.n:05d}"
            dst = f"{self.dir}/files/{e['saved']}"
            wipe(dst)
            if e["was"] == "dir":
                shutil.copytree(path, dst, symlinks=True)
            else:
                shutil.copy2(path, dst)
            settle(dst)
        self._line(e)
        self.seen[path] = e
        return e

    def _done(self, path, sums):
        """la huella de lo que se dejó puesto, para saber luego si alguien lo editó"""
        e = self.seen[path]
        if e.get("generated") and "sums" in e:
            return
        e["sums"] = sums
        self._line({"done": path, "sums": sums, **({"theirs": True} if e.get("theirs") else {})})

    # ---- cambiar
    def write(self, path, data, mode=None, generated=False):
        """escribe un archivo entero; un enlace se sustituye, no se escribe a través de él"""
        if path not in self.seen and same(path, data, mode):
            return
        e = self.note("write", path, generated=generated)
        # la persona lo editó desde la última vez: lo que se escriba ahora lleva lo suyo dentro y al deshacer hay que guardárselo
        if not generated and "sums" in e and kind(path) == "file" and e["sums"].get("") != sha(path):
            e["theirs"] = True
        raw = data.encode(errors="surrogateescape") if isinstance(data, str) else data
        if mode is None:
            mode = os.stat(path).st_mode & 0o7777 if kind(path) == "file" else 0o644
        os.makedirs(os.path.dirname(path), exist_ok=True)
        if kind(path) == "dir":
            shutil.rmtree(path)
        tmp = f"{path}.{os.getpid()}.tmp"
        try:
            with open(tmp, "wb") as f:
                f.write(raw)
            os.chmod(tmp, mode)
            os.replace(tmp, path)
        except BaseException:
            wipe(tmp)
            raise
        self._done(path, {"": hashlib.sha256(raw).hexdigest()})

    def copy(self, src, dst, mode=None):
        with open(src, "rb") as f:
            self.write(dst, f.read(), os.stat(src).st_mode & 0o7777 if mode is None else mode)

    def remove(self, path):
        if kind(path) is None and path not in self.seen:
            return
        self.note("remove", path)
        wipe(path)
        self._done(path, {})

    def replace_tree(self, src, dst, sums=None):
        """deja dst igual que src; lo que hubiera (carpeta, enlace o archivo) queda guardado entero.
        sums = las huellas de lo que es de Mosaiku, si dentro va algo de la persona"""
        self.note("tree", dst)
        wipe(dst + NEW)
        try:
            shutil.copytree(src, dst + NEW, symlinks=True, ignore=shutil.ignore_patterns("__pycache__"))
            swap(dst + NEW, dst)
        except BaseException:
            wipe(dst + NEW)
            raise
        self._done(dst, tree_sums(dst) if sums is None else sums)

    def root_write(self, path, data, mode=0o644):
        real = self.p.sys(path)
        if real not in self.seen and same(real, data, mode):
            return
        self.note("write", real, root=True)
        raw = data.encode() if isinstance(data, str) else data
        self.root_run(["install", "-Dm", f"{mode:o}", "/dev/stdin", real], raw)
        self._done(real, {"": hashlib.sha256(raw).hexdigest()})

    def service(self, name, on, was, run=user_run, system=False):
        """enciende o apaga un servicio; `was` = cómo estaba"""
        if on != was:
            self._line({"t": self.tick(), "service": name, "was": was, "system": system})
            run(["systemctl", *([] if system else ["--user"]), "enable" if on else "disable", "--now", name])

    def login_shell(self, user, was, new):
        """cambia el intérprete con el que se inicia sesión"""
        self._line({"t": self.tick(), "shell": was, "user": user})
        self.root_run(["usermod", "-s", new, user])

    def gsetting(self, schema, key, value):
        """cambia un ajuste de GNOME y recuerda el que había"""
        r = subprocess.run(["gsettings", "get", schema, key], capture_output=True, text=True)
        was = r.stdout.strip()
        if r.returncode or was.strip("'") == value:
            return
        if key not in self.keys:
            self._line({"t": self.tick(), "key": [schema, key], "was": was})
            self.keys.add(key)
        user_run(["gsettings", "set", schema, key, value])


def line(d, e):
    with open(f"{d}/journal.jsonl", "a") as f:
        f.write(json.dumps(e) + "\n")
        f.flush()
        os.fsync(f.fileno())


def tree_sums(top):
    out = {}
    for d, _, files in os.walk(top):
        for f in files:
            p = os.path.join(d, f)
            if not os.path.islink(p):
                out[os.path.relpath(p, top)] = sha(p)
    return out


def entries(d):
    """las anotaciones de un registro, con su huella; una última línea a medias se ignora"""
    out, by = [], {}
    try:
        with open(f"{d}/journal.jsonl") as f:
            lines = f.read().splitlines()
    except OSError:
        return out
    for ln in lines:
        try:
            e = json.loads(ln)
        except ValueError:
            continue
        if "done" in e:
            if e["done"] in by:
                by[e["done"]].update({k: e[k] for k in ("sums", "theirs") if k in e})
            continue
        if "undone" in e:
            if e["undone"] in by:
                by[e["undone"]]["undone"] = True
            continue
        if "path" in e:
            by[e["path"]] = e
        e["dir"] = d
        out.append(e)
    return out


class Report:
    def __init__(self):
        self.restored, self.removed, self.edited, self.failed = [], [], [], []


def journals(paths):
    """los registros que siguen en pie, el más antiguo primero"""
    found = []
    for n in os.listdir(paths.installs) if os.path.isdir(paths.installs) else []:
        d = f"{paths.installs}/{n}"
        if os.path.exists(f"{d}/journal.jsonl") and not os.path.exists(f"{d}/restored"):
            es = entries(d)
            found.append((es[0].get("start", 0) if es else 0, d, es))
    return sorted(found, key=lambda x: x[0])


def tidy(paths):
    """las copias repetidas de un mismo archivo comparten sitio en el disco. No se borra ninguna: al deshacer se leen y se copian, nunca
    se tocan, y la que cuenta al final es la más antigua, que no se mueve. Devuelve lo que se ahorra"""
    first, won = {}, 0
    for _, d, es in journals(paths):
        for e in es:
            if "saved" not in e or e["was"] != "file":
                continue
            f = f"{d}/files/{e['saved']}"
            try:
                st = os.lstat(f)
                k = (e["path"], st.st_size, st.st_mode, st.st_uid, sha(f))
                was = first.setdefault(k, f)
                if was == f or os.path.samefile(was, f):
                    continue
                os.link(was, f + ".tmp")
                os.replace(f + ".tmp", f)
                won += st.st_size
            except OSError:         # otro disco, o sin enlaces: se quedan como están
                continue
    return won


def installed(paths):
    return any(es and es[0].get("kind") == "install" for _, _, es in journals(paths))


def restore(paths, root_run=sudo, run=user_run):
    """deja todo como estaba antes del primer registro"""
    rep = Report()
    js = journals(paths)
    if not js:
        return rep
    keep = f"{js[-1][1]}/edited"
    # del cambio más nuevo al más viejo, mezclando registros: el del día a día convive con los de instalación
    for e in sorted((e for _, _, es in js for e in es if "t" in e), key=lambda e: e["t"], reverse=True):
        if "service" in e:
            cmd = ["systemctl", *([] if e["system"] else ["--user"]), "enable" if e["was"] else "disable", "--now", e["service"]]
            if not e["system"]:
                run(cmd)
                continue
            try:
                root_run(cmd)
            except (OSError, subprocess.CalledProcessError):
                pass            # el paquete ya no está: no queda nada que apagar
            continue
        if "key" in e:
            run(["gsettings", "set", *e["key"], e["was"]])
            continue
        if "shell" in e:
            try:
                root_run(["usermod", "-s", e["shell"], e["user"]])
            except (OSError, subprocess.CalledProcessError) as x:
                rep.failed.append((e["shell"], str(x)))
            continue
        if e.get("undone"):         # un intento anterior ya lo devolvió: lo que haya ahora es de la persona
            continue
        try:
            put_back(paths, e, rep, keep, root_run)
            line(e["dir"], {"undone": e["path"]})
        except (OSError, subprocess.CalledProcessError) as x:
            rep.failed.append((e["path"], str(x)))
    if not rep.failed:
        for _, d, _ in js:
            open(f"{d}/restored", "w").close()
    return rep


def put_back(paths, e, rep, keep, root_run):
    path, was = e["path"], e["was"]
    saved = f"{e['dir']}/files/{e['saved']}" if "saved" in e else ""
    # lo que se editó después de instalar se guarda aparte
    now = kind(path)
    if now and not e.get("generated") and "sums" in e and (not e["root"] or os.access(path, os.R_OK)):
        cur = tree_sums(path) if now == "dir" else {"": sha(path)} if now == "file" else {}
        for rel, s in cur.items():
            if e["sums"].get(rel) != s or e.get("theirs"):
                src, first = f"{path}/{rel}" if rel else path, f"{saved}/{rel}" if rel else saved
                if any(p == src for p, _ in rep.edited) or saved and kind(first) == "file" and sha(first) == s:
                    continue
                dst = f"{keep}/{os.path.relpath(src, paths.home) if src.startswith(paths.home + '/') else 'raiz' + src}"
                while os.path.lexists(dst) and sha(dst) != s:
                    dst += "~"
                os.makedirs(os.path.dirname(dst), exist_ok=True)
                shutil.copy2(src, dst)
                rep.edited.append((src, dst))
    if e["root"]:
        if was and not os.path.isdir(os.path.dirname(path)):
            root_run(["mkdir", "-p", os.path.dirname(path)])
        if was == "link":
            root_run(["ln", "-sfn", e["target"], path])
        elif was == "file":
            root_run(["cp", "-p", "--no-preserve=ownership", "--remove-destination", saved, path])
        elif was is None and now:
            root_run(["rm", "-f", path])
        if was and e.get("own", "0:0") != "0:0":
            root_run(["chown", "-h", e["own"], path])
        for d in e["mkdirs"]:
            if os.path.isdir(d) and not os.listdir(d):
                root_run(["rmdir", d])
    else:
        wipe(path + NEW)
        if was:
            os.makedirs(os.path.dirname(path), exist_ok=True)
        if was == "dir":
            shutil.copytree(saved, path + NEW, symlinks=True)
            swap(path + NEW, path)
        elif was == "file":
            shutil.copy2(saved, path + NEW)
            swap(path + NEW, path)
        else:
            wipe(path)
            if was == "link":
                os.symlink(e["target"], path)
        wipe(path + OLD)
        top = os.path.dirname(path)
        for n in os.listdir(top) if os.path.isdir(top) else []:     # lo que dejara a medias un corte al escribir
            if re.fullmatch(re.escape(os.path.basename(path)) + r"\.\d+\.tmp", n):
                os.remove(f"{top}/{n}")
        for d in e["mkdirs"]:
            try:
                os.rmdir(d)
            except FileNotFoundError:
                continue
            except OSError:
                break
    (rep.restored if was else rep.removed).append(path)
