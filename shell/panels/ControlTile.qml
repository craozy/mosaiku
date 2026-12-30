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
    property bool deep: false           // tiene detalles: en relieve lleva su flecha
    property string fig: "c9"
    readonly property color ink: !enabled ? Col.line : on ? Col.inkP : Col.on
    implicitHeight: 64
    radius: Mat.raw ? 22 : Mat.on ? 16 : area.pressed ? 14 : on ? 18 : 32
    color: on ? Col.p : Mat.on ? Col.sc : Col.high
    scale: area.pressed && !Mat.on ? 0.98 : 1
    transform: Translate { x: Mat.raw ? y : 0; y: Mat.on && (area.pressed || t.on && !Mat.raw) ? 2 : 0 }
    Relief { down: area.pressed || t.on; on: t.enabled || Mat.raw; h: t.enabled ? Mat.key : 1 }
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
    MShape { visible: Mat.on; rim: true; x: 10; anchors.verticalCenter: parent.verticalCenter; width: 38; height: 38; shape: t.on ? t.fig : "circle"; color: t.on ? Mat.raw ? Mat.paper : Mat.edge(Col.p) : Mat.raw ? Col.top : Col.high }
    Ic { id: ic; x: Mat.on ? 17 : 18; anchors.verticalCenter: parent.verticalCenter; name: t.icon; size: 24; color: Mat.on && t.on && !Mat.raw ? "white" : t.ink }
    Ic { id: arrow; visible: Mat.on && t.deep && t.enabled; anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } name: "chevron_right"; size: 20; color: t.ink }
    Column {
        anchors { left: ic.right; leftMargin: Mat.on ? 10 : 12; right: parent.right; rightMargin: arrow.visible ? 25 : Mat.on ? 8 : 14; verticalCenter: parent.verticalCenter }
        Tx { width: parent.width; text: t.title; w: 600; size: Mat.on ? 14 : 15; color: t.ink }
        Tx { width: parent.width; text: t.sub; size: 13; color: t.ink; opacity: 0.85 }
    }
    MouseArea { anchors { right: parent.right; top: parent.top; bottom: parent.bottom } width: 34; visible: arrow.visible; z: 2; cursorShape: Qt.PointingHandCursor; onClicked: t.more(); Accessible.role: Accessible.Button; Accessible.name: t.title + ". " + Tr.t("Más opciones") }
    MouseArea { id: area; anchors.fill: parent; enabled: t.enabled; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: m => m.button === Qt.RightButton ? t.more() : t.clicked() }
}
