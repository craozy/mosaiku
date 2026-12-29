import QtQuick
import qs.core

// un adorno que da vueltas sin fin: `v` va de `from` a `to` al pulso de Tick. Con NumberAnimation bastaba uno para que la barra
// entera se redibujara al ritmo de la pantalla (144 veces por segundo en algunas), siempre
QtObject {
    id: b
    property bool running: false
    property real from: 0
    property real to: 360
    property real duration: 9000
    property real at: 0                 // 0..1
    readonly property real v: from + (to - from) * at
    readonly property real breath: 0.5 - 0.5 * Math.cos(at * 2 * Math.PI)       // va y vuelve: 0, 1, 0
    signal beat()
    property bool counted: false
    function count(on) { if (on === counted) return; counted = on; Tick.users += on ? 1 : -1; }
    onRunningChanged: count(running)
    Component.onCompleted: count(running)
    Component.onDestruction: count(false)
    readonly property Connections link: Connections { target: Tick; enabled: b.running; function onBeat() { b.at = (b.at + Tick.step * 1000 / b.duration) % 1; b.beat(); } }
}
