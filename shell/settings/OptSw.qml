import QtQuick
import qs.core
import qs.ui

// fila con interruptor de una clave de los ajustes
Opt {
    id: o
    property string key
    property bool on: Cfg.get(key) === true
    signal flipped(bool v)
    Sw { on: o.on; tip: o.title; onToggled: { const v = !o.on; if (o.key) Cfg.set(o.key, v); o.flipped(v); } }
}
