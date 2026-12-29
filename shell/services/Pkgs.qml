pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// los paquetes del lanzador: buscar, mirar uno e instalarlo. Quien instala es un proceso aparte (mosaiku pkg): aquí solo se le escucha,
// así que cerrar el lanzador o reiniciar la interfaz no corta nada
Singleton {
    id: s
    property string view: "list"        // list | info | run

    // ---- buscar
    property string query: ""
    property var repo: []
    property var aur: []
    property string note: ""            // por qué no hay nada de AUR
    property bool ready: false          // ya están los oficiales
    property bool more: false           // AUR aún no ha contestado
    function find(q) {
        q = q.trim();
        if (q === query) return;
        query = q;
        look.running = false;
        note = "";
        if (!q) { repo = []; aur = []; ready = false; more = false; wait.stop(); return; }
        more = Cfg.d.launcher.aur;
        wait.restart();
    }
    function again() { const q = query; query = ""; find(q); }
    Connections { target: Cfg; function onDChanged() { if (s.query && !Cfg.d.launcher.aur && s.aur.length) s.aur = []; } }
    Timer { id: wait; interval: 220; onTriggered: { look.asked = s.query; look.exec([Env.bin, "pkg", "search", s.query, Cfg.d.launcher.aur ? "yes" : "no"]); } }
    Process {
        id: look
        property string asked
        stdout: SplitParser {
            onRead: l => {
                if (look.asked !== s.query) return;
                try {
                    const j = JSON.parse(l);
                    if (j.repo) { s.repo = j.repo; s.aur = []; s.ready = true; }
                    if (j.aur) { s.aur = j.aur; s.note = j.note ?? ""; s.more = false; }
                } catch (e) {}
            }
        }
        onExited: if (look.asked === s.query) s.more = false
    }

    // ---- la ficha
    property var pick: null
    property string weight: ""
    property string code: ""
    property bool showCode: false
    function open(p) {
        pick = p; weight = ""; code = ""; showCode = false;
        view = "info";
        if (p.src !== "aur") about.exec([Env.bin, "pkg", "info", p.name]);
    }
    function mb(n) { return n >= 1073741824 ? (n / 1073741824).toFixed(1) + " GB" : n >= 1048576 ? Math.round(n / 1048576) + " MB" : Math.max(1, Math.round(n / 1024)) + " KB"; }
    Process { id: about; stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); s.weight = !j.count ? "" : s.mb(j.size) + (j.count > 1 ? " · " + Tr.t("%1 paquetes", j.count) : ""); } catch (e) {} } } }
    function toggleCode() { showCode = !showCode; if (showCode && !code) src.exec([Env.bin, "pkg", "source", pick.base]); }
    Process { id: src; stdout: StdioCollector { onStreamFinished: { try { s.code = JSON.parse(text).text; } catch (e) {} } } }

    // ---- instalar
    property string name: ""
    property string from: ""
    property string phase: ""           // work | ask | done | fail
    property int stage: 0               // 0 descargar, 1 comprobar o compilar, 2 instalar
    property real part: 0
    property bool bad: false
    property int left: 0                // intentos antes de que se bloquee la cuenta; 0 = no se sabe
    property int shut: 0                // segundos que lleva la cuenta bloqueada
    property string why: ""
    property bool safe: true
    property string app: ""
    readonly property bool busy: phase === "work" || phase === "ask"
    readonly property bool canStop: busy && stage < 2
    property bool stopping: false
    property alias lines: out
    property string live: ""            // la línea que se va redibujando: por dónde va una descarga
    ListModel { id: out }
    readonly property bool seen: Ui.open === "launcher"

    function install(p) {
        if (busy) { view = "run"; return; }
        reset(p.name, p.src);
        view = "run";
        run.exec([Env.bin, "pkg", "install", p.name, p.src === "aur" ? "aur" : "repo"]);
    }
    function reset(n, f) { out.clear(); live = ""; name = n; from = f; phase = "work"; stage = 0; part = 0; bad = false; why = ""; app = ""; safe = true; stopping = false; }
    function send(pw) { if (phase !== "ask" || !pw || shut > 0) return; run.write(JSON.stringify({ pass: pw }) + "\n"); phase = "work"; }
    function stop() { if (canStop) { stopping = true; run.write("{\"cancel\": 1}\n"); } }
    function home() { if (!busy) phase = ""; view = "list"; }
    function copy() { const o = []; for (let i = 0; i < out.count; i++) o.push(out.get(i).t); Quickshell.execDetached(["wl-copy", "--", o.join("\n")]); Snd.play("copia"); }
    function tell(title, body, icon) { Quickshell.execDetached(["notify-send", "-a", "Mosaiku", "-i", icon, "--", title, body]); }
    Timer { running: s.shut > 0; interval: 1000; repeat: true; onTriggered: s.shut-- }
    Process {
        id: run
        stdinEnabled: true
        stdout: SplitParser {
            onRead: l => {
                let j;
                try { j = JSON.parse(l); } catch (e) { return; }
                if (j.name) { s.reset(j.name, j.src); s.view = "run"; }
                else if (j.line !== undefined) out.append({ t: j.line });
                else if (j.live !== undefined) s.live = j.live;
                else if (j.stage !== undefined) { s.stage = j.stage; s.part = j.part; }
                else if (j.ask) {
                    s.bad = j.bad; s.left = j.left ?? 0; s.shut = j.shut; s.phase = "ask";
                    if (j.bad) Snd.play("error");
                    if (!s.seen) s.tell(Tr.t("Falta tu contraseña"), Tr.t("Abre el lanzador para seguir instalando %1", s.name), "dialog-password");
                }
                else if (j.work) s.phase = "work";
                else if (j.end) {
                    if (j.end === "cancel") { s.phase = ""; s.view = "list"; return; }
                    s.live = "";
                    s.app = j.app ?? ""; s.why = j.why ?? ""; s.safe = j.safe ?? true;
                    s.phase = j.end === "ok" ? "done" : "fail";
                    if (j.end === "ok") s.again();
                    if (!s.seen) s.tell(j.end === "ok" ? Tr.t("%1 está listo", s.name) : Tr.t("No se pudo instalar %1", s.name), s.why, "package-x-generic");
                }
            }
        }
    }
    // la interfaz se reinició con algo a medias: se retoma
    Component.onCompleted: run.exec([Env.bin, "pkg", "watch"])
}
