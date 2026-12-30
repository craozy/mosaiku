import QtQuick
import qs.core
import qs.ui
import qs.services

// apagar, reiniciar y compañía, a un atajo de distancia. Empieza en «Bloquear»: un Intro de más no cierra nada
Layer {
    id: l
    name: "power"
    cover: true
    dim: true
    content: Component {
        FocusScope {
            id: b
            focus: true
            readonly property var acts: [
                { id: "lock", i: "lock", t: Tr.t("Bloquear"), k: "L", s: "c9" }, { id: "sleep", i: "bedtime", t: Tr.t("Suspender"), k: "S", s: "clover" },
                { id: "logout", i: "logout", t: Tr.t("Cerrar sesión"), k: Tr.lang === "es" ? "C" : "O", s: "gem" }, { id: "reboot", i: "restart_alt", t: Tr.t("Reiniciar"), k: "R", s: "sun" },
                { id: "off", i: "power_settings_new", t: Tr.t("Apagar"), k: Tr.lang === "es" ? "A" : "P", s: "c6", hot: true }]
            property int at: 0
            readonly property int open: Hypr.windows.length
            Component.onCompleted: forceActiveFocus()
            function run(i) {
                const a = acts[i].id;
                Ui.close();
                if (a === "lock") Env.run("lock"); else Env.run("power", a);
            }
            Keys.onPressed: e => {
                const n = acts.length, i = acts.findIndex(a => a.k === e.text.toUpperCase());
                if (e.key === Qt.Key_Left || e.key === Qt.Key_Backtab) at = (at + n - 1) % n;
                else if (e.key === Qt.Key_Right || e.key === Qt.Key_Tab) at = (at + 1) % n;
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) run(at);
                else if (i >= 0 && !(e.modifiers & ~Qt.ShiftModifier)) run(i);
                else return;
                e.accepted = true;
            }
            Column {
                anchors.centerIn: parent
                spacing: 26
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 18
                    Repeater {
                        model: b.acts
                        Item {
                            id: it
                            required property var modelData
                            required property int index
                            readonly property bool on: b.at === index
                            readonly property bool hot: modelData.hot === true
                            width: 128; height: 176
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData.t
                            MShape {
                                id: face
                                width: 120; height: 120
                                anchors.horizontalCenter: parent.horizontalCenter
                                shape: it.on ? it.modelData.s : Mat.on ? "pill" : "circle"
                                color: it.on ? (it.hot ? (Mat.on ? Mat.red : Col.e) : Col.p) : Col.mid
                                thick: 8
                                scale: ma.pressed ? 0.93 : it.on ? 1.06 : 1
                                Behavior on scale { AFast {} }
                                Behavior on color { ATint {} }
                                NumberAnimation on turn { running: it.on && l.shown && !Mo.off && !Mat.on; from: 0; to: 360; duration: 16000; loops: Animation.Infinite }
                            }
                            Ic { anchors.centerIn: face; name: it.modelData.i; size: 44; color: it.on ? (it.hot ? (Mat.on ? Mat.inkRed : Col.inkE) : Col.inkP) : it.hot ? Col.e : Col.on }
                            Tx { y: 134; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: it.modelData.t; w: it.on ? 700 : 500; color: "white" }
                            Tx { y: 156; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: it.modelData.k; size: 13; color: "white"; opacity: 0.65 }
                            MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onPositionChanged: b.at = it.index; onClicked: b.run(it.index) }
                        }
                    }
                }
                Tx {
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: "white"
                    opacity: b.open && b.at > 1 ? 0.85 : 0
                    text: b.open === 1 ? Tr.t("Hay una ventana abierta: guarda lo que tengas a medias") : Tr.t("Hay %1 ventanas abiertas: guarda lo que tengas a medias", b.open)
                    Behavior on opacity { AFade {} }
                }
            }
        }
    }
}
