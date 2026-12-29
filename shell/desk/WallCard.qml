import QtQuick
import QtQuick.Effects
import Quickshell.Io
import Quickshell.Widgets
import qs.core
import qs.ui

// un fondo en miniatura; el elegido se ensancha
ClippingRectangle {
    id: c
    property string path
    property bool on: false
    property bool ring: on
    property var duo: null              // color con el que se vería a dos tonos
    readonly property color tint: { const k = Qt.color(c.duo ?? "white"); return Qt.hsla(Math.max(0, k.hslHue), k.hslSaturation * 0.35, 0.72, 1); }
    property bool wait: false
    property bool there: true           // el archivo ya existe (los de la web se están bajando)
    property string name
    property bool fav: false
    property bool intro: false          // tiene vídeo de entrada
    readonly property bool moving: Wall.live.test(path)
    property string frame               // de un fondo animado, su imagen quieta
    onPathChanged: frame = ""
    signal picked(var mouse)
    signal chosen()
    radius: on ? 40 : 28
    color: Col.high
    border.width: ring ? 4 : 0
    border.color: Col.p
    contentUnderBorder: true
    Behavior on radius { AFast {} }
    Accessible.role: Accessible.Button
    Accessible.name: name
    Image {
        id: img
        anchors.fill: parent
        source: c.there ? Walls.url(c.moving ? c.frame : c.path) : ""
        sourceSize: Qt.size(0, 420)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        layer.enabled: !!c.duo
        layer.effect: MultiEffect { colorization: 1; colorizationColor: c.tint }
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity { AFade {} }
    }
    Process { running: c.moving && !c.frame; command: [Env.bin, "still", c.path]; stdout: StdioCollector { onStreamFinished: c.frame = text.trim() } }
    Ic { visible: c.moving || c.intro; x: 14; y: 14; name: c.moving ? "play_circle" : "movie"; size: 22; color: "white"; style: Text.Outline; styleColor: "#80000000" }
    Ic { anchors.centerIn: parent; visible: img.status === Image.Error; name: "broken_image"; size: 32; color: Col.line }
    Rectangle { anchors.fill: parent; color: "white"; opacity: ma.containsMouse && !c.on ? 0.12 : 0; Behavior on opacity { AFade {} } }
    Ic { visible: c.fav; anchors { right: parent.right; top: parent.top; margins: 14 } name: "favorite"; size: 20; color: "white"; style: Text.Outline; styleColor: "#80000000" }
    Rectangle { anchors.centerIn: parent; visible: c.wait; width: 76; height: 76; radius: 38; color: Col.mid; Load { anchors.centerIn: parent; visible: c.wait } }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: m => c.picked(m); onDoubleClicked: c.chosen() }
}
