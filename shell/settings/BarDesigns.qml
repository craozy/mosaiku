import QtQuick
import qs.core
import qs.ui
import qs.bar

// los cuatro diseños de cada módulo, vivos. Solo se dibujan los que están a la vista
Column {
    id: ds
    property var page
    property string only: "all"         // all | still | live
    width: parent?.width ?? 600
    spacing: 10
    readonly property var picks: only === "still" ? [0, 1] : only === "live" ? [2, 3] : [0, 1, 2, 3]
    readonly property int cols: Math.min(picks.length, width < 560 ? 2 : 4)

    Flow {
        width: parent.width
        spacing: 8
        Seg { h: 34; options: [{ v: "all", t: Tr.t("Todos") }, { v: "still", t: Tr.t("Estáticos") }, { v: "live", t: Tr.t("Animados") }]; value: ds.only; onPick: v => ds.only = v }
        Btn { implicitHeight: 34; size: 14; pad: 14; kind: "text"; text: Tr.t("Todo estático"); onClicked: Cfg.set("bar.mods", Act.obj(Mods.all.map(k => [k, 0]))) }
        Btn { implicitHeight: 34; size: 14; pad: 14; text: Tr.t("Todo animado"); onClicked: Cfg.set("bar.mods", Act.obj(Mods.all.map((k, i) => [k, 2 + i % 2]))) }
    }
    Repeater {
        model: Mods.all
        Rectangle {
            id: c
            required property string modelData
            readonly property string k: modelData
            readonly property bool seen: { const t = ds.page.contentY, y = (ds.parent?.y ?? 0) + c.y; return y < t + ds.page.height + 200 && y + height > t - 200; }
            readonly property bool unused: Mods.lay.off[0].includes(k)
            width: ds.width
            height: gr.height + 58
            radius: Mat.on ? 20 : 26
            color: Col.high
            Dent {}
            Tx { x: 18; y: 12; text: Mods.name(c.k); w: 700; width: parent.width / 2 - 20 }
            Tx { x: parent.width / 2; y: 12; width: parent.width / 2 - 18; horizontalAlignment: Text.AlignRight; size: 13; color: Col.soft; text: c.unused ? Tr.t("Sin usar en la barra") : Mods.designs[c.k][Mods.des(c.k)] }
            Grid {
                id: gr
                x: 14; y: 44
                columns: ds.cols; spacing: 6
                Repeater {
                    model: ds.picks
                    Rectangle {
                        id: b
                        required property int modelData
                        readonly property bool on: Mods.des(c.k) === modelData
                        readonly property bool live: modelData > 1
                        width: (ds.width - 28 - 6 * (ds.cols - 1)) / ds.cols
                        height: 112
                        radius: Mat.on ? 16 : on ? 30 : 20
                        color: Mat.on ? Col.low : Col.low
                        Relief { h: 0; line: b.on ? 3 : 0 }
                        border.width: on ? 3 : 0; border.color: Col.p
                        clip: true
                        Behavior on radius { AFast {} }
                        activeFocusOnTab: true
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: Mods.name(c.k) + ": " + Mods.designs[c.k][modelData]
                        Accessible.checked: on
                        function pick() { Cfg.set("bar.mods." + c.k, modelData); }
                        Keys.onReturnPressed: pick()
                        Keys.onSpacePressed: pick()
                        Rectangle { anchors.fill: parent; radius: parent.radius; color: Col.on; opacity: ba.containsMouse ? 0.06 : 0 }
                        Item {
                            width: parent.width; height: 64; y: 6
                            Rectangle {
                                anchors.centerIn: parent
                                width: ld.width + 8; height: 48; radius: Mat.on && !Mat.raw ? 17 : 24
                                color: Col.mid
                                Relief { h: 4 }
                                scale: Math.min(1, (b.width - 14) / width)
                                Loader { id: ld; x: 4; y: 4; active: c.seen; sourceComponent: Component { Item { width: bm.width; height: 40; BarMod { id: bm; k: c.k; des: b.modelData; inert: true } } } }
                            }
                        }
                        Tx { y: 70; width: parent.width - 12; x: 6; horizontalAlignment: Text.AlignHCenter; text: Mods.designs[c.k][b.modelData]; size: 14; w: 600 }
                        Row {
                            y: 89; anchors.horizontalCenter: parent.horizontalCenter; spacing: 4
                            Ic { visible: b.live; name: "animation"; size: 14; color: Col.soft; anchors.verticalCenter: parent.verticalCenter }
                            Tx { text: b.live ? Tr.t("Animado") : Tr.t("Estático"); size: 12; color: Col.soft }
                        }
                        Rectangle { anchors.fill: parent; anchors.margins: b.on ? 5 : 0; radius: parent.radius - (b.on ? 5 : 0); color: "transparent"; border.width: 3; border.color: Col.t; visible: b.activeFocus }
                        MouseArea { id: ba; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.pick() }
                    }
                }
            }
        }
    }
}
