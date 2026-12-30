import QtQuick
import qs.core

Rectangle {
    property alias text: t.text
    implicitWidth: Math.max(30, t.implicitWidth + 18); implicitHeight: 28
    radius: 9
    color: Mat.on ? Col.sc : Col.top
    Relief {}
    Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: -2 } height: 10; radius: 9; color: Col.thin; visible: !Mat.on; z: -1 }
    Tx { id: t; anchors.centerIn: parent; size: 13; w: 700 }
}
