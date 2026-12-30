import QtQuick
import qs.core
import qs.ui
import qs.services

// espacios, «Teselas»: dos filas de piezas, como el logo. La del espacio en uso gira y se redondea
Item {
    id: ws
    required property var m             // el módulo de la barra
    width: Math.ceil(m.shown / 2) * 20 + 9; height: 40
    Repeater {
        model: ws.m.shown
        Item {
            id: c
            required property int index
            readonly property int n: index + 1
            readonly property bool here: (ws.m.inert ? 1 : ws.m.cur) === n
            readonly property bool busy: ws.m.inert ? n === 2 : Hypr.used(ws.m.screen, n)
            readonly property bool hot: !ws.m.inert && Hypr.urgent(ws.m.screen, n)
            x: 6 + Math.floor(index / 2) * 20; y: 2 + (index % 2) * 18
            width: 20; height: 18
            Rectangle {
                anchors.centerIn: parent
                width: 17; height: 17; border.width: Mat.raw && c.here ? 2 : 0; border.color: Mat.rim
                radius: c.here ? 8.5 : 5
                rotation: c.here ? 90 : 0
                scale: c.here ? 1 : c.busy || c.hot ? 0.82 : 0.56
                color: c.here ? Col.p : c.hot ? Col.e : c.busy ? (Mat.on ? Col.s : Col.soft) : Col.thin
                Relief { h: c.here || c.busy || c.hot ? 2 : 1; on: !c.here }
                Behavior on radius { AMed {} }
                Behavior on rotation { AMed {} }
                Behavior on scale { AMed {} }
                Behavior on color { ATint {} }
            }
            Accessible.role: Accessible.Button
            Accessible.name: Tr.t("Espacio %1", n)
            MouseArea { anchors.fill: parent; enabled: !ws.m.inert; cursorShape: Qt.PointingHandCursor; onClicked: ws.m.go(c.n) }
        }
    }
    WheelHandler { enabled: !ws.m.inert; onWheel: e => ws.m.step(e) }
}
