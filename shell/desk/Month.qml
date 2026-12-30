import QtQuick
import qs.core
import qs.ui
import qs.services

// el mes. La rueda pasa de mes; pulsar un día abre el calendario en él
Column {
    id: m
    required property var card
    property int off: 0
    readonly property var first: new Date(card.d.getFullYear(), card.d.getMonth() + off, 1)
    readonly property int start: Tr.loc.firstDayOfWeek % 7
    readonly property int lead: (first.getDay() - start + 7) % 7
    readonly property int days: new Date(first.getFullYear(), first.getMonth() + 1, 0).getDate()
    readonly property int rows: Math.ceil((lead + days) / 7)
    readonly property real cw: (card.inner - 12) / 7
    readonly property real ch: (222 - 28 - 2 * rows) / rows     // siempre ocupa lo mismo, tenga cuatro semanas o seis
    readonly property string month: Agenda.iso(first).slice(0, 8)
    width: card.inner
    Tx { height: 28; width: parent.width; verticalAlignment: Text.AlignTop; text: Tr.cap(Tr.date(m.first, Tr.lang === "es" ? "MMMM 'de' yyyy" : "MMMM yyyy")); size: 14; w: 600; color: Col.soft }
    Item {
        width: parent.width; height: 222
        Row { spacing: 2; Repeater { model: 7; Tx { required property int index; width: m.cw; height: 28; horizontalAlignment: Text.AlignHCenter; text: Tr.loc.dayName((m.start + index) % 7, 2).slice(0, Tr.lang === "es" ? 1 : 2).toUpperCase(); size: 13; w: 600; color: Col.soft } } }
        Repeater {
            model: m.days
            Rectangle {
                id: c
                required property int index
                readonly property string iso: m.month + String(index + 1).padStart(2, "0")
                readonly property bool today: iso === Agenda.today
                readonly property bool some: Agenda.items.some(i => i.day === iso && !i.done)
                x: (m.lead + index) % 7 * (m.cw + 2)
                y: 30 + Math.floor((m.lead + index) / 7) * (m.ch + 2)
                width: m.cw; height: m.ch
                radius: Mat.on && !Mat.raw ? 11 : 16
                Relief { on: c.today; h: 2; line: c.some ? 2 : 0; ring: Col.t }
                color: today ? Col.p : ma.containsMouse ? Col.top : "transparent"
                border.width: some ? 2 : 0
                border.color: Col.t
                Tx { anchors.centerIn: parent; text: c.index + 1; size: 14; w: c.today ? 800 : 400; color: c.today ? Col.inkP : Col.on; font.features: ({ "tnum": 1 }) }
                MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: m.card.open("calendar", c.iso) }
            }
        }
        WheelHandler { onWheel: e => m.off += e.angleDelta.y > 0 ? -1 : 1 }
        HoverHandler { onHoveredChanged: if (!hovered) m.off = 0 }
    }
}
