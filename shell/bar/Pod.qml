import QtQuick
import qs.core
import qs.ui

// la pieza que se pulsa dentro de un grupo de la barra
Rectangle {
    id: p
    property bool on: false
    property real thick: 0              // en relieve, lo que sobresale
    property bool inert: false          // vista previa: se ve, no se toca
    property real pad: 11
    property color ink: on ? Mat.raw ? Mat.paper : Col.inkPc : Col.on
    property string tip
    property alias hovered: area.containsMouse
    default property alias content: row.data
    property alias gap: row.spacing
    signal clicked(var mouse)
    signal wheel(int dir)
    height: 40
    width: Math.max(40, row.implicitWidth + pad * 2)
    radius: Mat.raw ? 20 : Mat.on ? 13 : on ? 13 : 20
    color: on ? Mat.raw ? Mat.ink : Col.pc : "transparent"
    Behavior on radius { AFast {} }
    Behavior on color { ATint {} }
    Accessible.role: Accessible.Button
    Accessible.name: tip
    Relief { on: p.thick > 0; h: p.thick }
    Rectangle { anchors.fill: parent; radius: parent.radius; color: p.ink; opacity: area.pressed ? 0.14 : area.containsMouse ? 0.09 : 0; Behavior on opacity { AFade {} } }
    Row { id: row; anchors.centerIn: parent; height: parent.height; spacing: 7 }
    MouseArea {
        id: area
        anchors.fill: parent
        enabled: !p.inert
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: m => p.clicked(m)
        property int sum: 0
        onWheel: w => { sum += w.angleDelta.y; while (Math.abs(sum) >= 120) { p.wheel(sum > 0 ? 1 : -1); sum += sum > 0 ? -120 : 120; } }
    }
}
