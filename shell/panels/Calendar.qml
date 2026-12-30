import QtQuick
import Quickshell
import qs.core
import qs.ui
import qs.services

// el mes y las tareas del día elegido
Layer {
    name: "calendar"
    place: "at"
    color: Col.mid
    pad: 12
    content: Component {
        PopBody {
            id: b
            start: grid
            property string sel: Agenda.today
            // desde el calendario del escritorio llega el día pulsado
            Component.onCompleted: if (/^\d{4}-\d\d-\d\d$/.test(Ui.arg ?? "")) pick(day(Ui.arg))
            property int year: Agenda.date.getFullYear()
            property int month: Agenda.date.getMonth()
            readonly property int lead: (new Date(year, month, 1).getDay() - Tr.loc.firstDayOfWeek + 7) % 7
            readonly property int days: new Date(year, month + 1, 0).getDate()
            readonly property var busy: { const o = {}; for (const i of Agenda.items) if (!i.done) o[i.day] = true; return o; }
            readonly property var list: { Agenda.items; return Agenda.on(sel); }
            title: Tr.cap(Tr.date(new Date(year, month, 1), year === Agenda.date.getFullYear() ? "MMMM" : "MMMM yyyy"))
            tools: [
                IcBtn { visible: b.sel !== Agenda.today || b.month !== Agenda.date.getMonth() || b.year !== Agenda.date.getFullYear(); icon: "today"; tip: Tr.t("Hoy"); onClicked: b.pick(new Date()) },
                IcBtn { icon: "chevron_left"; tip: Tr.t("Mes anterior"); onClicked: b.turn(-1) },
                IcBtn { icon: "chevron_right"; tip: Tr.t("Mes siguiente"); onClicked: b.turn(1) }
            ]
            function turn(n) { const d = new Date(year, month + n, 1); year = d.getFullYear(); month = d.getMonth(); }
            function pick(d) { sel = Agenda.iso(d); year = d.getFullYear(); month = d.getMonth(); }
            function day(s) { const p = s.split("-"); return new Date(+p[0], p[1] - 1, +p[2]); }
            // «17:00 dentista» o «en 10 min salir» llevan hora; lo demás es una tarea sin hora
            function add(s) {
                s = s.trim();
                if (!s) return;
                const today = sel === Agenda.today, r = sel < Agenda.today ? null : Agenda.parse(s, today ? undefined : day(sel).getTime());
                const timed = r && (r[2] ? today && /^(en|in)\s|^\d+([.,]\d+)?\s*(h|horas?|hours?|m|min|minutos?|minutes?)(\s|$)/i.test(s) : /^\D*\d{1,2}[:.]\d\d/.test(s) || /^(mañana|manana|tomorrow|tmr)\s+\d/i.test(s));
                if (timed) { Agenda.add(r[0], r[1], "", r[2]); pick(new Date(r[1])); }
                else Agenda.add(s, 0, sel, false);
            }

            Grid {
                id: grid
                property bool keyed: false
                width: parent.width
                columns: 7
                columnSpacing: 2; rowSpacing: 2
                readonly property real cell: (width - 12) / 7

                activeFocusOnTab: true
                onActiveFocusChanged: if (!activeFocus) keyed = false
                function move(n) { keyed = true; const d = b.day(b.sel); d.setDate(d.getDate() + n); b.pick(d); }
                Keys.onLeftPressed: move(-1)
                Keys.onRightPressed: move(1)
                Keys.onUpPressed: move(-7)
                Keys.onDownPressed: move(7)
                Keys.onPressed: k => {
                    if (k.key !== Qt.Key_PageUp && k.key !== Qt.Key_PageDown) return;
                    b.turn(k.key === Qt.Key_PageUp ? -1 : 1);
                    k.accepted = true;
                }
                Repeater {
                    model: 7
                    Tx { required property int index; width: grid.cell; height: 32; horizontalAlignment: Text.AlignHCenter; size: 13; w: 600; color: Col.soft; text: Tr.loc.dayName((Tr.loc.firstDayOfWeek + index) % 7, Locale.NarrowFormat).toUpperCase() }
                }
                Repeater { model: b.lead; Item { width: grid.cell; height: 32 } }
                Repeater {
                    model: b.days
                    Rectangle {
                        id: c
                        required property int index
                        readonly property string iso: b.year + "-" + String(b.month + 1).padStart(2, "0") + "-" + String(index + 1).padStart(2, "0")
                        readonly property bool on: iso === b.sel
                        readonly property bool today: iso === Agenda.today
                        width: grid.cell; height: 32; radius: Mat.on && !Mat.raw ? 10 : 16
                        Relief { on: c.on }
                        color: on ? Col.p : da.containsMouse ? Col.top : "transparent"
                        border.width: grid.keyed && on ? 3 : b.busy[iso] ? 2 : 0
                        border.color: Col.t
                        Accessible.role: Accessible.Button
                        Accessible.name: Tr.date(b.day(iso), "dddd d MMMM")
                        Tx { anchors.centerIn: parent; text: c.index + 1; size: 14; w: c.on || c.today ? 800 : 400; color: c.on ? Col.inkP : c.today ? Col.pi : Col.on; font.features: ({ "tnum": 1 }) }
                        MouseArea { id: da; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.sel = c.iso }
                    }
                }
            }
            Head { width: parent.width; text: b.sel === Agenda.today ? Tr.t("Hoy") : Tr.cap(Tr.date(b.day(b.sel), "dddd d")) }
            LGroup {
                width: parent.width
                LItem { visible: b.list.length === 0; icon: "event_available"; title: Tr.t("Nada pendiente") }
                Repeater {
                    model: ScriptModel { values: b.list; objectProp: "id" }
                    LItem {
                        id: it
                        required property var modelData
                        press: true
                        icon: modelData.done ? "task_alt" : modelData.timer ? "timer" : modelData.due ? "event" : "radio_button_unchecked"
                        title: modelData.text || Tr.t("Temporizador")
                        sub: modelData.due ? Tr.date(new Date(modelData.due), "HH:mm") : Tr.t("Sin hora")
                        opacity: modelData.done ? 0.6 : 1
                        onClicked: Agenda.flip(modelData.id)
                        IcBtn { size: 34; icon: "close"; tip: Tr.t("Borrar %1", it.title); onClicked: Agenda.drop(it.modelData.id) }
                    }
                }
            }
            Field {
                id: task
                width: parent.width
                hint: Tr.t("Añadir tarea")
                onAccepted: { b.add(text); text = ""; }
                IcBtn { on: true; icon: "add"; tip: Tr.t("Añadir"); onClicked: task.accepted() }
            }
        }
    }
}
