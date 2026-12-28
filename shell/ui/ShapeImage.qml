import QtQuick
import QtQuick.Effects
import qs.core

// una imagen recortada con una figura; sin imagen, un icono
Item {
    id: s
    property string source
    property string shape: "c9"
    property string icon: "music_note"
    property real turn: 0
    readonly property bool has: img.status === Image.Ready
    MShape { anchors.fill: parent; shape: s.shape; turn: s.turn; color: Col.tc; visible: !s.has }
    Ic { anchors.centerIn: parent; name: s.icon; size: s.width * 0.42; color: Col.inkTc; visible: !s.has }
    Image {
        id: img
        anchors.fill: parent
        source: s.source
        sourceSize.width: Math.ceil(s.width * 2)
        sourceSize.height: Math.ceil(s.height * 2)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
        layer.enabled: true
        layer.smooth: true
    }
    Item {
        id: mask
        anchors.fill: parent
        layer.enabled: true
        layer.smooth: true
        visible: false
        MShape { anchors.fill: parent; shape: s.shape; turn: s.turn; color: "white" }
    }
    MultiEffect { anchors.fill: parent; visible: s.has; source: img; maskEnabled: true; maskSource: mask; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
}
