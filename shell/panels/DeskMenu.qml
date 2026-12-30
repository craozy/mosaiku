import QtQuick
import QtQuick.Effects
import qs.core
import qs.ui

// clic derecho en el escritorio: se abre junto al punto pulsado, hacia donde quepa
Layer {
    name: "deskmenu"
    cover: true
    content: Component {
        Item {
            id: b
            readonly property var scr: Window.window?.screen ?? null
            readonly property real px: Ui.at.x - (scr?.x ?? 0)
            readonly property real py: Ui.at.y - (scr?.y ?? 0)
            readonly property bool west: px + card.width + 12 > width
            readonly property bool north: py + card.height + 12 > height
            property bool in_: false
            Component.onCompleted: in_ = true
            Rectangle {
                id: card
                width: 250; height: list.implicitHeight + 12
                x: Math.max(12, b.west ? b.px - width : b.px)
                y: Math.max(12, b.north ? b.py - height : b.py)
                radius: Mat.on ? 22 : 28
                color: Mat.paint("deskmenu", Col.mid)
                Relief { h: Mat.slab }
                scale: b.in_ ? 1 : 0.9
                transformOrigin: b.north ? (b.west ? Item.BottomRight : Item.BottomLeft) : b.west ? Item.TopRight : Item.TopLeft
                Behavior on scale { AMed {} }
                RectangularShadow { z: -1; anchors.fill: parent; radius: 28; blur: Mat.on ? 40 : 28; offset.y: Mat.on ? 20 : 6; color: Mat.on ? Mat.cast : Qt.rgba(0, 0, 0, 0.38) }
                MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
                PopBody {
                    id: list
                    x: 6; y: 6
                    width: 238; height: implicitHeight
                    LGroup {
                        width: parent.width
                        LItem { press: true; icon: "widgets"; title: Tr.t("Editar widgets"); onClicked: { Ui.close(); Ui.edit = true; } }
                        LItem { press: true; icon: "wallpaper"; title: Tr.t("Cambiar fondo"); onClicked: Ui.show("wall", Ui.screen) }
                        LItem { press: true; icon: "apps"; title: Tr.t("Aplicaciones"); onClicked: Ui.show("launcher", Ui.screen) }
                        LItem { press: true; icon: "settings"; title: Tr.t("Ajustes"); onClicked: Ui.goSettings("") }
                    }
                }
            }
        }
    }
}
