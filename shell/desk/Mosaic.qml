import QtQuick
import qs.core

// la transición de mosaico: monta `src` pieza a pieza desde `origin` (en píxeles de aquí). start() y avisa con done()
ShaderEffect {
    id: m
    property var src
    property point origin: Qt.point(width / 2, height / 2)
    property real t: 0
    readonly property real side: Math.sqrt(width * height / 84)
    readonly property size size: Qt.size(width, height)
    readonly property size grid: Qt.size(Math.max(1, Math.round(width / side)), Math.max(1, Math.round(height / side)))
    readonly property point from: Qt.point(origin.x / width * grid.width, origin.y / height * grid.height)
    readonly property alias running: run.running
    signal done()
    visible: false
    fragmentShader: Qt.resolvedUrl("mosaic.frag.qsb")
    function start() {
        const fx = Math.max(from.x, grid.width - from.x), fy = Math.max(from.y, grid.height - from.y) * 1.2;
        run.duration = Math.hypot(fx, fy) * 55 + 560;
        t = 0;
        visible = true;
        run.restart();
    }
    function stop() { run.stop(); visible = false; }
    NumberAnimation { id: run; target: m; property: "t"; from: 0; to: duration; onFinished: { m.visible = false; m.done(); } }
}
