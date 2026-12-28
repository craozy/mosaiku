pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// lo que un ajuste pone en marcha además de guardarse. Cfg escribe a los 250 ms: las órdenes que lo leen esperan un poco más
Singleton {
    id: a
    property string seek: ""            // fila a la que hay que ir (buscador)
    property var menu: null             // lista desplegada: { from, options, value, pick, fonts }
    property bool ours: true            // ¿Hyprland usa la configuración de Mosaiku?
    property string error: ""

    // Qt no trae Object.fromEntries
    function obj(pairs) { const o = {}; for (const [k, v] of pairs) o[k] = v; return o; }
    function hypr() { hy.restart(); }
    function theme() { th.restart(); }
    // una orden de mosaiku cuando los ajustes ya están escritos
    function later(...args) { line = [...line, args]; ln.restart(); }
    property var line: []
    readonly property bool painting: th.running || paint.running
    Timer { id: hy; interval: 400; onTriggered: Env.run("hypr") }
    Timer { id: ln; interval: 400; onTriggered: { const l = a.line; a.line = []; for (const x of l) Env.run(...x); } }
    Timer { id: th; interval: 400; onTriggered: if (paint.running) th.restart(); else paint.running = true }
    Process {
        id: paint
        command: [Env.bin, "theme"]
        stdout: StdioCollector { onStreamFinished: { try { a.error = JSON.parse(text).error ?? ""; } catch (e) { a.error = Tr.t("No se pudieron calcular los colores"); } } }
    }

    // ---- el fondo que se ve
    property string image: ""
    property string source: ""
    FileView {
        id: wall
        path: Env.state + "/wall.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: a.takeWall()
    }
    function takeWall() { try { const j = JSON.parse(wall.text()); image = j.image ?? ""; source = j.source ?? ""; } catch (e) {} }
    Component.onCompleted: takeWall()

    // ---- probar monitores: se guarda solo al confirmar. mosaiku tiene además su propio vigilante, por si esto se cae
    property var trial: null
    property int left: 0
    property string trialError: ""
    signal trialEnded(bool kept)
    function tryMonitors(setup) {
        if (trial) return;
        trialError = "";
        trial = setup;
        left = 15;
        test.exec([Env.bin, "try-monitors", JSON.stringify(setup)]);
    }
    function answer(keep) {
        if (!trial) return;
        const t = trial;
        trial = null;
        if (keep) {
            Env.run("keep-monitors");
            Cfg.set("monitors", Object.assign({}, Cfg.d.monitors, t));
            hypr();
        } else Env.run("revert-monitors");
        trialEnded(keep);
    }
    Process {
        id: test
        stdout: StdioCollector {
            onStreamFinished: {
                let e = Tr.t("Hyprland no respondió");
                try { e = JSON.parse(text).error; } catch (x) {}
                if (e && a.trial) { a.trial = null; a.trialError = e; a.trialEnded(false); }
            }
        }
    }
    Timer { interval: 1000; repeat: true; running: a.trial !== null; onTriggered: if (--a.left <= 0) a.answer(false) }
}
