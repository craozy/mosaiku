import QtQuick
import QtQuick.Effects
import qs.core
import qs.services
import qs.ui

// la lista de un Pick, encima de toda la ventana
FocusScope {
    id: m
    readonly property var d: Act.menu
    readonly property var from: d.from
    readonly property bool find: d.options.length > 12
    readonly property var shown: {
        const q = Apps.fold(q_.text.trim());
        return q ? d.options.filter(o => Apps.fold(o.t + " " + (o.s ?? "")).includes(q)) : d.options;
    }
    anchors.fill: parent
    focus: true
    Component.onCompleted: { if (find) q_.grab(); else ls.forceActiveFocus(); ls.currentIndex = Math.max(0, shown.findIndex(o => o.v === d.value)); ls.positionViewAtIndex(ls.currentIndex, ListView.Center); ready = true; }
    property bool ready: false
    function close() { const f = from; Act.menu = null; f?.forceActiveFocus(); }
    function take(i) { const o = shown[i], f = d.pick; if (!o) return; close(); f(o.v); }
    Keys.onEscapePressed: close()
    Keys.onUpPressed: ls.decrementCurrentIndex()
    Keys.onDownPressed: ls.incrementCurrentIndex()
    Keys.onReturnPressed: take(ls.currentIndex)
    Keys.onTabPressed: {}
    MouseArea { anchors.fill: parent; onPressed: m.close(); onWheel: {} }
    Item {
        id: box
        readonly property point at: m.from.mapToItem(m, 0, 0)
        readonly property real want: ls.contentHeight + (m.find ? 60 : 0) + 16
        readonly property real below: m.height - at.y - m.from.height - 18
        readonly property bool up: below < Math.min(want, 260) && at.y > below
        width: Math.min(m.width - 24, Math.max(m.from.width, 330))
        height: Math.min(want, 380, up ? at.y - 18 : below)
        x: Math.max(12, Math.min(m.width - width - 12, at.x + m.from.width - width))
        y: up ? at.y - height - 6 : at.y + m.from.height + 6
        scale: m.ready ? 1 : 0.92
        opacity: m.ready ? 1 : 0
        transformOrigin: up ? Item.Bottom : Item.Top
        Behavior on scale { AFast {} }
        Behavior on opacity { AFade {} }
        RectangularShadow { anchors.fill: parent; radius: Mat.on ? 18 : 24; blur: 24; offset.y: Mat.on ? 14 : 5; color: Mat.on ? Mat.cast : Qt.rgba(0, 0, 0, 0.4) }
        Rectangle { anchors.fill: parent; radius: Mat.on ? 18 : 24; color: Col.mid; border.width: Mat.on ? 0 : 1; border.color: Col.thin; Relief { h: Mat.pod } }
        MouseArea { anchors.fill: parent; onWheel: {} }
        Field { id: q_; visible: m.find; x: 8; y: 8; width: parent.width - 16; implicitHeight: 44; hint: Tr.t("Buscar"); icon: "search"; onTextChanged: ls.currentIndex = 0; onAccepted: m.take(ls.currentIndex) }
        ListView {
            id: ls
            anchors { fill: parent; margins: 8; topMargin: m.find ? 60 : 8 }
            clip: true
            model: m.shown
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: 0
            delegate: Rectangle {
                id: o
                required property var modelData
                required property int index
                readonly property bool on: modelData.v === m.d.value
                width: ls.width
                height: tx.implicitHeight + 18
                radius: on && !Mat.on ? height / 2 : 12
                color: on ? (Mat.on ? Col.p : Col.sc) : "transparent"
                Relief { on: o.on; h: 2 }
                Rectangle { anchors.fill: parent; radius: parent.radius; color: Col.on; opacity: o.ListView.isCurrentItem ? 0.1 : oa.containsMouse ? 0.06 : 0 }
                Column {
                    id: tx
                    x: 14; width: parent.width - 28 - (o.on ? 26 : 0)
                    anchors.verticalCenter: parent.verticalCenter
                    Tx { width: parent.width; text: o.modelData.t; w: 500; wrapMode: Text.Wrap; maximumLineCount: 2; color: o.on ? Col.inkSc : Col.on; font.family: m.d.fonts ? o.modelData.v : Cfg.d.font }
                    Tx { width: parent.width; visible: !!o.modelData.s; text: o.modelData.s ?? ""; size: 13; color: o.on ? Col.inkSc : Col.soft }
                }
                Ic { visible: o.on; name: "check"; size: 20; color: Col.inkSc; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } }
                MouseArea { id: oa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: m.take(o.index) }
            }
        }
        Tx { visible: !m.shown.length; anchors.centerIn: ls; text: Tr.t("Nada con ese nombre"); color: Col.soft }
    }
}
