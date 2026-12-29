import QtQuick
import qs.core
import qs.ui

// botón grande de encendido y apagado: encendido se llena y se cuadra. Clic derecho = more()
Rectangle {
    id: t
    property string icon
    property string title
    property string sub
    property bool on: false
    signal clicked()
    onClicked: Snd.play(on ? "apaga" : "enciende")
    signal more()
    readonly property color ink: !enabled ? Col.line : on ? Col.inkP : Col.on
    implicitHeight: 64
    radius: area.pressed ? 14 : on ? 18 : 32
    color: on ? Col.p : Col.high
    scale: area.pressed ? 0.98 : 1
    Behavior on radius { AFast {} }
    Behavior on color { ATint {} }
    Behavior on scale { AFast {} }
    activeFocusOnTab: enabled
    Accessible.role: Accessible.CheckBox
    Accessible.name: title
    Accessible.checked: on
    Keys.onReturnPressed: t.clicked()
    Keys.onSpacePressed: t.clicked()
    Rectangle { anchors.fill: parent; radius: parent.radius; color: t.ink; opacity: area.pressed ? 0.14 : area.containsMouse ? 0.08 : 0; Behavior on opacity { AFade {} } }
    Rectangle { anchors.fill: parent; radius: parent.radius; color: "transparent"; border.width: 3; border.color: Col.t; visible: t.activeFocus }
    Ic { id: ic; x: 18; anchors.verticalCenter: parent.verticalCenter; name: t.icon; size: 24; color: t.ink }
    Column {
        anchors { left: ic.right; leftMargin: 12; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
        Tx { width: parent.width; text: t.title; w: 600; color: t.ink }
        Tx { width: parent.width; text: t.sub; size: 13; color: t.ink; opacity: 0.85 }
    }
    MouseArea { id: area; anchors.fill: parent; enabled: t.enabled; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: m => m.button === Qt.RightButton ? t.more() : t.clicked() }
}
