import QtQuick
import qs.core
import qs.ui
import qs.services

Layer {
    name: "battery"
    place: "at"
    color: Col.mid
    pad: 12
    content: Component {
        PopBody {
            id: b
            wide: 388
            title: Tr.t("Baterías")
            readonly property real secs: Batt.main ? (Batt.charging ? Batt.main.timeToFull : Batt.main.timeToEmpty) : 0
            function span(s) { const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60); return h && m ? Tr.t("%1 h %2 min", h, m) : h ? Tr.t("%1 h", h) : Tr.t("%1 min", m); }
            Column {
                width: parent.width
                spacing: 5
                Repeater {
                    model: Batt.list
                    Rectangle {
                        id: c
                        required property var modelData
                        readonly property bool low: modelData.value <= 0.15 && !modelData.charging
                        width: parent.width; height: 44; radius: 14
                        color: Mat.on ? Col.high : Col.sc
                        Dent {}
                        Accessible.name: modelData.name + " " + num.text
                        Rectangle { height: parent.height; radius: 14; width: Math.max(28, parent.width * Math.min(1, c.modelData.value)); topRightRadius: c.modelData.value > 0.97 ? 14 : 4; bottomRightRadius: topRightRadius; color: c.low ? Col.ec : Col.pc }
                        Ic { id: ic; x: 14; anchors.verticalCenter: parent.verticalCenter; name: c.modelData.icon; color: c.low ? Col.inkEc : Col.inkPc }
                        Tx { anchors { left: ic.right; leftMargin: 8; right: bolt.left; rightMargin: 8; verticalCenter: parent.verticalCenter } text: c.modelData.name; w: 600; color: c.low ? Col.inkEc : Col.inkPc }
                        Ic { id: bolt; visible: c.modelData.charging; width: visible ? implicitWidth : 0; anchors { right: num.left; rightMargin: 4; verticalCenter: parent.verticalCenter } name: "bolt"; size: 20; color: Col.inkSc }
                        Tx { id: num; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } text: Math.round(c.modelData.value * 100) + "%"; w: 600; color: c.modelData.value > 0.93 ? Col.inkPc : Col.inkSc; font.features: ({ "tnum": 1 }) }
                    }
                }
            }
            LGroup { visible: !Batt.there; width: parent.width; LItem { icon: "battery_unknown"; title: Tr.t("No hay ninguna batería") } }
            Tx { visible: b.secs > 60; width: parent.width; leftPadding: 4; size: 13; color: Col.soft; text: Batt.charging ? Tr.t("Llena en %1", b.span(b.secs)) : Tr.t("Quedan %1", b.span(b.secs)) }
        }
    }
}
