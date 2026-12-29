import QtQuick
import qs.core

// el mosaico del desbloqueo: 12 x 7 piezas que crecen hasta taparlo todo (cover) o se van y descubren lo de detrás (reveal)
Item {
    id: g
    property bool full: false           // empieza tapando
    readonly property bool busy: grow.running || shrink.running
    property bool melt: false           // al tapar, las piezas se funden en el color de fondo: es lo que se ve mientras arranca la sesión
    property real flat: full && melt ? 1 : 0
    signal covered()
    signal revealed()
    readonly property var inks: [Col.p, Col.pc, Col.mid, Col.t, Col.sc]
    property real at: full ? 700 : 0    // ms de la animación; cada pieza va con su retraso
    visible: at > 0
    NumberAnimation { id: grow; target: g; property: "at"; from: 0; to: 380; duration: 380; onFinished: if (g.melt) blend.start(); else g.covered() }
    NumberAnimation { id: blend; target: g; property: "flat"; from: 0; to: 1; duration: 220; onFinished: g.covered() }
    NumberAnimation { id: tint; target: g; property: "flat"; to: 0; duration: 260 }
    NumberAnimation { id: shrink; target: g; property: "back"; from: 0; to: 860; duration: 860; onFinished: { g.at = 0; g.back = 0; g.revealed(); } }
    property real back: 0
    function cover() { if (Mo.off) covered(); else grow.start(); }
    function clear() { grow.stop(); blend.stop(); at = 0; flat = 0; }
    function reveal() { if (Mo.off) { at = 0; revealed(); } else { shrink.start(); if (flat > 0) tint.start(); } }
    Repeater {
        model: 84
        Rectangle {
            required property int index
            readonly property real far: Math.hypot(index % 12 - 5.5, Math.floor(index / 12) - 3)
            readonly property real in_: Math.max(0, Math.min(1, (g.at - far * 24) / 220))
            readonly property real out: Math.max(0, Math.min(1, (g.back - far * 60) / 460))
            readonly property real k: (1 - (1 - in_) * (1 - in_)) * (1 - out * out)
            x: index % 12 * g.width / 12; y: Math.floor(index / 12) * g.height / 7
            width: g.width / 12 + 1; height: g.height / 7 + 1
            readonly property color ink: g.inks[index * 7 % 5]
            color: g.flat > 0 ? Qt.tint(ink, Qt.alpha(Col.bg, g.flat)) : ink
            radius: (1 - k) * width / 2
            scale: k
            rotation: (1 - k) * 90
            visible: k > 0.01
        }
    }
}
