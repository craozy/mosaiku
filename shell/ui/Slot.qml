import QtQuick
import qs.core

// el tramo de surco que le toca a una fila (o a un botón de un grupo) y, si está elegida, la tecla que asoma en él.
// La fila pone el color y las esquinas de fuera; esto, el resto. Va el primero de sus hijos
Item {
    id: s
    property bool first: true
    property bool last: true
    property bool on: false
    property bool flat: false           // en horizontal: sin rayas entre medias
    property real inset: Mat.raw && !flat ? 5 : 4
    property color fill: Col.p
    property real corner: Math.max(4, Math.min(14, height / 2 - inset))
    anchors.fill: parent
    visible: Mat.on
    Dent { of: s.parent; on: !Mat.raw && (s.flat || s.first); lip: s.flat || s.last }
    // en brutal cada fila lleva su contorno y monta sobre la de arriba, así la raya de en medio es una sola
    Rectangle {
        visible: Mat.raw && !s.flat
        y: s.first ? 0 : -Mat.bw
        width: parent.width; height: parent.height - y
        topLeftRadius: s.parent?.topLeftRadius ?? 0; topRightRadius: topLeftRadius; bottomLeftRadius: s.parent?.bottomLeftRadius ?? 0; bottomRightRadius: bottomLeftRadius
        color: s.parent?.color ?? Col.high
        border.width: Mat.bw; border.color: Mat.rim
    }
    Rectangle { visible: !Mat.raw && Mat.on && !s.flat && !s.first && !s.on; x: 14; width: parent.width - 28; height: 1; color: Col.a(Col.line, 0.28) }
    Rectangle {
        visible: Mat.on && s.on
        anchors.fill: parent
        anchors.margins: s.inset
        anchors.bottomMargin: s.inset + (Mat.raw ? 0 : 2)
        radius: Mat.raw && s.flat ? height / 2 : s.corner
        color: s.fill
        Relief { h: Mat.raw ? 1 : Mat.key; on: !Mat.raw || !s.flat }
    }
}
