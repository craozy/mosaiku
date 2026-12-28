import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core

// la pantalla de acceso (greetd). Aquí no existe la sesión de nadie: todo sale de MOSAIKU_GREETER y del sistema
ShellRoot {
    Component.onCompleted: Quickshell.watchFiles = Env.preview
    Login { id: login }
    Kbd { id: keys }
    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { left: true; right: true; top: true; bottom: true }
            exclusionMode: ExclusionMode.Ignore
            color: Col.bg
            WlrLayershell.namespace: "mosaiku-greeter"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            View { anchors.fill: parent; g: login; kbd: keys }
        }
    }
}
