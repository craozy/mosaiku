import atexit
import hashlib
import os
import shutil
import stat
import tempfile

# ninguna prueba puede hablar con la sesión de verdad
for _k in ("HYPRLAND_INSTANCE_SIGNATURE", "DBUS_SESSION_BUS_ADDRESS"):
    os.environ.pop(_k, None)
# ni avisar a las apps abiertas de verdad
_bin = tempfile.mkdtemp()
atexit.register(shutil.rmtree, _bin, True)
with open(f"{_bin}/pkill", "w") as _f:
    _f.write("#!/bin/sh\n")
os.chmod(f"{_bin}/pkill", 0o755)
os.environ["PATH"] = f"{_bin}:{os.environ['PATH']}"


def snapshot(root, skip=()):
    """todo lo que hay bajo root: tipo, permisos, contenido o destino, fecha de los archivos"""
    out = {}
    for d, dirs, files in os.walk(root):
        for n in dirs + files:
            p = os.path.join(d, n)
            rel = os.path.relpath(p, root)
            if any(rel == s or rel.startswith(s + "/") for s in skip):
                continue
            st = os.lstat(p)
            if stat.S_ISLNK(st.st_mode):
                out[rel] = ("link", os.readlink(p))
            elif stat.S_ISDIR(st.st_mode):
                out[rel] = ("dir", oct(st.st_mode & 0o7777))
            else:
                out[rel] = ("file", oct(st.st_mode & 0o7777), hashlib.sha256(open(p, "rb").read()).hexdigest(), int(st.st_mtime))
    return out


def put(path, text="x", mode=None):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(text)
    if mode is not None:
        os.chmod(path, mode)
    os.utime(path, (1_700_000_000, 1_700_000_000))
