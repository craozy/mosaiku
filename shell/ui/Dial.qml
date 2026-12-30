import QtQuick
import qs.core

// esfera en relieve: un aro de grafito con canto y, dentro, lo que se ponga. `face` la deja lista como reloj.
// En brutal el aro es de tinta y el reloj tiene cara; en pequeño, solo agujas
Item {
    id: d
    property real rim: width * 0.095
    property bool face: false
    property real lift: Math.max(2, width * 0.045)
    property int hour: 0
    property int minute: 0
    property real second: -1
    readonly property real u: width / 200
    default property alias inside: hole.data
    component Disc: Rectangle { anchors.centerIn: parent; height: width; radius: width / 2 }
    component Hand: Item { property real len; property real thick; property alias color: bar.color; anchors.centerIn: parent; Rectangle { id: bar; x: -width / 2; y: -parent.len * d.u; width: parent.thick * d.u; height: (parent.len + 12) * d.u; radius: width / 2 } }
    readonly property bool small: width < 60
    Rectangle { width: parent.width; height: width; radius: width / 2; x: Mat.raw ? y : 0; y: Mat.raw ? (d.small ? 0 : Mat.slab) : d.lift; color: Mat.edge(Mat.ink) }
    Rectangle { visible: !Mat.raw; width: parent.width; height: width; radius: width / 2; gradient: Gradient { GradientStop { position: 0; color: Mat.shine(Mat.ink) } GradientStop { position: 0.35; color: Mat.ink } GradientStop { position: 1; color: Qt.darker(Mat.ink, 1.25) } } }
    Disc { visible: !Mat.raw; width: d.width - 2 * d.rim; color: d.face ? Mat.shade(Mat.face) : Mat.edge(Mat.ink) }
    Disc { visible: Mat.raw; anchors.verticalCenterOffset: (width - d.height) / 2; width: d.width; color: Mat.ink; border.width: Mat.bw; border.color: Mat.rim }
    Item {
        id: hole
        anchors.centerIn: parent
        anchors.verticalCenterOffset: d.face ? 3 * d.u : 0
        width: d.width - 2 * d.rim - 4 * d.u; height: width
        Loader {
            active: d.face && !Mat.raw
            anchors.fill: parent
            sourceComponent: Item {
                Disc { width: parent.width - 6 * d.u; color: Mat.face }
                Repeater {
                    model: d.width < 60 ? 4 : 12
                    Item { required property int index; readonly property bool big: d.width < 60 || index % 3 === 0; anchors.centerIn: parent; rotation: index * (d.width < 60 ? 90 : 30); Rectangle { x: -width / 2; y: (parent.big ? -71 : -70) * d.u; width: (parent.big ? 8 : 4) * d.u; height: (parent.big ? 14 : 8) * d.u; radius: 1.5 * d.u; color: Mat.faceInk } }
                }
                Hand { rotation: (d.hour % 12 + d.minute / 60) * 30; len: 40; thick: 13; color: "#3a3a3b" }
                Hand { rotation: d.minute * 6; len: 58; thick: 10; color: Mat.edge(Col.p) }
                Hand { rotation: d.minute * 6; len: 56; thick: 5; color: Col.p }
                Hand { visible: d.second >= 0; rotation: d.second * 6; len: 60; thick: 3; color: Col.t }
                Disc { width: 24 * d.u; anchors.verticalCenterOffset: 3 * d.u; color: "#1f1f20" }
                Disc { width: 24 * d.u; color: "#565657" }
            }
        }
    }
    Loader {
        active: d.face && Mat.raw
        width: d.width; height: width
        sourceComponent: Item {
            component Bar: Item { id: hand; property real len; property real thick; property color ink; anchors.centerIn: parent; Rectangle { x: -width / 2; y: -hand.len * d.u - width / 2; width: hand.thick * d.u; height: hand.len * d.u + width; radius: width / 2; color: hand.ink; border.width: d.small ? 0 : 4.5 * d.u; border.color: Mat.ink } }
            Image { visible: !d.small; anchors.fill: parent; source: d.small ? "" : Qt.resolvedUrl("clock-face.svg"); sourceSize: Qt.size(Math.ceil(d.width * 2), Math.ceil(d.width * 2)); smooth: true; mipmap: true }
            Disc { visible: d.small; width: d.width - 5; color: "#ffd93d" }
            Bar { rotation: (d.hour % 12 + d.minute / 60) * 30; len: d.small ? 40 : 44; thick: d.small ? 20 : 17; ink: d.small ? Mat.ink : "#ff9fe0" }
            Bar { rotation: d.minute * 6; len: d.small ? 62 : 62; thick: d.small ? 16 : 15; ink: d.small ? Mat.ink : "#ff6b57" }
            Bar { visible: d.second >= 0; rotation: d.second * 6; len: 66; thick: 5; ink: Mat.ink }
            Disc { width: (d.small ? 26 : 22) * d.u; color: d.small ? Mat.ink : "#ff6b57"; border.width: 5 * d.u; border.color: Mat.ink }
        }
    }
}
