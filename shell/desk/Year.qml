import QtQuick
import Quickshell.Io
import qs.core
import qs.ui
import qs.services

// un año de uso del equipo: una casilla por día, más viva cuantas más horas
Column {
    id: yr
    required property var card
    property var hours: null            // null: aún no se sabe
    readonly property int weeks: 53
    readonly property real cell: (card.inner - (weeks - 1) * 2) / weeks
    readonly property var start: { const t = new Date(card.d.getFullYear(), card.d.getMonth(), card.d.getDate()); const w = (t.getDay() - Tr.loc.firstDayOfWeek % 7 + 7) % 7; t.setDate(t.getDate() - w - (weeks - 1) * 7); return t; }
    readonly property bool some: !!hours && Object.keys(hours).length > 0
    readonly property real total: some ? Object.values(hours).reduce((a, b) => a + b, 0) : 0
    width: card.inner
    spacing: 8
    Item {
        width: parent.width; height: 20
        Tx { text: Tr.t("Un año de uso del equipo"); size: 14; w: 600; color: Col.soft }
        Tx { anchors.right: parent.right; visible: yr.some; text: Tr.t("%1 h", Math.round(yr.total)); size: 14; w: 700 }
    }
    Item {
        id: gr
        readonly property string last: Agenda.today
        width: parent.width; height: 7 * (yr.cell + 2) - 2
        Repeater {
            model: yr.start ? yr.weeks * 7 : 0
            Rectangle {
                required property int index
                readonly property string day: Agenda.iso(new Date(yr.start.getFullYear(), yr.start.getMonth(), yr.start.getDate() + index))
                readonly property real h: yr.hours?.[day] ?? 0
                x: Math.floor(index / 7) * (yr.cell + 2); y: index % 7 * (width + 2)
                width: yr.cell; height: width
                radius: width * 0.3
                visible: day <= gr.last
                color: h > 0 ? (Mat.on ? Mat.mix(Mat.rail, Mat.edge(Col.p), Math.min(1, 0.3 + h / 10 * 0.7)) : Col.p) : Mat.on ? Mat.rail : Col.top
                opacity: h > 0 && !Mat.on ? Math.min(1, 0.3 + h / 10 * 0.7) : 1
            }
        }
    }
    Tx { visible: yr.hours !== null && !yr.some; width: parent.width; text: Tr.t("Todavía no hay días apuntados"); size: 13; color: Col.soft }
    MouseArea { parent: yr.card; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: yr.card.open("activity") }
    Timer { interval: 3600000; repeat: true; triggeredOnStart: true; running: true; onTriggered: ask.running = true }
    Process { id: ask; command: [Env.bin, "activity"]; stdout: StdioCollector { onStreamFinished: { try { yr.hours = JSON.parse(text); } catch (e) {} } } }
}
