pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core

// Hyprland por su propio zócalo de avisos y hyprctl. NO usar Quickshell.Hyprland: en 0.3.2 borra la conexión
// dentro de su propio aviso (connection.cpp, makeRequest), corrompe la memoria y la interfaz se cae al rato.
// Espacios por monitor: el del puesto N tiene del N*10+1 al N*10+10, y aquí siempre se habla del 1 al 10. El puesto va con el nombre
// (lo apunta hypr.py en «screens»): el número de Hyprland cambia al apagar o reconectar el monitor
Singleton {
    id: h
    property var mons: []               // hyprctl monitors -j
    property var spaces: []             // hyprctl workspaces -j
    property var windows: []            // hyprctl clients -j, la usada hace menos primero
    property string activeAddr: ""
    property string monName: ""
    property string submap: ""
    property var hot: []                // direcciones que piden atención
    readonly property string screen: monName || (Quickshell.screens[0]?.name ?? "")
    readonly property var active: windows.find(w => w.address === activeAddr) ?? null
    readonly property bool fullscreen: mons.some(m => spaces.some(s => s.id === m.activeWorkspace.id && s.hasfullscreen))
    // las ventanas en mosaico tapan casi todo el escritorio de ese monitor: lo que se mueva detrás no lo ve nadie
    function buried(name) {
        const m = mon(name);
        if (!m) return false;
        const turned = (m.transform ?? 0) % 2 === 1, r = m.reserved ?? [0, 0, 0, 0], k = m.scale || 1;
        const wide = (turned ? m.height : m.width) / k - r[0] - r[2], high = (turned ? m.width : m.height) / k - r[1] - r[3];
        const used = windows.filter(w => w.workspace.id === m.activeWorkspace.id && !w.hidden && !w.floating).reduce((n, w) => n + w.size[0] * w.size[1], 0);
        return wide * high > 0 && used / (wide * high) > 0.88;
    }
    readonly property string dir: Quickshell.env("XDG_RUNTIME_DIR") + "/hypr/" + Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
    readonly property bool there: !!Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
    signal event(string name, string data)

    function mon(name) { return mons.find(m => m.name === name) ?? null; }
    property var slots: []
    readonly property var seats: [...slots, ...mons.filter(m => !slots.includes(m.name)).sort((a, b) => a.id - b.id).map(m => m.name)]
    function base(name) { return Math.max(0, seats.indexOf(name)) * 10; }
    FileView { path: Env.state + "/screens"; blockLoading: true; watchChanges: true; printErrors: false; onFileChanged: reload(); onLoaded: h.slots = text().split("\n").filter(n => n) }
    function space(name) { return mon(name)?.activeWorkspace?.id ?? base(name) + 1; }
    function index(name) { const i = space(name) - base(name); return i >= 1 && i <= 10 ? i : ((space(name) - 1) % 10 + 10) % 10 + 1; }
    function used(name, i) { const id = base(name) + i; return windows.some(w => w.workspace.id === id); }
    function urgent(name, i) { const id = base(name) + i; return hot.length > 0 && windows.some(w => w.workspace.id === id && hot.includes(w.address)); }
    function lua(code) { Quickshell.execDetached(["hyprctl", "dispatch", code]); }
    function go(name, i) { lua("hl.dsp.focus({ workspace = " + (base(name) + i) + " })"); }
    function focusWin(a) { lua("hl.dsp.focus({ window = \"address:" + a + "\" })"); }
    function closeWin(a) { lua("hl.dsp.window.close({ window = \"address:" + a + "\" })"); }
    function sendWin(a, ws) { lua("hl.dsp.window.move({ window = \"address:" + a + "\", workspace = " + ws + ", follow = false })"); }
    // la ventana de Wayland de una de Hyprland, para las miniaturas: misma app y título; las repetidas, por orden
    function wayland(w) {
        const same = windows.filter(o => o.class === w.class && o.title === w.title), all = ToplevelManager.toplevels.values.filter(t => t.appId === w.class && t.title === w.title);
        return all[Math.max(0, same.findIndex(o => o.address === w.address))] ?? all[0] ?? null;
    }

    function took(name, d) {
        const i = d.indexOf(","), a = i < 0 ? d : d.slice(0, i), b = i < 0 ? "" : d.slice(i + 1);
        if (name === "submap") submap = d;
        else if (name === "activewindowv2") { activeAddr = d && d !== "," ? "0x" + d : ""; if (hot.length) hot = hot.filter(x => x !== activeAddr); again.restart(); }
        else if (name === "urgent") hot = [...hot, "0x" + d];
        // lo que se nota al instante no espera a preguntar
        else if (name === "workspacev2") place(monName, Number(a), b);
        else if (name === "focusedmonv2") { monName = a; place(a, Number(b), ""); }
        else if (name === "configreloaded") mons_.restart();
        if (/^(openwindow|closewindow|movewindowv2|fullscreen|changefloatingmode|workspacev2|createworkspacev2|destroyworkspacev2|moveworkspacev2|windowtitlev2|pin|monitor(added|removed)v2|focusedmonv2)$/.test(name)) again.restart();
        event(name, d);
    }
    function place(name, id, label) { mons = mons.map(m => m.name === name ? Object.assign({}, m, { activeWorkspace: { id: id, name: label || String(id) } }) : m); }
    function refresh() { again.restart(); }

    Timer { id: again; interval: 50; onTriggered: if (ask.running) again.restart(); else ask.running = true }
    Timer { id: mons_; interval: 300; onTriggered: again.restart() }
    Process {
        id: ask
        running: h.there
        command: ["hyprctl", "-j", "--batch", "monitors ; workspaces ; clients ; activewindow"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const p = text.trim().split(/\n\n\n+/).map(s => JSON.parse(s));
                    h.mons = p[0];
                    h.spaces = p[1];
                    h.windows = p[2].filter(w => w.mapped !== false).sort((a, b) => a.focusHistoryID - b.focusHistoryID);
                    h.activeAddr = p[3]?.address ?? "";
                    h.monName = p[0].find(m => m.focused)?.name ?? h.monName;
                } catch (e) { console.warn("hyprctl: " + e + " " + text.slice(0, 200)); }
            }
        }
    }
    Socket {
        path: h.dir + "/.socket2.sock"
        connected: h.there
        parser: SplitParser { onRead: l => { const i = l.indexOf(">>"); if (i > 0) h.took(l.slice(0, i), l.slice(i + 2)); } }
    }
}
