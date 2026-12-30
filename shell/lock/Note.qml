import QtQuick
import qs.core
import qs.ui

// una línea de aviso con hueco siempre reservado: kind = bad | warn | info
Item {
    id: n
    property string text
    property string icon
    property string kind: "info"
    property real maxW: 560
    implicitHeight: 36
    implicitWidth: pill.width
    Rectangle {
        id: pill
        readonly property color ink: n.kind === "bad" ? Col.inkEc : n.kind === "warn" ? Col.inkTc : Col.on
        anchors.centerIn: parent
        width: Math.min(n.maxW, row.implicitWidth + 28); height: 36
        radius: Mat.on ? 12 : 18
        Relief {}
        color: n.kind === "bad" ? Col.ec : n.kind === "warn" ? Col.tc : Col.mid
        opacity: n.text ? 1 : 0
        scale: n.text ? 1 : 0.9
        Behavior on opacity { AFade {} }
        Behavior on scale { AFast {} }
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 8
            Ic { visible: n.icon !== ""; name: n.icon; fill: false; size: 20; color: pill.ink; anchors.verticalCenter: parent.verticalCenter }
            Tx { text: n.text; size: 14; w: 600; color: pill.ink; width: Math.min(implicitWidth, n.maxW - 56); anchors.verticalCenter: parent.verticalCenter }
        }
    }
}
