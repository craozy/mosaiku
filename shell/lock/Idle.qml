import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core
import qs.services

// reposo: bloquear y apagar pantallas tras un rato (0 = nunca), y bloquear antes de suspender. Va en la interfaz, una sola vez.
// Los reproductores y navegadores ya avisan cuando hay un vídeo (respectInhibitors); un mando de juego no cuenta como actividad
Scope {
    id: i
    readonly property bool hold: Extra.awake || Game.on || (Media.playing && Hypr.fullscreen)
    property bool dark: false
    function lock() { Env.run("lock"); }
    function power(on) { dark = !on; Hypr.lua("hl.dsp.dpms({ action = \"" + (on ? "on" : "off") + "\" })"); }

    IdleMonitor {
        enabled: !i.hold && Cfg.d.lock.after > 0
        timeout: Math.max(1, Cfg.d.lock.after * 60)
        onIsIdleChanged: if (isIdle) i.lock()
    }
    IdleMonitor {
        enabled: (!i.hold || i.dark) && Cfg.d.lock.off > 0
        timeout: Math.max(1, Cfg.d.lock.off * 60)
        onIsIdleChanged: if (isIdle) i.power(false); else if (i.dark) i.power(true)
    }

    // ---- suspender: logind espera a que la pantalla esté bloqueada (como mucho, sus 5 segundos)
    Process { id: brake; running: true; command: ["systemd-inhibit", "--what=sleep", "--mode=delay", "--who=Mosaiku", "--why=" + Tr.t("Bloquear antes de suspender"), "sleep", "infinity"] }
    Process {
        id: bus
        running: true
        command: ["gdbus", "monitor", "--system", "--dest", "org.freedesktop.login1"]
        stdout: SplitParser {
            onRead: l => {
                if (l.includes(".PrepareForSleep (true")) { i.lock(); ready.tries = 0; ready.start(); }
                else if (l.includes(".PrepareForSleep (false")) { ready.stop(); brake.running = true; i.power(true); }
                else if (/\.Session\.Lock \(\)/.test(l)) i.lock();
            }
        }
        onExited: again.start()
    }
    Timer { id: again; interval: 10000; onTriggered: bus.running = true }
    Timer { id: ready; property int tries: 0; interval: 150; repeat: true; onTriggered: { if (++tries > 26) { stop(); brake.running = false; } else if (!ask.running) ask.running = true; } }
    Process {
        id: ask
        command: ["hyprctl", "locked"]
        stdout: StdioCollector { onStreamFinished: if (text.includes("true") && ready.running) { ready.stop(); brake.running = false; } }
    }
}
