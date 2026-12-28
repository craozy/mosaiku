import QtQuick
import qs.core
import qs.ui

// fila con opciones de una clave de los ajustes
Opt {
    id: o
    property string key
    property var options: []
    property var value: Cfg.get(key)
    signal picked(var v)
    Seg { h: 34; options: o.options; value: o.value; onPick: v => { if (o.key) Cfg.set(o.key, v); o.picked(v); } }
}
