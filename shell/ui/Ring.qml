import QtQuick
import QtQuick.Shapes
import qs.core

Item {
    id: r
    property real value: 0
    property string icon
    property real thick: Math.max(3, width * 0.12)
    readonly property real fat: Mat.raw ? Math.max(thick, width * 0.2) : thick
    readonly property real rim: Mat.raw ? Math.max(1.5, Math.min(2.5, width * 0.045)) : 0          // el contorno, dentro del grueso
    property color ink: Col.p
    property real shown: value
    implicitWidth: 60; implicitHeight: 60
    Behavior on shown { ASlow {} }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath { strokeColor: Mat.raw ? Mat.rim : Mat.rail; strokeWidth: r.fat; fillColor: "transparent"; PathAngleArc { centerX: r.width / 2; centerY: r.height / 2; radiusX: (r.width - r.fat) / 2; radiusY: radiusX; startAngle: 0; sweepAngle: 360 } }
        ShapePath { strokeColor: Mat.raw ? Col.high : "transparent"; strokeWidth: Mat.raw ? r.fat - 2 * r.rim : -1; fillColor: "transparent"; PathAngleArc { centerX: r.width / 2; centerY: r.height / 2; radiusX: (r.width - r.fat) / 2; radiusY: radiusX; startAngle: 0; sweepAngle: 360 } }
        ShapePath { strokeColor: r.ink; strokeWidth: r.fat - 2 * r.rim; capStyle: Mat.raw ? ShapePath.FlatCap : ShapePath.RoundCap; fillColor: "transparent"; PathAngleArc { centerX: r.width / 2; centerY: r.height / 2; radiusX: (r.width - r.fat) / 2; radiusY: radiusX; startAngle: -90; sweepAngle: 360 * Math.max(0.001, Math.min(1, r.shown)) } }
    }
    Ic { anchors.centerIn: parent; name: r.icon; size: r.width * (Mat.raw ? 0.36 : 0.4); color: Mat.on && Qt.colorEqual(r.ink, Col.p) ? Col.pi : r.ink; visible: r.icon !== "" }
}
