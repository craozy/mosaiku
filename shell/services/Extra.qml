pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// lo que se pregunta fuera: actualizaciones, tiempo, brillo, visualizador, privacidad, grabación
Singleton {
    id: x
    // ---- actualizaciones
    property var updates: []
    property int updWatch: 0
    readonly property alias checking: upd.running
    function check() { upd.running = true; }
    Timer { interval: 3600000; repeat: true; triggeredOnStart: true; running: x.updWatch > 0; onTriggered: upd.running = true }
    Process { id: upd; command: [Env.bin, "updates"]; stdout: StdioCollector { onStreamFinished: { try { x.updates = JSON.parse(text); } catch (e) {} } } }

    // ---- la propia Mosaiku: mira una vez al día si hay versión nueva publicada
    property string fresh: ""           // "1.1.0", si la hay
    property string freshSaid: ""       // lo que contestó la última búsqueda a mano
    readonly property alias asking: rel.running
    readonly property int news: updates.length + (fresh ? 1 : 0)
    function askFresh(hand) { if (rel.running) return; freshSaid = ""; rel.hand = hand; rel.exec(hand ? [Env.bin, "release", "--now"] : [Env.bin, "release"]); }
    // la primera, cuando ya pasó el ajetreo de entrar
    Timer { interval: 60000; running: Cfg.d.update_check && !Env.isGreeter; onTriggered: x.askFresh(false) }
    Timer { interval: 6 * 3600000; repeat: true; running: Cfg.d.update_check && !Env.isGreeter; onTriggered: x.askFresh(false) }
    Process {
        id: rel
        property bool hand
        stdout: StdioCollector {
            onStreamFinished: {
                let j = {};
                try { j = JSON.parse(text); } catch (e) { return; }
                x.fresh = j.new ?? "";
                x.freshSaid = j.error ? Tr.t("Sin conexión con GitHub") : j.new ? "" : Tr.t("Tienes la última");
                if (j.first && !rel.hand) Quickshell.execDetached(["notify-send", "-a", "Mosaiku", "-i", "software-update-available", Tr.t("Hay una versión nueva: Mosaiku %1", j.new), Tr.t("Actualízala desde Ajustes, en Acerca de")]);
            }
        }
    }

    // ---- tiempo
    property var weather: ({ error: "city" })
    property int wxWatch: 0
    readonly property string city: Cfg.d.weather.city
    // a la vuelta: aquí la orden todavía lleva la ciudad de antes
    onCityChanged: if (wxWatch > 0) { wx.running = false; Qt.callLater(() => wx.running = city !== ""); }
    Timer { interval: 1800000; repeat: true; triggeredOnStart: true; running: x.wxWatch > 0 && x.city !== ""; onTriggered: wx.running = true }
    Process { id: wx; command: [Env.bin, "weather", x.city]; stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); if (!j.error || x.weather.error || j.error !== "net") x.weather = j; } catch (e) {} } } }
    function sky(code, day) {
        return code === 0 ? (day ? "sunny" : "bedtime") : code <= 2 ? (day ? "partly_cloudy_day" : "partly_cloudy_night") : code === 3 ? "cloud" : code <= 48 ? "foggy" : code <= 57 ? "rainy" : code <= 67 ? "rainy" : code <= 77 ? "weather_snowy" : code <= 82 ? "rainy" : code <= 86 ? "weather_snowy" : "thunderstorm";
    }
    function skyText(code) {
        return code === 0 ? Tr.t("Despejado") : code <= 2 ? Tr.t("Nubes y claros") : code === 3 ? Tr.t("Nublado") : code <= 48 ? Tr.t("Niebla") : code <= 57 ? Tr.t("Llovizna") : code <= 67 ? Tr.t("Lluvia") : code <= 77 ? Tr.t("Nieve") : code <= 82 ? Tr.t("Chubascos") : code <= 86 ? Tr.t("Nieve") : Tr.t("Tormenta");
    }

    // ---- brillo
    property var screens: []
    function loadBright(scan) { br.exec([Env.bin, "bright", scan ? "scan" : "get"]); }
    Process { id: br; stdout: StdioCollector { onStreamFinished: { try { x.screens = JSON.parse(text); } catch (e) {} } } }
    function setBright(id, v) {
        screens = screens.map(s => !id || s.id === id ? Object.assign({}, s, { value: Math.round(v * 100) }) : s);
        next = [String(Math.max(1, Math.round(v * 100))), id];
        send.restart();
    }
    property var next: null
    Timer { id: send; interval: 120; onTriggered: if (x.next) { Env.run("bright", x.next[0], x.next[1] || ""); x.next = null; } }

    // ---- visualizador: cava da 24 barras de 0 a 100, solo con música y alguien mirando
    property int eyes: 0
    property var bars: Array(24).fill(0)
    readonly property bool singing: Media.playing && eyes > 0 && !Game.rest
    Process {
        running: x.singing
        command: ["sh", "-c", "command -v cava >/dev/null || exit 0; exec cava -p /dev/stdin <<'E'\n[general]\nbars = 24\nframerate = 30\n[output]\nmethod = raw\nraw_target = /dev/stdout\ndata_format = ascii\nascii_max_range = 100\n[smoothing]\nnoise_reduction = 60\nE"]
        stdout: SplitParser { onRead: l => { const v = l.split(";").filter(s => s !== "").map(n => Number(n) / 100); if (v.length >= 24) x.bars = v; } }
        onRunningChanged: if (!running) x.bars = Array(24).fill(0)
    }

    // ---- cámara en uso: qué programas tienen abierto /dev/video*. Un solo find: con un readlink por archivo gastaba medio núcleo
    property var cams: []
    readonly property bool camOn: cams.length > 0
    property int camWatch: 0
    Timer { interval: 4000; repeat: true; triggeredOnStart: true; running: x.camWatch > 0; onTriggered: cam.running = true }
    Process {
        id: cam
        command: ["sh", "-c", "ls /dev/video* >/dev/null 2>&1 || exit 0; find /proc/[0-9]*/fd -maxdepth 1 -lname '/dev/video*' -printf '%h\\n' 2>/dev/null | sort -u | while read -r d; do cat \"${d%/fd}/comm\" 2>/dev/null; done | sort -u"]
        stdout: StdioCollector { onStreamFinished: { const l = text.trim().split("\n").filter(s => s); if (l.join() !== x.cams.join()) x.cams = l; } }
    }

    // ---- grabación y otras luces
    property real recSince: 0
    property bool awake: false
    property real tick: 0
    Timer { interval: 1000; repeat: true; running: x.recSince > 0; onTriggered: x.tick = Date.now() }
    readonly property string recText: { const s = Math.max(0, Math.floor((Math.max(tick, recSince) - recSince) / 1000)); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0"); }
}
