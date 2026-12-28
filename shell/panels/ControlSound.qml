import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.core
import qs.ui
import qs.services

// volúmenes, por dónde suena, micrófono sin ruido y cada app
Column {
    id: s
    spacing: 14
    property bool long: false           // no cabe: la rueda desplaza en vez de mover los deslizadores
    function glyph(n) {
        const t = (n.name + " " + Audio.label(n)).toLowerCase();
        return n.isSink ? /bluez|head|auric|casco/.test(t) ? "headphones" : /hdmi|displayport/.test(t) ? "desktop_windows" : "speaker" : n.name === "mosaiku_mic" ? "noise_control_on" : /bluez|head|auric/.test(t) ? "headset_mic" : "mic";
    }
    component Pick: LItem {
        id: k
        required property var modelData
        press: true
        icon: s.glyph(modelData)
        title: Audio.label(modelData)
        sub: modelData.name.startsWith("bluez") ? Tr.t("Bluetooth") : ""
        Ic { visible: k.on; name: "check"; color: Col.inkSc }
    }

    Head { text: Tr.t("General") }
    ControlVolume { width: parent.width; wheel: !s.long; }
    ControlVolume { width: parent.width; wheel: !s.long; mic: true; visible: !!Audio.mic?.audio }

    Head { text: Tr.t("Salida de audio") }
    LGroup {
        width: parent.width
        LItem { visible: !Audio.sinks.length; icon: "volume_off"; title: Tr.t("No hay ninguna salida de audio") }
        Repeater { model: ScriptModel { values: Audio.sinks } Pick { on: modelData === Audio.sink; onClicked: Audio.useSink(modelData) } }
    }

    Head { visible: Audio.mics.length > 1; text: Tr.t("Entrada de audio") }
    LGroup {
        visible: Audio.mics.length > 1
        width: parent.width
        Repeater { model: ScriptModel { values: Audio.mics } Pick { on: modelData === Audio.mic; onClicked: Audio.useMic(modelData) } }
    }

    // ---- micrófono sin ruido: el micrófono solo se abre durante la prueba (con Bluetooth, abrirlo estropea la música)
    Head { text: Tr.t("Micrófono sin ruido") }
    LGroup {
        width: parent.width
        LItem { icon: "noise_control_on"; title: Tr.t("Limpiar mi voz"); sub: Tr.t("Ventilador, oficina y teclado"); Sw { tip: Tr.t("Micrófono sin ruido"); on: Cfg.d.noise.on; onToggled: Env.run("noise", on ? "off" : "on") } }
        LItem {
            body: Column {
                width: parent.width
                spacing: 10
                topPadding: 4; bottomPadding: 4
                Row {
                    id: waves
                    height: 40; spacing: 3
                    readonly property real w_: (parent.width - 29 * spacing) / 30
                    Repeater { model: 30; Rectangle { required property int index; anchors.verticalCenter: parent.verticalCenter; width: waves.w_; radius: width / 2; height: Math.max(width, 40 * (test.log[index] ?? 0)); color: index < test.log.length ? (index % 2 ? Col.t : Col.p) : Col.thin; Behavior on height { AFast {} } } }
                }
                Tx { width: parent.width; visible: text !== ""; size: 13; color: Col.soft; wrapMode: Text.WordWrap; text: test.why || (!Cfg.d.noise.on ? Tr.t("Enciéndelo para compararlo con tu micrófono de siempre") : test.running ? Tr.t("Habla con normalidad") : test.done ? Tr.t("Escucha cómo suenas de las dos maneras") : "") }
                Row {
                    width: parent.width; spacing: 6
                    Btn { visible: !test.done; width: parent.width; enabled: Cfg.d.noise.on && !!Audio.mic && !test.running; icon: "mic"; text: test.running ? Tr.t("Grabando… %1", test.left) : Tr.t("Probar mi voz"); onClicked: test.begin() }
                    Btn { visible: test.done; width: (parent.width - 52) / 2; icon: "mic"; text: Tr.t("Sin limpiar"); on: play.running && play.file === test.raw; onClicked: play.go(test.raw) }
                    Btn { visible: test.done; width: (parent.width - 52) / 2; icon: "noise_control_on"; text: Tr.t("Limpia"); on: play.running && play.file === test.clean; onClicked: play.go(test.clean) }
                    IcBtn { visible: test.done; icon: "replay"; tip: Tr.t("Probar mi voz"); onClicked: test.begin() }
                }
            }
        }
    }
    Process {
        id: test
        property var log: []
        property int left: 5
        property string raw
        property string clean
        property string why
        readonly property bool done: raw !== "" && !running
        command: [Env.bin, "noise-test"]
        stdout: StdioCollector { id: out }
        onExited: {
            let j = {};
            try { j = JSON.parse(out.text); } catch (e) {}
            raw = j.raw ?? ""; clean = j.clean ?? "";
            why = raw ? "" : j.error ?? Tr.t("No se pudo grabar");
        }
        function begin() { wipe(); log = []; left = 5; why = ""; running = true; }
        function wipe() { play.running = false; if (raw) Quickshell.execDetached(["sh", "-c", "rm -f \"$1\" \"$2\"; rmdir \"${1%/*}\"", "sh", raw, clean]); raw = clean = ""; }
    }
    Component.onDestruction: test.wipe()
    PwNodePeakMonitor { id: peak; node: Audio.mic; enabled: test.running }
    Timer { interval: 165; repeat: true; running: test.running; onTriggered: if (test.log.length < 30) { test.log = [...test.log, Math.min(1, Math.sqrt(peak.peak))]; test.left = Math.max(1, 5 - Math.floor(test.log.length / 6)); } }
    Process { id: play; property string file; command: ["pw-play", file]; function go(f) { const same = running && file === f; running = false; if (!same) { file = f; again.restart(); } } }
    Timer { id: again; interval: 30; onTriggered: play.running = true }

    Head { text: Tr.t("Aplicaciones") }
    LGroup {
        width: parent.width
        LItem { visible: !Audio.streams.length; icon: "music_off"; title: Tr.t("Ninguna app está sonando") }
        Repeater {
            model: ScriptModel { values: Audio.streams }
            LItem {
                id: st
                required property var modelData
                readonly property string pic: Apps.iconFor(modelData.properties["application.icon-name"] || modelData.properties["application.process.binary"] || Audio.label(modelData))
                icon: "graphic_eq"
                lead: pic ? face : null
                Component { id: face; Image { width: 28; height: 28; source: st.pic; sourceSize: Qt.size(56, 56); asynchronous: true } }
                title: Audio.label(modelData)
                body: Slid { wheel: !s.long; width: parent.width; tip: st.title; icon: dim ? "volume_off" : "volume_up"; dim: st.modelData.audio?.muted ?? false; value: st.modelData.audio?.volume ?? 0; onMoved: v => Audio.set(st.modelData, v); onIconClicked: Audio.flip(st.modelData) }
            }
        }
    }
}
