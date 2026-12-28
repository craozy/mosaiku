import QtQuick
import Quickshell
import Quickshell.Io

// lo que Hyprland sabe del teclado: mayúsculas fijas y distribución. Qt no lo cuenta
Scope {
    id: k
    property bool caps: false
    property var layouts: []
    property int index: 0
    readonly property string layout: (layouts[index] ?? "").toUpperCase()
    function check() { soon.restart(); }
    function next() { Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"]); soon.restart(); }
    Timer { id: soon; interval: 90; running: true; onTriggered: ask.running = true }
    Process {
        id: ask
        command: ["hyprctl", "-j", "devices"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {       // con algunos teclados, Hyprland escribe «none» donde JSON quiere null
                    const all = JSON.parse(text.replace(/: none\b/g, ": null")).keyboards ?? [], m = all.find(b => b.main) ?? all[0];
                    k.caps = all.some(b => b.capsLock);
                    k.layouts = (m?.layout ?? "").split(",").filter(s => s);
                    k.index = m?.active_layout_index ?? 0;
                } catch (e) {}
            }
        }
    }
}
