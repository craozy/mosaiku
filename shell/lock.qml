import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core
import qs.lock

// el bloqueo (mosaiku lock): un proceso aparte para que reiniciar la interfaz no lo toque. Si este proceso muere,
// Hyprland deja la sesión cerrada, y quien lo lanzó lo vuelve a levantar. Termina con 10 solo si PAM dijo que sí
ShellRoot {
    id: root
    property bool open: false           // PAM dijo que sí
    property int gone: 0
    readonly property string wall: { try { return "file://" + JSON.parse(wallFile.text()).image; } catch (e) { return ""; } }

    Component.onCompleted: {
        Quickshell.watchFiles = false;  // guardar un archivo no recarga una pantalla bloqueada
        if (!Env.preview) lock.locked = true;
        if (!Env.boot) Snd.play("bloquea");
    }
    FileView { id: wallFile; path: Env.state + "/wall.json"; blockLoading: true; printErrors: false }
    Kbd { id: keys }
    Auth { id: pam; fake: Env.preview; onPassed: { if (!root.open) Snd.play(Env.boot ? "inicio" : "desbloquea"); root.open = true; late.start(); }
        onFailed: Snd.play("error") }
    // el mosaico es un adorno: si no llega a dibujarse, se abre igual
    Timer { id: late; interval: 900; onTriggered: root.release() }
    function release() {
        if (!open) return;
        late.stop();
        lock.locked = false;
        if (Env.boot) Env.run("unlocked");      // el fondo espera a que se vea para empezar su entrada
        if (Env.preview || Mo.off) end.start();
        else show.active = true;
    }
    Timer { id: end; interval: Env.preview ? 1 : 60; onTriggered: Env.preview ? Qt.quit() : Qt.exit(10) }

    WlSessionLock {
        id: lock
        // sin permiso para bloquear (otro bloqueo ya puesto) no hay nada que hacer aquí
        onLockStateChanged: if (!locked && !root.open) Qt.exit(3)
        WlSessionLockSurface {
            color: Col.bg
            LockView { id: lv; anchors.fill: parent; auth: pam; kbd: keys; wall: root.wall; onHidden_: root.release(); Connections { target: root; function onOpenChanged() { lv.leave(); } } }
        }
    }
    // lo que queda del mosaico se va por encima del escritorio, sin estorbar al ratón
    LazyLoader {
        id: show
        Variants {
            model: Quickshell.screens
            PanelWindow {
                required property var modelData
                screen: modelData
                anchors { left: true; right: true; top: true; bottom: true }
                exclusionMode: ExclusionMode.Ignore
                color: "transparent"
                WlrLayershell.namespace: "mosaiku-unlock"
                WlrLayershell.layer: WlrLayer.Overlay
                mask: Region {}
                Tiles { id: ts; anchors.fill: parent; full: true; Component.onCompleted: reveal(); onRevealed: if (++root.gone >= Quickshell.screens.length) end.start() }
            }
        }
    }
    // vista previa: una capa normal; Escape la cierra
    LazyLoader {
        active: Env.preview
        Variants {
            model: Quickshell.screens
            PanelWindow {
                required property var modelData
                screen: modelData
                anchors { left: true; right: true; top: true; bottom: true }
                exclusionMode: ExclusionMode.Ignore
                color: Col.bg
                WlrLayershell.namespace: "mosaiku-lock-preview"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
                LockView { id: pv; anchors.fill: parent; auth: pam; kbd: keys; wall: root.wall; onHidden_: root.release(); Keys.onEscapePressed: Qt.quit(); Connections { target: root; function onOpenChanged() { pv.leave(); } } }
            }
        }
    }
}
