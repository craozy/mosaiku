import QtQuick
import qs.core

// esfera en relieve: un aro de grafito con canto y, dentro, lo que se ponga. `face` la deja lista como reloj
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
    Rectangle { width: parent.width; height: width; radius: width / 2; y: d.lift; color: Mat.edge(Mat.ink) }
    Rectangle { width: parent.width; height: width; radius: width / 2; gradient: Gradient { GradientStop { position: 0; color: Mat.shine(Mat.ink) } GradientStop { position: 0.35; color: Mat.ink } GradientStop { position: 1; color: Qt.darker(Mat.ink, 1.25) } } }
    Disc { width: d.width - 2 * d.rim; color: d.face ? Mat.shade(Mat.face) : Mat.edge(Mat.ink) }
    Item {
        id: hole
        anchors.centerIn: parent
        anchors.verticalCenterOffset: d.face ? 3 * d.u : 0
        width: d.width - 2 * d.rim - 4 * d.u; height: width
        Loader {
            active: d.face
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
}
