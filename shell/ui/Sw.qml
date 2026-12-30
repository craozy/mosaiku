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
    color: Mat.raw ? (on ? "#6fdc8c" : Col.high) : on ? Col.p : Mat.on ? Mat.rail : Col.top
    border.width: on || Mat.on ? 0 : 2
    border.color: Col.line
    Behavior on color { ATint {} }
    activeFocusOnTab: enabled
    Accessible.role: Accessible.CheckBox
    Accessible.name: tip
    Accessible.checked: on
    Keys.onReturnPressed: s.toggled()
    Keys.onSpacePressed: s.toggled()
    Rectangle { anchors.fill: parent; anchors.margins: -3; radius: 19; color: "transparent"; border.width: 3; border.color: Col.t; visible: s.activeFocus }
    Dent {}
    Rectangle {
        readonly property real d: Mat.raw ? 22 : Mat.on ? 24 : area.pressed ? 28 : s.on ? 24 : 16
        width: d; height: d; radius: d / 2
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: Mat.on && !Mat.raw ? -1 : 0
        x: s.on ? s.width - 16 - d / 2 : 16 - d / 2
        color: Mat.raw ? (s.on ? Mat.knob : Mat.rim) : Mat.on ? (s.on ? "#fbf2e8" : Col.sc) : s.on ? Col.inkP : Col.line
        Relief { h: 2 }
        Behavior on x { AFast {} }
        Behavior on width { AFast {} }
        Ic { anchors.centerIn: parent; name: "check"; size: 16; color: Col.p; visible: s.on && !Mat.on; opacity: s.on ? 1 : 0 }
    }
    MouseArea { id: area; anchors.fill: parent; enabled: s.enabled; cursorShape: Qt.PointingHandCursor; onClicked: s.toggled() }
}
