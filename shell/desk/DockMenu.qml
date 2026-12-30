import QtQuick
import QtQuick.Effects
import Quickshell
import qs.core
import qs.ui
import qs.services

// clic derecho en una pieza del dock
Layer {
    id: m
    required property var dock
    property string app: ""
    property bool byKeys: false
    name: "dockmenu-" + dock.name
    cover: true
    content: Component {
        Item {
            id: b
            readonly property point at: m.dock.spot(m.app)
            readonly property var entry: m.dock.entry(m.app)
            readonly property var wins: m.dock.groups[m.app] ?? []
            readonly property bool pinned: m.dock.pinned.includes(m.app)
            property bool in_: false
            focus: true
            Component.onCompleted: { in_ = true; if (m.byKeys) go(1); }
            function go(d) { const l = list.rows, i = l.findIndex(r => r.activeFocus); l[i < 0 ? (d > 0 ? 0 : l.length - 1) : (i + d + l.length) % l.length]?.forceActiveFocus(); }
            Keys.onDownPressed: go(1)
            Keys.onUpPressed: go(-1)
            Rectangle {
                id: card
                width: 260; height: list.height + 20
                x: Math.max(12, Math.min(b.width - width - 12, m.dock.pos === "left" ? b.at.x : m.dock.pos === "right" ? b.at.x - width : b.at.x - width / 2))
                y: Math.max(12, Math.min(b.height - height - 12, m.dock.tall ? b.at.y - height / 2 : b.at.y - height))
                radius: Mat.on ? 22 : 28
                color: Mat.paint("dock", Col.mid)
                Relief { h: Mat.slab }
                scale: b.in_ ? 1 : 0.9
                transformOrigin: m.dock.pos === "left" ? Item.Left : m.dock.pos === "right" ? Item.Right : Item.Bottom
                Behavior on scale { AMed {} }
                RectangularShadow { z: -1; anchors.fill: parent; radius: 28; blur: Mat.on ? 40 : 28; offset.y: Mat.on ? 20 : 6; color: Mat.on ? Mat.cast : Qt.rgba(0, 0, 0, 0.38) }
                MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
                LGroup {
                    id: list
                    x: 10; y: 10
                    width: 240
                    LItem { visible: !!b.entry; press: true; icon: b.wins.length ? "add" : "open_in_new"; title: b.wins.length ? Tr.t("Nueva ventana") : Tr.t("Abrir"); onClicked: { Ui.close(); Apps.open(b.entry); } }
                    Repeater {
                        model: Array.from(b.entry?.actions ?? []).filter(a => !/^new[-_ ]?window$/i.test(a.id)).slice(0, 4)
                        LItem { required property var modelData; press: true; icon: "chevron_right"; title: modelData.name; onClicked: { Ui.close(); Env.launch(modelData.command.map(s => "'" + s.replace(/'/g, "'\\''") + "'").join(" ")); } }
                    }
                    LItem { visible: !!b.entry; press: true; icon: b.pinned ? "keep_off" : "keep"; title: b.pinned ? Tr.t("Quitar del dock") : Tr.t("Anclar al dock"); onClicked: { Ui.close(); m.dock.pin(m.app); } }
                    LItem { visible: b.wins.length > 0; press: true; icon: "close"; title: b.wins.length > 1 ? Tr.t("Cerrar %1 ventanas", b.wins.length) : Tr.t("Cerrar"); onClicked: { const l = b.wins; Ui.close(); for (const v of l) Hypr.closeWin(v.address); } }
                }
            }
        }
    }
}
