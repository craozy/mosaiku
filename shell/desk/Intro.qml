import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.lock

// al entrar desde la pantalla de acceso: sigue con el color liso en que ella acabó y el mosaico descubre el escritorio ya puesto
// va el primero en shell.qml y sin esperar a nada: tiene que taparlo todo antes de que se dibuje lo demás
Scope {
    id: i
    property bool active: Env.intro && !Mo.off
    property bool go: false
    property int gone: 0
    readonly property Timer wait: Timer { running: i.active; interval: Wall.shown ? 120 : 2000; onTriggered: { i.go = true; Wall.release(); } }
    Variants {
        model: i.active ? Quickshell.screens : []
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { left: true; right: true; top: true; bottom: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "mosaiku-intro"
            WlrLayershell.layer: WlrLayer.Overlay
            mask: Region {}
            Tiles {
                id: ts
                anchors.fill: parent
                full: true; melt: true
                readonly property bool go: i.go
                onGoChanged: if (go) reveal()
                onRevealed: if (++i.gone >= Quickshell.screens.length) i.active = false
            }
        }
    }
}
