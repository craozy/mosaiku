import QtQuick
import qs.core
import qs.ui

// un aviso dentro de una página
Rectangle {
    id: n
    property string text
    property string icon: "info"
    property bool bad: false
    default property alias extra: ex.data
    width: parent?.width ?? 400
    implicitHeight: Math.max(tx.height, 24, ex.height) + 24
    radius: Mat.on ? 16 : 20
    Rim { border.width: Mat.bw }
    color: bad ? Col.ec : Col.tc
    Ic { x: 16; anchors.verticalCenter: parent.verticalCenter; name: n.icon; color: tx.color }
    Tx { id: tx; x: 54; width: n.width - x - 16 - (ex.width ? ex.width + 12 : 0); anchors.verticalCenter: parent.verticalCenter; text: n.text; size: 14; wrapMode: Text.WordWrap; color: n.bad ? Col.inkEc : Col.inkTc }
    Row { id: ex; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } spacing: 6 }
}
