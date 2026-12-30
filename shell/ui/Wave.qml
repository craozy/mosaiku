import QtQuick
import qs.core

// progreso ondulado: la onda corre mientras `live`; parada, es una línea. seek(0..1) al pulsar
Item {
    id: w
    property real value: 0
    property bool live: false
    property real amp: live && !Mo.off ? 3.2 : 0
    readonly property alias phase: beat.at
    property bool canSeek: false
    property color ink: Col.p
    signal seek(real v)
    implicitHeight: 18
    implicitWidth: 160
    Behavior on amp { AMed {} }
    Beat { id: beat; running: w.live && w.visible && !Mo.off; duration: 1100 }
    readonly property real edge: Math.max(0, Math.min(1, value)) * width
    ShaderEffect {
        anchors.fill: parent
        readonly property real edge: w.edge
        readonly property real amp: w.amp
        readonly property real phase: w.phase
        readonly property real dpr: Window.window?.devicePixelRatio ?? 1
        readonly property size size: Qt.size(width, height)
        readonly property color ink: w.ink
        readonly property color rest: Mat.raw ? Mat.rim : Mat.rail
        readonly property real rim: Mat.raw ? 2.2 : 0
        readonly property color edgeInk: Mat.rim
        fragmentShader: Qt.resolvedUrl("wave.frag.qsb")
    }
    MouseArea { anchors.fill: parent; enabled: w.canSeek; cursorShape: Qt.PointingHandCursor; onClicked: m => w.seek(m.x / width) }
}
