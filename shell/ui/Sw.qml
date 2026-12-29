import QtQuick
import qs.core

Rectangle {
    id: s
    property bool on: false
    property string tip
    signal toggled()
    onToggled: Snd.play(on ? "apaga" : "enciende")
    implicitWidth: 52; implicitHeight: 32
    radius: 16
    opacity: enabled ? 1 : 0.4
    color: on ? Col.p : Col.top
    border.width: on ? 0 : 2
    border.color: Col.line
    Behavior on color { ATint {} }
    activeFocusOnTab: enabled
    Accessible.role: Accessible.CheckBox
    Accessible.name: tip
    Accessible.checked: on
    Keys.onReturnPressed: s.toggled()
    Keys.onSpacePressed: s.toggled()
    Rectangle { anchors.fill: parent; anchors.margins: -3; radius: 19; color: "transparent"; border.width: 3; border.color: Col.t; visible: s.activeFocus }
    Rectangle {
        readonly property real d: area.pressed ? 28 : s.on ? 24 : 16
        width: d; height: d; radius: d / 2
        anchors.verticalCenter: parent.verticalCenter
        x: s.on ? s.width - 16 - d / 2 : 16 - d / 2
        color: s.on ? Col.inkP : Col.line
        Behavior on x { AFast {} }
        Behavior on width { AFast {} }
        Ic { anchors.centerIn: parent; name: "check"; size: 16; color: Col.p; visible: s.on; opacity: s.on ? 1 : 0 }
    }
    MouseArea { id: area; anchors.fill: parent; enabled: s.enabled; cursorShape: Qt.PointingHandCursor; onClicked: s.toggled() }
}
