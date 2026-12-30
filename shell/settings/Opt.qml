import QtQuick
import qs.core
import qs.ui

// fila de un ajuste: texto a la izquierda y control a la derecha; si no caben, el control baja
Rectangle {
    id: r
    readonly property bool isRow: true
    property string title
    property string sub
    property string icon
    property real min: 170              // lo menos que necesita el texto
    default property alias ctl: box.data
    readonly property bool roomy: width > 560
    readonly property real inner: width - 32
    readonly property bool side: box.width === 0 || 32 + tx + min + box.width <= width
    readonly property real tx: icon ? 38 : 0
    readonly property bool first: parent?.rows ? parent.rows[0] === r : true
    readonly property bool last: parent?.rows ? parent.rows[parent.rows.length - 1] === r : true
    width: parent?.width ?? 300
    implicitHeight: side ? Math.max(54, col.implicitHeight + 20, box.height + 16) : col.implicitHeight + box.height + 32
    topLeftRadius: first ? (Mat.on ? 18 : 20) : Mat.on ? 0 : 6; topRightRadius: topLeftRadius
    bottomLeftRadius: last ? (Mat.on ? 18 : 20) : Mat.on ? 0 : 6; bottomRightRadius: bottomLeftRadius
    color: Col.high
    Behavior on color { ATint {} }
    function blink() { fl.restart(); }
    Slot { first: r.first; last: r.last }
    Rectangle { id: glow; anchors.fill: parent; topLeftRadius: r.topLeftRadius; topRightRadius: r.topRightRadius; bottomLeftRadius: r.bottomLeftRadius; bottomRightRadius: r.bottomRightRadius; color: Col.p; opacity: 0 }
    SequentialAnimation { id: fl; loops: 2; NumberAnimation { target: glow; property: "opacity"; to: 0.35; duration: 220 } NumberAnimation { target: glow; property: "opacity"; to: 0; duration: 420 } }
    Ic { visible: r.icon !== ""; name: r.icon; x: 16; y: col.y + (col.height - height) / 2 }
    Column {
        id: col
        x: 16 + r.tx
        y: r.side ? (r.height - height) / 2 : 10
        width: r.inner - r.tx - (r.side && box.width > 0 ? box.width + 16 : 0)
        spacing: 1
        Tx { text: r.title; width: parent.width; w: r.sub ? 500 : 400; wrapMode: Text.WordWrap; maximumLineCount: 2 }
        Tx { visible: text !== ""; text: r.sub; width: parent.width; size: 13; color: Col.soft; wrapMode: Text.WordWrap; maximumLineCount: 5 }
    }
    Row { id: box; spacing: 8; x: r.side ? r.width - width - 14 : 16 + (width > r.inner - r.tx ? 0 : r.tx); y: r.side ? (r.height - height) / 2 : col.y + col.height + 10 }
}
