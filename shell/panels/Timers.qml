import QtQuick
import Quickshell
import qs.core
import qs.ui
import qs.services

// temporizadores y recordatorios
Layer {
    name: "timer"
    place: "at"
    color: Col.mid
    pad: 12
    content: Component {
        PopBody {
            id: b
            readonly property var lead: Agenda.pending.find(i => i.timer) ?? Agenda.next
            property bool lost: false       // no se entendió la hora
            title: Tr.t("Temporizadores")
            function when(i) { const d = new Date(i.due); return i.day === Agenda.today ? Tr.date(d, "HH:mm") : i.due - Agenda.now < 6 * 86400000 ? Tr.cap(Tr.date(d, "dddd, HH:mm")) : Tr.cap(Tr.date(d, "ddd d MMM, HH:mm")); }

            Item {
                width: parent.width; height: 190
                MShape {
                    anchors.centerIn: parent
                    width: 190; height: 190; shape: "c12"; color: Col.pc; thick: 8
                    NumberAnimation on turn { running: !Mat.on && !!b.lead?.timer && !Game.rest; from: 0; to: 360; duration: 30000; loops: Animation.Infinite }
                }
                Column {
                    anchors.centerIn: parent
                    width: 150
                    Ic { visible: !b.lead; anchors.horizontalCenter: parent.horizontalCenter; name: "timer"; size: 52; color: Col.inkPc }
                    Tx { width: parent.width; horizontalAlignment: Text.AlignHCenter; visible: !!b.lead; size: text.length > 5 ? 34 : 44; w: 800; color: Col.inkPc; font.features: ({ "tnum": 1 }); text: !b.lead ? "" : b.lead.timer ? Agenda.left(b.lead.due - Agenda.now) : Tr.date(new Date(b.lead.due), "HH:mm") }
                    Tx { width: parent.width; horizontalAlignment: Text.AlignHCenter; color: Col.inkPc; text: b.lead ? b.lead.text || Tr.t("Temporizador") : Tr.t("Sin temporizadores") }
                }
            }
            Seg {
                width: parent.width
                fill: true
                options: [{ v: 5, t: Tr.t("%1 min", 5) }, { v: 15, t: "15" }, { v: 25, t: "25" }, { v: 60, t: "60" }]
                onPick: v => Agenda.add("", Date.now() + v * 60000, "", true)
            }
            LGroup {
                width: parent.width
                visible: Agenda.pending.length > 0
                Repeater {
                    model: ScriptModel { values: Agenda.pending; objectProp: "id" }
                    LItem {
                        id: it
                        required property var modelData
                        icon: modelData.timer ? "timer" : "alarm"
                        title: modelData.text || Tr.t("Temporizador")
                        sub: b.when(modelData)
                        Btn { implicitHeight: 34; pad: 14; text: "+5"; label.font.features: ({ "tnum": 1 }); Accessible.name: Tr.t("Cinco minutos más"); onClicked: Agenda.snooze(it.modelData.id, 5) }
                        IcBtn { size: 34; icon: "close"; tip: Tr.t("Borrar %1", it.title); onClicked: Agenda.drop(it.modelData.id) }
                    }
                }
            }
            Field {
                id: rem
                width: parent.width
                hint: Tr.t("mañana 9 gimnasio")
                onTextChanged: b.lost = false
                onAccepted: {
                    if (!text.trim()) return;
                    const r = Agenda.parse(text);
                    if (!r) { b.lost = true; return; }
                    Agenda.add(r[0], r[1], "", r[2]);
                    text = "";
                }
                IcBtn { on: true; icon: "add"; tip: Tr.t("Añadir"); onClicked: rem.accepted() }
            }
            Tx { visible: b.lost; width: parent.width; leftPadding: 18; rightPadding: 18; size: 13; color: Col.e; wrapMode: Text.Wrap; text: Tr.t("Empieza por cuándo: «25 té», «18:30 llamar» o «mañana 9 gimnasio»") }
        }
    }
}
