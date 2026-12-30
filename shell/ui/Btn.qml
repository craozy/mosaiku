import QtQuick
import qs.core

// botón: kind = tonal | filled | text | outline | danger. Al pulsar, se cuadra un poco
Rectangle {
    id: b
    property string text
    property string icon
    property string kind: "tonal"
    property bool on: false
    property real pad: 18
    property real size: 15
    property alias hovered: area.containsMouse
    property alias label: lab
    signal clicked(var mouse)
    readonly property color ink: !enabled ? Col.line : kind === "filled" || on ? Col.inkP : kind === "text" ? Col.pi : kind === "danger" ? (Mat.on ? Mat.inkRed : Col.inkEc) : kind === "outline" ? Col.on : Col.inkSc
    implicitHeight: 40
    implicitWidth: row.implicitWidth + (text ? pad * 2 : 20)
    radius: Mat.on ? Mat.round(height) : area.pressed ? height * 0.28 : on ? height * 0.36 : height / 2
    color: !enabled ? Mat.raw ? "transparent" : Col.a(Col.on, 0.08) : kind === "filled" || on ? Col.p : kind === "danger" ? (Mat.on ? Mat.red : Col.ec) : kind === "tonal" ? Col.sc : "transparent"
    border.width: Mat.raw && (kind === "outline" && !on || !enabled) ? 2 : kind === "outline" && !on ? 1 : 0
    border.color: Mat.raw && enabled ? Mat.rim : Col.line
    scale: area.pressed && !Mat.on ? 0.97 : 1
    transform: Translate { x: Mat.raw ? y : 0; y: Mat.on && area.pressed && b.color.a > 0.99 ? Mat.key : 0 }
    Behavior on radius { AFast {} }
    Behavior on color { ATint {} }
    Behavior on scale { AFast {} }
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Button
    Accessible.name: text || icon
    Keys.onReturnPressed: b.clicked(null)
    Keys.onSpacePressed: b.clicked(null)
    Relief { down: area.pressed; on: b.enabled }
    Rectangle { anchors.fill: parent; radius: parent.radius; color: b.ink; opacity: area.pressed ? 0.14 : area.containsMouse ? 0.08 : 0; Behavior on opacity { AFade {} } }
    Rectangle { anchors.fill: parent; anchors.margins: -3; radius: parent.radius + 3; color: "transparent"; border.width: 3; border.color: Col.t; visible: b.activeFocus }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8
        Ic { visible: b.icon !== ""; name: b.icon; size: 20; color: b.ink; anchors.verticalCenter: parent.verticalCenter }
        Tx { id: lab; visible: b.text !== ""; text: b.text; w: 600; size: b.size; color: b.ink; anchors.verticalCenter: parent.verticalCenter }
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; enabled: b.enabled; cursorShape: Qt.PointingHandCursor; onClicked: m => b.clicked(m) }
}
