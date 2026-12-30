import QtQuick
import QtQuick.Effects
import qs.core
import qs.ui

// lista que se abre junto a un botón: rows = [{ v, t, s, i }]
Item {
    id: m
    property var rows: []
    property var value
    property Item from                  // el botón que la abrió
    property bool open: false
    signal pick(var v)
    anchors.fill: parent
    visible: open || card.opacity > 0
    z: 5
    function show(item) { from = item; const p = item.mapToItem(m, item.width / 2, 0); card.cx = p.x; card.top_ = p.y; card.end = item.mapToItem(m, 0, item.height).y; open = true; Qt.callLater(() => { const all = list.rows; (all.find(r => r.on) ?? all[0])?.forceActiveFocus(); }); }
    function hide() { open = false; }
    MouseArea { anchors.fill: parent; enabled: m.open; onClicked: m.hide() }
    Rectangle {
        id: card
        property real cx: 0
        property real top_: 0
        property real end: 0
        readonly property bool up: end + height + 20 > m.height
        width: 320
        height: Math.min(m.height - 24, list.height + 20)
        x: Math.max(12, Math.min(m.width - width - 12, cx - width / 2))
        y: up ? Math.max(12, top_ - height - 10) : end + 10
        radius: Mat.on ? 20 : 28
        color: Mat.paint("pick", Col.low)
        Relief { h: Mat.pod }
        opacity: m.open ? 1 : 0
        scale: m.open ? 1 : 0.94
        transformOrigin: up ? Item.Bottom : Item.Top
        Behavior on opacity { AFade {} }
        Behavior on scale { AFast {} }
        RectangularShadow { visible: !Mat.raw; anchors.fill: parent; z: -1; radius: 28; blur: 28; offset.y: 6; color: Qt.rgba(0, 0, 0, 0.38) }
        Flickable {
            anchors.fill: parent
            anchors.margins: 10
            contentHeight: list.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            LGroup {
                id: list
                width: parent.width
                Repeater {
                    model: m.rows
                    LItem {
                        id: r
                        required property var modelData
                        title: modelData.t; sub: modelData.s ?? ""; icon: modelData.i ?? ""
                        on: modelData.v === m.value
                        press: true
                        onClicked: { m.hide(); m.pick(modelData.v); }
                        // con la lista abierta, el foco no sale de ella
                        function step(d) { const all = list.rows, n = all.length; all[(all.indexOf(r) + d + n) % n].forceActiveFocus(); }
                        Keys.onUpPressed: step(-1)
                        Keys.onDownPressed: step(1)
                        Keys.onTabPressed: step(1)
                        Keys.onBacktabPressed: step(-1)
                    }
                }
            }
        }
    }
}
