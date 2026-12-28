import QtQuick
import QtQuick.Shapes
import qs.core

// esquina cóncava: rellena el rincón que deja un círculo. corner: 0 arriba-izq, 1 arriba-der, 2 abajo-der, 3 abajo-izq
Shape {
    id: f
    property int corner: 0
    property real r: 22
    property color color: Col.mid
    width: r; height: r
    rotation: corner * 90
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        fillColor: f.color; strokeWidth: -1
        // un píxel de más bajo la pieza vecina: sin costura
        startX: -1; startY: -1
        PathLine { x: f.r; y: -1 }
        PathLine { x: f.r; y: 0 }
        PathArc { x: 0; y: f.r; radiusX: f.r; radiusY: f.r; direction: PathArc.Counterclockwise }
        PathLine { x: -1; y: f.r }
        PathLine { x: -1; y: -1 }
    }
}
