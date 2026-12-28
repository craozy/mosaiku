import QtQuick
import QtQuick.Shapes
import qs.core

// progreso ondulado: la onda corre mientras `live`; parada, es una línea. seek(0..1) al pulsar
Item {
    id: w
    property real value: 0
    property bool live: false
    property real amp: live && !Mo.off ? 3.2 : 0
    property real phase: 0
    property bool canSeek: false
    property color ink: Col.p
    signal seek(real v)
    implicitHeight: 18
    implicitWidth: 160
    Behavior on amp { AMed {} }
    NumberAnimation on phase { running: w.live && w.visible && !Mo.off; from: 0; to: 1; duration: 1100; loops: Animation.Infinite }
    readonly property real edge: Math.max(0, Math.min(1, value)) * width
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: w.ink; strokeWidth: 4; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            PathPolyline {
                path: {
                    const o = [], y = w.height / 2, len = 22, end = Math.max(2, w.edge - 2);
                    for (let x = 2; x <= end; x += 2) o.push(Qt.point(x, y + w.amp * Math.sin((x / len - w.phase) * 2 * Math.PI) * Math.min(1, (x - 2) / 8, (end - x) / 8 + 0.15)));
                    if (o.length < 2) return [Qt.point(2, y), Qt.point(2.1, y)];
                    return o;
                }
            }
        }
        ShapePath {
            strokeColor: w.edge < w.width - 10 ? Col.sc : "transparent"; strokeWidth: 4; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            startX: Math.min(w.width - 2, w.edge + 7); startY: w.height / 2
            PathLine { x: w.width - 2; y: w.height / 2 }
        }
    }
    MouseArea { anchors.fill: parent; enabled: w.canSeek; cursorShape: Qt.PointingHandCursor; onClicked: m => w.seek(m.x / width) }
}
