import QtQuick
import QtQuick.Effects
import qs.core

// el fondo de la persona, desenfocado y oscurecido; sin imagen, el color de fondo
Item {
    id: w
    property string source
    property real dim: 0.38
    readonly property bool has: img.status === Image.Ready
    clip: true
    Rectangle { anchors.fill: parent; color: Col.bg }
    Image {
        id: img
        anchors.fill: parent
        anchors.margins: -40
        source: w.source
        sourceSize.width: 960
        fillMode: Image.PreserveAspectCrop
        visible: false
    }
    MultiEffect { anchors.fill: img; source: img; visible: w.has; blurEnabled: true; blurMax: 56; blur: 1 }
    Rectangle { anchors.fill: parent; color: "black"; opacity: w.dim; visible: w.has && opacity > 0 }
}
