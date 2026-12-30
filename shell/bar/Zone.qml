import QtQuick
import qs.core
import qs.ui

// una zona de la barra: sus grupos, cada uno en una sola pieza
Row {
    id: zn
    property var groups: []
    property string screen
    property bool bare: false           // sin fondo propio: lo pone la zona o la barra
    property int tight: 0
    property bool settled: false
    Timer { interval: 900; running: true; onTriggered: zn.settled = true }
    spacing: bare ? 0 : 6
    // lo que ocupará al acabar de moverse
    readonly property real want: { let s = 0, n = 0; for (let i = 0; i < rep.count; i++) { const a = rep.itemAt(i)?.aim ?? 0; if (a > 0) { s += a; n++; } } return s + Math.max(0, n - 1) * spacing; }
    Repeater {
        id: rep
        model: zn.groups
        Rectangle {
            id: base_
            required property var modelData
            width: g.width; height: g.height
            visible: g.some
            radius: g.radius
            color: g.fill
            readonly property real aim: g.aim
            Relief { h: Mat.pod }
        Rectangle {
            id: g
            readonly property var modelData: base_.modelData
            readonly property bool some: row.width > 0.5
            height: 48
            readonly property real aim: some ? row.width + 8 : 0
            width: aim
            visible: some
            radius: Mat.on && !Mat.raw ? 17 : 24
            readonly property color fill: zn.bare ? "transparent" : Col.mid
            color: Mat.raw ? "transparent" : fill
            Behavior on width { enabled: zn.settled && !Mo.off; AFast {} }
            clip: true
            Row {
                id: row
                property int tight: zn.tight
                x: 4; y: 4
                spacing: 3
                Repeater { model: g.modelData; BarMod { required property string modelData; k: modelData; screen: zn.screen } }
            }
        }
        }
    }
}
