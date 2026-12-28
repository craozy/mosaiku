import QtQuick
import qs.core

// botón de solo icono
Rectangle {
    id: b
    property string icon
    property string tip
    property bool on: false
    property bool tonal: false
    property real size: 40
    property real glyph: size * 0.55
    property color ink: on ? Col.inkP : tonal ? Col.inkSc : Col.soft
    property color fill: on ? Col.p : tonal ? Col.sc : "transparent"
    property alias hovered: area.containsMouse
    signal clicked(var mouse)
    implicitWidth: size; implicitHeight: size
    radius: area.pressed ? size * 0.24 : on ? size * 0.32 : size / 2
    color: fill
    scale: area.pressed ? 0.94 : 1
    Behavior on radius { AFast {} }
    Behavior on color { ATint {} }
    Behavior on scale { AFast {} }
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Button
    Accessible.name: tip
    Keys.onReturnPressed: b.clicked(null)
    Keys.onSpacePressed: b.clicked(null)
    Rectangle { anchors.fill: parent; radius: parent.radius; color: b.ink; opacity: area.pressed ? 0.14 : area.containsMouse ? 0.09 : 0; Behavior on opacity { AFade {} } }
    Rectangle { anchors.fill: parent; anchors.margins: -3; radius: parent.radius + 3; color: "transparent"; border.width: 3; border.color: Col.t; visible: b.activeFocus }
    Ic { anchors.centerIn: parent; name: b.icon; size: b.glyph; color: b.enabled ? b.ink : Col.line }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; enabled: b.enabled; cursorShape: Qt.PointingHandCursor; onClicked: m => b.clicked(m) }
}
