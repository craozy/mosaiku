import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.ui
import qs.services

// cuánto se usa el equipo (un año de encendidos) y qué está gastando ahora
Layer {
    name: "activity"
    place: "at"
    color: Col.mid
    pad: 12
    content: Component {
        PopBody {
            id: b
            wide: 608
            title: Tr.t("Actividad")
            property string tab: Ui.arg === "run" ? "run" : "use"

            Row {
                spacing: 14
                MShape { width: 64; height: 64; shape: "c9"; color: Col.tc; Tx { anchors.centerIn: parent; text: Env.user.charAt(0).toUpperCase(); size: 26; w: 700; color: Col.inkTc } }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Tx { text: Env.user; w: 700 }
                    Tx { color: Col.soft; text: b.tab === "use" ? Tr.t("Horas de uso de este equipo") : Tr.t("Lo que está en marcha ahora") }
                }
            }
            Loader { width: parent.width; sourceComponent: b.tab === "use" ? use : run }
            Seg { options: [{ v: "use", t: Tr.t("Último año") }, { v: "run", t: Tr.t("Procesos") }]; h: 34; value: b.tab; onPick: v => b.tab = v }

            // ---- un cuadro por día, 52 semanas; las columnas son semanas
            Component {
                id: use
                Column {
                    id: u
                    property var hours: ({})
                    property bool read: false
                    readonly property int cols: 52
                    readonly property real cell: (width - (cols - 1) * 3) / cols
                    readonly property var start: { const d = new Date(Agenda.date); d.setHours(12, 0, 0, 0); d.setDate(d.getDate() - (d.getDay() - Tr.loc.firstDayOfWeek + 7) % 7 - (cols - 1) * 7); return d; }
                    readonly property real total: Object.values(hours).reduce((a, v) => a + v, 0)
                    readonly property int used: Object.values(hours).filter(v => v > 0).length
                    property int over: -1
                    function at(i) { const d = new Date(start); d.setDate(d.getDate() + i); return d; }
                    function num(v) { return Tr.loc.toString(v, "f", v < 100 ? 1 : 0); }
                    spacing: 10
                    Process { running: true; command: [Env.bin, "activity"]; stdout: StdioCollector { onStreamFinished: { try { u.hours = JSON.parse(text); } catch (e) {} u.read = true; } } }
                    Grid {
                        rows: 7
                        flow: Grid.TopToBottom
                        spacing: 3
                        Repeater {
                            model: u.cols * 7
                            Rectangle {
                                required property int index
                                readonly property real h: u.hours[Agenda.iso(u.at(index))] ?? 0
                                width: u.cell; height: u.cell; radius: 3
                                visible: u.at(index) <= Agenda.date || Agenda.iso(u.at(index)) === Agenda.today
                                color: h > 0 ? Col.a(Col.p, 0.25 + 0.75 * Math.min(1, h / 12)) : Col.top
                                border.width: u.over === index ? 2 : 0
                                border.color: Col.t
                            }
                        }
                        HoverHandler {
                            onPointChanged: { const k = u.cell + 3, i = Math.floor(point.position.x / k) * 7 + Math.floor(point.position.y / k); u.over = hovered && i >= 0 && i < u.cols * 7 && u.at(i) <= new Date() ? i : -1; }
                            onHoveredChanged: if (!hovered) u.over = -1
                        }
                    }
                    Tx {
                        width: parent.width; size: 13; color: Col.soft
                        text: !u.read ? Tr.t("Leyendo…")
                            : u.over >= 0 ? Tr.cap(Tr.date(u.at(u.over), "dddd d MMMM")) + " · " + Tr.t("%1 h", u.num(u.hours[Agenda.iso(u.at(u.over))] ?? 0))
                            : u.used === 1 ? Tr.t("%1 h en un día", u.num(u.total)) : u.used ? Tr.t("%1 h en %2 días, %3 h al día", u.num(u.total), u.used, u.num(u.total / u.used)) : Tr.t("Todavía no hay ningún registro")
                    }
                }
            }

            // ---- los procesos de la persona. El uso sale de comparar dos lecturas
            Component {
                id: run
                Column {
                    id: r
                    property string by: "cpu"
                    property var was: null
                    property var list: []
                    property string ask: ""         // a cuál se va a terminar: pid:arranque
                    property var hit: ({})          // a cuáles ya se les pidió
                    readonly property var most: [...list].sort((x, y) => y[by] - x[by] || y.mem - x.mem).slice(0, 8)
                    readonly property var core: ["systemd", "(sd-pam)", "Hyprland", "dbus-broker", "dbus-broker-lau", "dbus-daemon", "pipewire", "pipewire-pulse", "wireplumber", "uwsm", "quickshell"]
                    function take(text) {
                        const now = {}, out = [];
                        let sum = 0;
                        for (const l of text.split("\n")) {
                            if (l.startsWith("cpu ")) { sum = l.trim().split(/\s+/).slice(1, 9).reduce((a, v) => a + Number(v), 0); continue; }
                            const i = l.indexOf("("), j = l.lastIndexOf(")");
                            if (i < 0 || j < 0) continue;
                            const f = l.slice(j + 2).split(" "), pid = l.slice(0, i).trim(), key = pid + ":" + f[19], t = Number(f[11]) + Number(f[12]);
                            now[key] = t;
                            out.push({ key: key, pid: Number(pid), name: l.slice(i + 1, j), mem: Number(f[21]) * 4096, cpu: was && was.now[key] !== undefined && sum > was.sum ? (t - was.now[key]) / (sum - was.sum) : 0 });
                        }
                        was = { sum: sum, now: now };
                        list = out;
                        if (ask && !now[ask] && now[ask] !== 0) ask = "";
                    }
                    // solo si sigue siendo el mismo proceso
                    function end(p) {
                        const again = !!hit[p.key];
                        hit = Object.assign({}, hit, { [p.key]: true });
                        ask = "";
                        Quickshell.execDetached(["sh", "-c", "[ \"$(sed 's/.*) //' /proc/$1/stat | cut -d' ' -f20)\" = \"$2\" ] && kill -$3 $1", "sh", String(p.pid), p.key.split(":")[1], again ? "KILL" : "TERM"]);
                        soon.restart();
                    }
                    Timer { id: soon; interval: 400; onTriggered: scan.running = true }
                    spacing: 10
                    Timer { interval: 2500; running: true; repeat: true; triggeredOnStart: true; onTriggered: scan.running = true }
                    Timer { interval: 500; running: true; onTriggered: scan.running = true }
                    Process { id: scan; command: ["sh", "-c", "head -1 /proc/stat; cat $(find /proc -maxdepth 1 -name '[0-9]*' -user $(id -u) -printf '%p/stat ') 2>/dev/null"]; stdout: StdioCollector { onStreamFinished: r.take(text) } }
                    Seg { h: 34; options: [{ v: "cpu", t: Tr.t("Procesador") }, { v: "mem", t: Tr.t("Memoria") }]; value: r.by; onPick: v => r.by = v }
                    LGroup {
                        width: parent.width
                        Repeater {
                            model: ScriptModel { values: r.most; objectProp: "key" }
                            LItem {
                                id: it
                                required property var modelData
                                readonly property bool asking: r.ask === modelData.key
                                title: asking ? Tr.t("¿Terminar %1?", modelData.name) : modelData.name
                                sub: asking ? (r.hit[modelData.key] ? Tr.t("No respondió. Esta vez se fuerza") : Tr.t("Se perderá lo que no hayas guardado")) : "PID " + modelData.pid
                                Tx { visible: !it.asking; anchors.verticalCenter: parent.verticalCenter; width: 62; horizontalAlignment: Text.AlignRight; text: Tr.loc.toString(it.modelData.cpu * 100, "f", 1) + "%"; w: r.by === "cpu" ? 700 : 400; font.features: ({ "tnum": 1 }) }
                                Tx { visible: !it.asking; anchors.verticalCenter: parent.verticalCenter; width: 74; horizontalAlignment: Text.AlignRight; text: Math.round(it.modelData.mem / 1048576) + " MB"; w: r.by === "mem" ? 700 : 400; font.features: ({ "tnum": 1 }) }
                                IcBtn { visible: !it.asking; size: 34; icon: "close"; opacity: enabled ? 1 : 0; enabled: !r.core.includes(it.modelData.name); tip: Tr.t("Terminar %1", it.modelData.name); onClicked: r.ask = it.modelData.key }
                                Btn { visible: it.asking; implicitHeight: 34; pad: 14; text: Tr.t("Cancelar"); kind: "text"; onClicked: r.ask = "" }
                                Btn { visible: it.asking; implicitHeight: 34; pad: 14; text: r.hit[it.modelData.key] ? Tr.t("Forzar") : Tr.t("Terminar"); kind: "danger"; onClicked: r.end(it.modelData) }
                            }
                        }
                    }
                }
            }
        }
    }
}
