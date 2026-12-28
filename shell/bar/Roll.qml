import QtQuick
import qs.core

// una lista que pasa de una en una, hacia arriba
Item {
    id: r
    property var model: []
    property Component delegate
    property bool run: true
    property int at: 0
    property real every: 2400
    readonly property real cell: 24
    clip: true
    height: cell
    anchors.verticalCenter: parent?.verticalCenter
    implicitWidth: col.implicitWidth
    width: implicitWidth
    Column {
        id: col
        y: -r.at * r.cell
        Behavior on y { AMed {} }
        Repeater { model: r.model; Item { required property var modelData; required property int index; width: ld.implicitWidth; height: r.cell; Loader { id: ld; x: (col.width - width) / 2; anchors.verticalCenter: parent.verticalCenter; property var modelData: parent.modelData; property int index: parent.index; sourceComponent: r.delegate } } }
    }
    Timer { interval: r.every; repeat: true; running: r.run && r.visible && r.model.length > 1; onTriggered: r.at = (r.at + 1) % r.model.length }
}
