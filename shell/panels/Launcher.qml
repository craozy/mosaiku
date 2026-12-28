import QtQuick
import Quickshell
import qs.core
import qs.ui
import qs.services

// el lanzador y el portapapeles: la misma caja, que empieza en un modo o en otro. Ui.query es con qué empieza el primero
Scope {
    Component.onCompleted: Apps.load()       // que la primera vez ya esté leída la lista de apps
    Layer { name: "launcher"; place: Cfg.d.launcher.pos; plain: true; pad: 0; content: Component { LauncherBox { layerName: "launcher" } } }
    Layer { name: "clip"; place: Cfg.d.launcher.pos; plain: true; pad: 0; content: Component { LauncherBox { layerName: "clip" } } }
}
