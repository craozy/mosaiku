import QtQuick
import qs.core

// hunde la pieza (un Rectangle) que lo lleva: sombra por dentro arriba y un filo de luz debajo. Va el primero de sus hijos. En plano no crea nada.
// En brutal es una hoja con contorno; si se escribe en ella (line), con sombra
Loader {
    id: d
    property Rectangle of: parent
    property bool on: true
    property real line: 0               // borde: el de la pieza quedaría tapado
    property color ring: Col.p
    property bool lip: true             // el filo de luz de abajo
    anchors.fill: parent
    active: Mat.on && on && !!of && of.color.a > 0.99
    sourceComponent: Mat.raw ? hard : soft
    Component {
        id: hard
        Item {
            component Sheet: Rectangle {
                topLeftRadius: d.of.topLeftRadius; topRightRadius: d.of.topRightRadius
                bottomLeftRadius: d.of.bottomLeftRadius; bottomRightRadius: d.of.bottomRightRadius
            }
            Sheet { parent: d.of; z: -1; visible: d.line > 0; x: 3; y: 3; width: parent?.width ?? 0; height: parent?.height ?? 0; color: Mat.rim }
            Sheet { anchors.fill: parent; color: Qt.colorEqual(d.of.color, Col.top) ? Col.high : d.of.color; border.width: Math.min(Mat.bw, d.of.height / 5); border.color: Mat.rim }
        }
    }
    Component {
        id: soft
        Item {
            readonly property color dark: Mat.shade(d.of.color)
            component Copy: Rectangle {
                topLeftRadius: d.of.topLeftRadius; topRightRadius: d.of.topRightRadius
                bottomLeftRadius: d.of.bottomLeftRadius; bottomRightRadius: d.of.bottomRightRadius
            }
            component Step: Copy { width: parent.width; height: parent.height - y }
            Copy { parent: d.of; z: -1; visible: d.lip; width: parent?.width ?? 0; height: parent?.height ?? 0; y: 1.5; color: Mat.shine(Col.mid) }
            Step { color: parent.dark }
            Step { y: 1.25; color: Mat.mix(parent.dark, d.of.color, 0.45) }
            Step { y: 2.5; color: Mat.mix(parent.dark, d.of.color, 0.78) }
            Step { y: 4; color: d.of.color }
            Copy { visible: d.line > 0; anchors.fill: parent; color: "transparent"; border.width: d.line; border.color: d.ring }
        }
    }
}
