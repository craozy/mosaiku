import QtQuick
import QtQuick.Shapes
import qs.core

// una figura de Material; al cambiar `shape` se transforma en la nueva
Item {
    id: m
    property string shape: "circle"
    property color color: Col.pc
    property real turn: 0
    property var from: Sh.of(shape)
    property var to: Sh.of(shape)
    property real k: 1
    onShapeChanged: {
        const a = from, b = to, q = k;
        from = a.map((p, i) => [p[0] + (b[i][0] - p[0]) * q, p[1] + (b[i][1] - p[1]) * q]);
        to = Sh.of(shape);
        morph.restart();
    }
    AMed { id: morph; target: m; property: "k"; from: 0; to: 1 }
    Shape {
        anchors.fill: parent
        rotation: m.turn
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: m.color
            strokeWidth: -1
            PathPolyline {
                path: {
                    const a = m.from, b = m.to, q = m.k, w = m.width, h = m.height, o = [];
                    for (let i = 0; i < a.length; i++) o.push(Qt.point((a[i][0] + (b[i][0] - a[i][0]) * q) * w, (a[i][1] + (b[i][1] - a[i][1]) * q) * h));
                    o.push(o[0]);
                    return o;
                }
            }
        }
    }
}
