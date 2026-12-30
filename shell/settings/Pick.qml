import QtQuick
import qs.core
import qs.ui

// botón que despliega una lista. options = [{ v, t, s }]
Rectangle {
    id: p
    property var options: []
    property var value
    property string text: options.find(o => o.v === value)?.t ?? String(value ?? "")
    property string tip
    property bool fonts: false
    property string icon
    property real max: 260
    signal pick(var v)
    readonly property bool open: Act.menu?.from === p
    implicitHeight: 40
    implicitWidth: Math.min(max, t.implicitWidth + 58 + (icon ? 28 : 0))
    radius: Mat.raw ? height / 2 : Mat.on ? 13 : open ? 14 : 20
    transform: Translate { x: Mat.raw ? y : 0; y: Mat.on && ar.pressed ? Mat.key : 0 }
    Relief { down: ar.pressed; on: p.enabled }
    color: enabled ? Col.sc : Col.a(Col.on, 0.08)
    Behavior on radius { AFast {} }
    activeFocusOnTab: enabled
    Accessible.role: Accessible.ComboBox
    Accessible.name: tip ? tip + ": " + text : text
    function drop() { Act.menu = open ? null : { from: p, options: p.options, value: p.value, fonts: p.fonts, pick: v => p.pick(v) }; }
    Keys.onReturnPressed: drop()
    Keys.onSpacePressed: drop()
    Keys.onDownPressed: drop()
    Rectangle { anchors.fill: parent; radius: parent.radius; color: Col.inkSc; opacity: ar.pressed ? 0.14 : ar.containsMouse ? 0.08 : 0 }
    Rectangle { anchors.fill: parent; anchors.margins: -3; radius: parent.radius + 3; color: "transparent"; border.width: 3; border.color: Col.t; visible: p.activeFocus }
    Ic { id: ic; visible: p.icon !== ""; x: 14; name: p.icon; size: 20; color: Col.inkSc; anchors.verticalCenter: parent.verticalCenter; width: visible ? 20 : 0 }
    Tx { id: t; text: p.text; w: 600; color: Col.inkSc; anchors { left: ic.right; leftMargin: ic.visible ? 8 : 2; right: ex.left; rightMargin: 4; verticalCenter: parent.verticalCenter } }
    Ic { id: ex; name: "keyboard_arrow_down"; size: 22; color: Col.inkSc; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } rotation: p.open ? 180 : 0; Behavior on rotation { AFast {} } }
    MouseArea { id: ar; anchors.fill: parent; enabled: p.enabled; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: p.drop() }
}
