pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// el fondo puesto: `source` es el archivo de la persona e `image` el que se ve (original o a dos tonos)
Singleton {
    id: w
    property string source: ""
    property string image: ""
    property bool shown: false          // ya se ve en alguna pantalla
    readonly property string url: image ? "file://" + image.split("/").map(encodeURIComponent).join("/") : ""
    readonly property bool moving: live.test(source)
    readonly property var live: /\.(gif|mp4|webm|mkv|mov)$/i
    function take() { try { const j = JSON.parse(file.text()); if (j.image) { source = j.source ?? ""; image = j.image; } } catch (e) {} }
    Component.onCompleted: take()
    FileView {
        id: file
        path: Env.state + "/wall.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: w.take()
    }
}
