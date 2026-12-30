import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.ui

Column {
    id: sh
    width: parent?.width ?? 600
    spacing: 12
    readonly property int cols: width < 560 ? 2 : 4
    Grid {
        columns: sh.cols; spacing: 6
        Repeater {
            model: [
                { v: "groups", t: Tr.t("Grupos"), s: Tr.t("Cada grupo, su pieza"), r: [[6, 10], [19, 14], [40, 20], [67, 12], [82, 12]] },
                { v: "zones", t: Tr.t("Por zonas"), s: Tr.t("Una pieza por lado"), r: [[6, 27], [40, 20], [67, 27]] },
                { v: "whole", t: Tr.t("Entera"), s: Tr.t("Una sola banda"), r: [[6, 88]] },
                { v: "notch", t: Tr.t("Notch"), s: Tr.t("Sale del borde, en tres piezas"), r: [[0, 27], [36, 28], [73, 27]] }
            ]
            Rectangle {
                id: b
                required property var modelData
                readonly property bool on: Cfg.d.bar.shape === modelData.v
                readonly property bool notch: modelData.v === "notch"
                readonly property bool low: Cfg.d.bar.pos === "bottom"
                width: (sh.width - 6 * (sh.cols - 1)) / sh.cols
                height: 156
                radius: Mat.on ? 20 : on ? 36 : 24
                color: on || Mat.on ? Col.sc : Col.high
                Relief { line: b.on ? 3 : 0 }
                border.width: on ? 3 : 0; border.color: Col.p
                Behavior on radius { AFast {} }
                Behavior on color { ATint {} }
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData.t
                Accessible.checked: on
                function pick() { Cfg.set("bar.shape", modelData.v); }
                Keys.onReturnPressed: pick()
                Keys.onSpacePressed: pick()
                Rectangle { anchors.fill: parent; radius: parent.radius; color: Col.on; opacity: ba.containsMouse ? 0.06 : 0 }
                ClippingRectangle {
                    id: pic
                    x: 12; y: 12; width: parent.width - 24; height: 78
                    radius: Mat.on ? 12 : b.on ? 24 : 14
                    color: Col.pc
                    Repeater {
                        model: b.modelData.r
                        Rectangle {
                            required property var modelData
                            x: pic.width * modelData[0] / 100; width: pic.width * modelData[1] / 100
                            height: b.notch ? 14 : 12
                            y: b.low ? pic.height - height - (b.notch ? 0 : 9) : b.notch ? 0 : 9
                            radius: b.notch ? 0 : 6
                            bottomLeftRadius: b.notch && !b.low ? 7 : radius; bottomRightRadius: bottomLeftRadius
                            topLeftRadius: b.notch && b.low ? 7 : radius; topRightRadius: topLeftRadius
                            color: Col.p
                        }
                    }
                }
                Tx { x: 8; y: 98; width: parent.width - 16; horizontalAlignment: Text.AlignHCenter; text: b.modelData.t; w: 700; color: b.on ? Col.inkSc : Col.on }
                Tx { x: 8; y: 118; width: parent.width - 16; height: 32; verticalAlignment: Text.AlignTop; horizontalAlignment: Text.AlignHCenter; text: b.modelData.s; size: 12; color: b.on ? Col.inkSc : Col.soft; wrapMode: Text.WordWrap; maximumLineCount: 2 }
                Rectangle { anchors.fill: parent; radius: parent.radius; color: "transparent"; border.width: 3; border.color: Col.t; visible: b.activeFocus }
                MouseArea { id: ba; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.pick() }
            }
        }
    }
    LGroup {
        width: parent.width
        visible: Cfg.d.bar.shape === "notch"
        OptSw { key: "bar.notch_notifs"; title: Tr.t("Avisos desde el notch"); sub: Tr.t("Las notificaciones salen de él") }
    }
    LGroup {
        width: parent.width
        OptSeg { key: "bar.nums"; title: Tr.t("Números de los espacios"); sub: Tr.t("En los diseños que los llevan"); options: [{ v: "roman", t: "I II III" }, { v: "arabic", t: "1 2 3" }] }
        Opt {
            id: big
            title: Tr.t("Tamaño de la barra")
            sub: Tr.t("Con sus módulos, sus iconos y el notch")
            readonly property real now: Math.round(70 + sl.shown * 60)
            Slid { id: sl; width: big.roomy ? 260 : big.inner - 50; wheel: false; tip: big.title; value: ((Cfg.d.bar.size || 100) - 70) / 60; valueText: big.now + "%"; step: 1 / 12; onDone: v => Cfg.set("bar.size", Math.round((70 + v * 60) / 5) * 5) }
            IcBtn { icon: "restart_alt"; tip: Tr.t("Tamaño de serie"); enabled: Cfg.d.bar.size !== 100; anchors.verticalCenter: parent?.verticalCenter; onClicked: Cfg.set("bar.size", 100) }
        }
        OptSeg { key: "bar.pos"; title: Tr.t("Posición de la barra"); options: [{ v: "top", t: Tr.t("Arriba") }, { v: "bottom", t: Tr.t("Abajo") }] }
        OptSeg { visible: Quickshell.screens.length > 1; key: "bar.screens"; title: Tr.t("En qué pantallas"); options: [{ v: "all", t: Tr.t("En todas") }, ...Quickshell.screens.map(s => ({ v: s.name, t: s.name }))] }
        OptSw { key: "bar.seconds"; title: Tr.t("Segundos"); sub: Tr.t("En el reloj de la barra") }
    }
}
