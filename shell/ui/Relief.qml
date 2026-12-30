import QtQuick
import qs.core

// da grosor a la pieza (un Rectangle) que lo lleva: un canto por debajo y un filo de luz arriba. Va el primero de sus hijos.
// `down` la hunde: se queda sin canto. En plano no crea nada
Loader {
    id: r
    property Rectangle of: parent
    property real h: Mat.key
    property bool down: false
    property bool on: true
    property bool lit: true             // el filo de luz de arriba
    property real line: 0               // borde: el de la pieza quedaría tapado
    property color ring: Col.p
    anchors.fill: parent
    active: Mat.on && on && !!of && of.color.a > 0.99
    sourceComponent: Item {
        component Copy: Rectangle {
            topLeftRadius: r.of.topLeftRadius; topRightRadius: r.of.topRightRadius
            bottomLeftRadius: r.of.bottomLeftRadius; bottomRightRadius: r.of.bottomRightRadius
        }
        Copy { parent: r.of; z: -1; visible: !r.down; width: parent?.width ?? 0; height: parent?.height ?? 0; y: r.h; color: Mat.edge(r.of.color) }
        Copy { anchors.fill: parent; color: r.down ? Mat.shade(r.of.color) : r.lit ? Mat.shine(r.of.color) : r.of.color }
        Copy { y: r.down ? 2 : 1.5; width: parent.width; height: parent.height - y; color: r.of.color }
        Copy { visible: r.line > 0; anchors.fill: parent; color: "transparent"; border.width: r.line; border.color: r.ring }
    }
}
