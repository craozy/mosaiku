import QtQuick
import qs.core

// fila de una LGroup. A la derecha va lo que se ponga dentro
Rectangle {
    id: r
    readonly property bool isRow: true
    property string title
    property string sub
    property string icon
    property Component lead
    property bool on: false
    property bool press: false          // toda la fila se pulsa
    property bool rich: false
    property real lines: 2
    default property alias tail: end.data
    property alias body: under.data     // debajo del texto, a todo lo ancho
    signal clicked(var mouse)
    readonly property bool first: parent?.rows ? parent.rows[0] === r : true
    readonly property bool last: parent?.rows ? parent.rows[parent.rows.length - 1] === r : true
    width: parent?.width ?? 300
    implicitHeight: Math.max(54, col.implicitHeight + 20, end.implicitHeight + 16)
    readonly property real big: on ? Math.min(28, height / 2) : 20
    topLeftRadius: on || first ? big : 6; topRightRadius: topLeftRadius
    bottomLeftRadius: on || last ? big : 6; bottomRightRadius: bottomLeftRadius
    color: on ? Col.sc : Col.high
    Behavior on color { ATint {} }
    Behavior on topLeftRadius { AFast {} }
    Behavior on bottomLeftRadius { AFast {} }
    activeFocusOnTab: press
    Accessible.role: press ? Accessible.Button : Accessible.StaticText
    Accessible.name: title
    Keys.onReturnPressed: if (press) r.clicked(null)
    Keys.onSpacePressed: if (press) r.clicked(null)
    Rectangle { anchors.fill: parent; topLeftRadius: r.topLeftRadius; topRightRadius: r.topRightRadius; bottomLeftRadius: r.bottomLeftRadius; bottomRightRadius: r.bottomRightRadius; color: Col.on; opacity: r.press && area.containsMouse ? 0.06 : 0; Behavior on opacity { AFade {} } }
    Rectangle { anchors.fill: parent; radius: 20; color: "transparent"; border.width: 3; border.color: Col.t; visible: r.activeFocus }
    MouseArea { id: area; anchors.fill: parent; enabled: r.press; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: m => r.clicked(m) }
    Loader { id: ld; sourceComponent: r.lead; x: 16; anchors.verticalCenter: parent.verticalCenter; width: item ? item.implicitWidth || item.width : 0 }
    Ic { id: ic; visible: r.icon !== "" && !r.lead; name: r.icon; color: r.on ? Col.inkSc : Col.on; x: 16; anchors.verticalCenter: parent.verticalCenter; width: visible ? 24 : 0 }
    Column {
        id: col
        anchors.verticalCenter: parent.verticalCenter
        x: 16 + (r.lead ? ld.width + 14 : ic.visible ? 38 : 0)
        width: r.width - x - 16 - (end.width > 0 ? end.width + 12 : 0)
        spacing: 1
        Tx { visible: text !== ""; text: r.title; width: parent.width; w: r.sub ? 500 : 400; color: r.on ? Col.inkSc : Col.on }
        Tx { visible: text !== ""; text: r.sub; width: parent.width; size: 13; color: r.on ? Col.inkSc : Col.soft; wrapMode: Text.WordWrap; maximumLineCount: r.lines }
        Item { id: under; width: parent.width; height: childrenRect.height; visible: children.length > 0 }
    }
    Row { id: end; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 8 }
}
