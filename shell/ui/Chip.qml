import QtQuick
import qs.core

Rectangle {
    id: c
    property string text
    property string icon
    property color dot: "transparent"
    property bool on: false
    property alias hovered: area.containsMouse
    signal clicked()
    implicitHeight: 34
    implicitWidth: row.implicitWidth + 24
    radius: on ? height / 2 : 9
    color: on ? Col.sc : "transparent"
    border.width: on ? 0 : 1
    border.color: Col.thin
    Behavior on radius { AFast {} }
    Behavior on color { ATint {} }
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: text
    Keys.onReturnPressed: c.clicked()
    Keys.onSpacePressed: c.clicked()
    Rectangle { anchors.fill: parent; radius: parent.radius; color: Col.on; opacity: area.containsMouse ? 0.07 : 0 }
    Rectangle { anchors.fill: parent; radius: parent.radius; color: "transparent"; border.width: 3; border.color: Col.t; visible: c.activeFocus }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 7
        Rectangle { visible: c.dot.a > 0; width: 16; height: 16; radius: c.on ? 5 : 8; color: c.dot; anchors.verticalCenter: parent.verticalCenter; Behavior on radius { AFast {} } }
        Ic { visible: c.icon !== ""; name: c.icon; size: 18; color: c.on ? Col.inkSc : Col.on; anchors.verticalCenter: parent.verticalCenter }
        Tx { text: c.text; size: 14; w: 500; color: c.on ? Col.inkSc : Col.on; anchors.verticalCenter: parent.verticalCenter }
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: c.clicked() }
}
