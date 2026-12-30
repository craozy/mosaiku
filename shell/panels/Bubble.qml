import QtQuick
import qs.core
import qs.ui

// el nombre de un botón que solo tiene icono: aparece al pasar por él o al llegar con el teclado
Rectangle {
    id: b
    property Item target
    property bool below: false
    readonly property string text: target?.tip ?? ""
    property string last                // se va fundiéndose con el texto puesto
    onTextChanged: if (text) last = text
    readonly property point at: target && parent ? target.mapToItem(parent, target.width / 2, below ? target.height : 0) : Qt.point(0, 0)
    function over(item, on) { if (on) target = item; else if (target === item) target = null; }
    parent: null
    z: 20
    width: t.implicitWidth + 24; height: 32
    radius: Mat.on ? 10 : 16
    color: Mat.on ? Col.sc : Col.top
    Relief { h: 2 }
    x: Math.max(0, Math.min((parent?.width ?? 0) - width, at.x - width / 2))
    y: below ? at.y + 10 : at.y - height - 10
    opacity: text ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { AFade {} }
    Tx { id: t; anchors.centerIn: parent; size: 13; w: 600; text: b.last }
}
