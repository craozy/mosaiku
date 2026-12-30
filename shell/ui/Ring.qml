import QtQuick
import QtQuick.Shapes
import qs.core

Item {
    id: r
    property real value: 0
    property string icon
    property real thick: Math.max(3, width * 0.12)
    property color ink: Col.p
    property real shown: value
    implicitWidth: 60; implicitHeight: 60
    Behavior on shown { ASlow {} }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath { strokeColor: Mat.rail; strokeWidth: r.thick; fillColor: "transparent"; PathAngleArc { centerX: r.width / 2; centerY: r.height / 2; radiusX: (r.width - r.thick) / 2; radiusY: radiusX; startAngle: 0; sweepAngle: 360 } }
        ShapePath { strokeColor: r.ink; strokeWidth: r.thick; capStyle: ShapePath.RoundCap; fillColor: "transparent"; PathAngleArc { centerX: r.width / 2; centerY: r.height / 2; radiusX: (r.width - r.thick) / 2; radiusY: radiusX; startAngle: -90; sweepAngle: 360 * Math.max(0.001, Math.min(1, r.shown)) } }
    }
    Ic { anchors.centerIn: parent; name: r.icon; size: r.width * 0.4; color: Mat.on && Qt.colorEqual(r.ink, Col.p) ? Col.pi : r.ink; visible: r.icon !== "" }
}
