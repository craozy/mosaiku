import QtQuick
import Quickshell.Io
import qs.core
import qs.ui

// miniatura de una imagen del portapapeles; se saca al verla y se borra al cerrar el lanzador
Item {
    id: t
    required property var clip_         // { id, line }
    readonly property string path: Env.cache + "/clip/" + clip_.id
    implicitWidth: 40; implicitHeight: 40
    Ic { anchors.centerIn: parent; visible: img.status !== Image.Ready; name: "image"; size: 24 }
    Process {
        running: true
        command: ["sh", "-c", "umask 077; mkdir -p \"$3\" && { [ -s \"$2\" ] || printf %s \"$1\" | cliphist decode > \"$2\"; }", "sh", t.clip_.line, t.path, Env.cache + "/clip"]
        onExited: code => { if (code === 0) img.source = "file://" + t.path; }
    }
    Image { id: img; anchors.fill: parent; fillMode: Image.PreserveAspectFit; sourceSize: Qt.size(80, 80); asynchronous: true }
}
