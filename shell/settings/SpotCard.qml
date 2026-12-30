import QtQuick
import qs.core
import qs.ui

// tarjeta de posición: el mapa de la pantalla, el nombre del sitio y lo que haga falta
Rectangle {
    id: c
    property alias rows: sp.rows
    property string value
    property string title
    property string forced             // otro nombre en vez del del sitio
    property string note
    property bool off: false
    default property alias extra: ex.data
    signal pick(string v)
    readonly property bool wide: width > 500
    width: parent?.width ?? 400
    implicitHeight: wide ? Math.max(sp.height, tx.height) + 32 : sp.height + tx.height + 46
    radius: Mat.on ? 20 : 28
    color: Col.high
    Dent {}
    Spot { id: sp; x: 16; y: c.wide ? (c.height - height) / 2 : 16; width: c.wide ? 250 : c.width - 32; value: c.off ? "" : c.value; onPick: v => c.pick(v) }
    Column {
        id: tx
        x: c.wide ? 288 : 20; y: c.wide ? (c.height - height) / 2 : sp.y + sp.height + 14
        width: c.width - x - 20
        spacing: 4
        Tx { text: c.title; size: 15; w: 700; color: Col.pi; width: parent.width }
        Tx { text: c.forced || sp.name(c.value); size: 20; w: 700; width: parent.width; wrapMode: Text.WordWrap }
        Tx { text: c.note; color: Col.soft; width: parent.width; wrapMode: Text.WordWrap }
        Row { id: ex; topPadding: children.length ? 8 : 0; spacing: 8 }
    }
}
