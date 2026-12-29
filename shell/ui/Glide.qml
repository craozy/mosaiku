import QtQuick
import qs.core

// un texto de una línea que, si no cabe, se desliza para leerse entero mientras `run`: hasta el final, espera y vuelve
Item {
    id: g
    property alias text: t.text
    property alias label: t             // letra, color…
    property bool run: false
    readonly property real over: Math.max(0, Math.ceil(t.implicitWidth - width))
    readonly property bool go: run && over > 0
    readonly property bool away: go || t.x < -0.5       // recortado con «…» solo en su sitio
    implicitWidth: t.implicitWidth
    implicitHeight: t.implicitHeight
    clip: away
    onGoChanged: { if (go) back.stop(); else if (t.x < 0) back.restart(); }
    onTextChanged: t.x = 0
    Tx { id: t; width: g.away ? implicitWidth : g.width; height: g.height; elide: g.away ? Text.ElideNone : Text.ElideRight }
    SequentialAnimation {
        running: g.go
        loops: Animation.Infinite
        PauseAnimation { duration: 350 }        // pasar de largo por encima no lo mueve
        NumberAnimation { target: t; property: "x"; to: -g.over; duration: Mo.off ? 0 : Math.max(500, g.over * 18); easing.type: Easing.InOutSine }
        PauseAnimation { duration: 1400 }
        NumberAnimation { target: t; property: "x"; to: 0; duration: Mo.off ? 0 : Math.max(400, g.over * 7); easing.type: Easing.InOutSine }
        PauseAnimation { duration: 700 }
    }
    NumberAnimation { id: back; target: t; property: "x"; to: 0; duration: Mo.off ? 0 : 220; easing.type: Easing.OutCubic }
}
