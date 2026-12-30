import QtQuick
import qs.core
import qs.ui
import qs.services

// espacios, «Figura viajera»: una figura de Material va al espacio nuevo girando y llega siendo otra. Cada espacio tiene la suya
Item {
    id: ws
    required property var m             // el módulo de la barra
    readonly property var figs: ["c9", "clover", "c12", "square", "c6", "sun", "gem", "c4", "c7", "tri"]
    readonly property int at: Math.max(0, (m.inert ? 1 : m.cur) - 1)
    property bool born: false
    Component.onCompleted: born = true
    width: m.shown * 38; height: 40
    MShape {
        id: fig
        width: 34; height: 34; y: Mat.on ? 2 : 3
        x: ws.at * 38 + 2
        shape: ws.figs[ws.at % ws.figs.length]
        color: Col.p
        thick: 2.5
        turn: ws.at * 95
        Behavior on x { enabled: ws.born; AMed {} }
        Behavior on turn { enabled: ws.born; AMed {} }
        // se alarga al salir y se recoge al llegar
        transform: Scale { id: pull; origin.x: 17; origin.y: 17 }
    }
    onAtChanged: if (born && !Mo.off) stretch.restart()
    ParallelAnimation {
        id: stretch
        SequentialAnimation { NumberAnimation { target: pull; property: "xScale"; to: 1.22; duration: 110; easing.type: Easing.OutQuad } NumberAnimation { target: pull; property: "xScale"; to: 1; duration: 260; easing.type: Easing.OutCubic } }
        SequentialAnimation { NumberAnimation { target: pull; property: "yScale"; to: 0.84; duration: 110; easing.type: Easing.OutQuad } NumberAnimation { target: pull; property: "yScale"; to: 1; duration: 260; easing.type: Easing.OutCubic } }
    }
    Repeater {
        model: ws.m.shown
        Item {
            id: c
            required property int index
            readonly property int n: index + 1
            readonly property bool here: ws.at === index
            readonly property bool busy: ws.m.inert ? n === 2 : Hypr.used(ws.m.screen, n)
            readonly property bool hot: !ws.m.inert && Hypr.urgent(ws.m.screen, n)
            x: index * 38; width: 38; height: 40
            Tx { anchors.centerIn: parent; text: ws.m.num(c.n); size: 14; w: 700; color: c.here ? Col.inkP : c.hot ? Col.e : c.busy ? Col.on : Col.line; Behavior on color { ATint {} } }
            MouseArea { anchors.fill: parent; enabled: !ws.m.inert; cursorShape: Qt.PointingHandCursor; onClicked: ws.m.go(c.n) }
        }
    }
    WheelHandler { enabled: !ws.m.inert; onWheel: e => ws.m.step(e) }
}
