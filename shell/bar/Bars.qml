import QtQuick
import qs.core
import qs.services

// barritas que siguen la música de verdad (cava); sin cava, se mueven solas mientras suena
Row {
    id: b
    property int n: 5
    property bool run: true
    property bool mic: false
    property real h: 20
    spacing: 2
    height: h
    anchors.verticalCenter: parent?.verticalCenter
    readonly property bool real_: !mic && Extra.bars.some(v => v > 0)
    readonly property bool go: run && visible && !Game.rest && (mic || Media.playing)
    property real t: 0
    NumberAnimation on t { running: b.go && !b.real_; from: 0; to: 2 * Math.PI; duration: 1500; loops: Animation.Infinite }
    Component.onCompleted: if (!mic) Extra.eyes++
    Component.onDestruction: if (!mic) Extra.eyes--
    Repeater {
        model: b.n
        Rectangle {
            required property int index
            readonly property real v: b.real_ ? Extra.bars[Math.floor(index * 24 / b.n)] : b.go ? 0.3 + 0.6 * Math.abs(Math.sin(b.t + index * 1.3)) : 0.2
            width: 3; radius: 1.5
            height: Math.max(3, b.h * v)
            anchors.verticalCenter: parent.verticalCenter
            color: index % 2 ? Col.t : Col.p
        }
    }
}
