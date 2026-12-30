import QtQuick
import qs.core

// grupo de botones conectados: el elegido se redondea del todo. options = [{ v, t, i }]
Row {
    id: g
    property var options: []
    property var value
    property real h: 40
    property bool fill: false           // reparte el ancho
    property real size: h < 38 ? 14 : 15
    signal pick(var v)
    spacing: Mat.on ? 0 : 3
    Repeater {
        id: rep
        model: g.options
        Rectangle {
            id: b
            required property var modelData
            required property int index
            readonly property bool on: g.value === modelData.v
            readonly property bool first: index === 0
            readonly property bool last: index === rep.count - 1
            readonly property real in_: on ? height / 2 : area.pressed ? 5 : 8
            height: g.h
            width: g.fill ? (g.width - g.spacing * (rep.count - 1)) / rep.count : row.implicitWidth + (g.h < 38 ? 22 : 28) + (Mat.on ? 6 : 0)
            color: Mat.raw ? Mat.ink : Mat.on ? Col.high : on ? Col.p : Col.top
            topLeftRadius: Mat.on ? (first ? Mat.raw ? height / 2 : 14 : 0) : first ? height / 2 : in_; bottomLeftRadius: topLeftRadius
            topRightRadius: Mat.on ? (last ? Mat.raw ? height / 2 : 14 : 0) : last ? height / 2 : in_; bottomRightRadius: topRightRadius
            Behavior on topLeftRadius { AFast {} }
            Behavior on topRightRadius { AFast {} }
            Behavior on color { ATint {} }
            activeFocusOnTab: true
            Accessible.role: Accessible.RadioButton
            Accessible.name: modelData.t ?? modelData.tip ?? ""
            Accessible.checked: on
            Keys.onReturnPressed: g.pick(modelData.v)
            Keys.onSpacePressed: g.pick(modelData.v)
            // en brutal el grupo es una sola píldora de tinta
            readonly property color ink: Mat.raw ? (on ? Mat.ink : Mat.paper) : on ? Col.inkP : Col.on
            Rectangle { visible: Mat.raw && b.first; z: -1; x: -2; y: -2; width: g.width + 4; height: g.h + 4; radius: height / 2; color: Mat.rim }
            Slot { flat: true; inset: Mat.raw ? 4 : 3; corner: 11; on: b.on; fill: Mat.raw ? Mat.paper : Col.p }
            Rectangle { anchors.fill: parent; topLeftRadius: b.topLeftRadius; bottomLeftRadius: topLeftRadius; topRightRadius: b.topRightRadius; bottomRightRadius: topRightRadius; color: Mat.raw ? Mat.paper : Col.on; opacity: area.containsMouse && !b.on ? Mat.raw ? 0.16 : 0.07 : 0 }
            Rectangle { anchors.fill: parent; radius: height / 2; color: "transparent"; border.width: 3; border.color: Col.t; visible: b.activeFocus }
            Row {
                id: row
                anchors.centerIn: parent
                spacing: 7
                Ic { visible: !!b.modelData.i; name: b.modelData.i ?? ""; size: 19; color: b.ink; anchors.verticalCenter: parent.verticalCenter }
                Tx { visible: !!b.modelData.t; text: b.modelData.t ?? ""; w: 600; size: g.size; color: b.ink; anchors.verticalCenter: parent.verticalCenter; width: g.fill ? Math.min(implicitWidth, b.width - 14 - (b.modelData.i ? 26 : 0)) : implicitWidth }
            }
            MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: g.pick(b.modelData.v) }
        }
    }
}
