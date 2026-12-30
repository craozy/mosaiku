import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.ui
import qs.services

// sobre una pieza del dock: su nombre o sus ventanas en vivo; se captura solo mientras se ve
Rectangle {
    id: t
    required property var dock
    property string app: ""
    property bool shown: false
    readonly property var wins: dock.c.previews ? (dock.groups[app] ?? []).slice(0, dock.tall ? 3 : 5) : []
    readonly property var spots: dock.spots
    function aim(id) { leaveT.stop(); if (shown) app = id; else { next = id; showT.restart(); } }
    function leave() { showT.stop(); leaveT.restart(); }
    function hide() { showT.stop(); leaveT.stop(); shown = false; }
    property string next: ""
    Timer { id: showT; interval: 380; onTriggered: { t.app = t.next; t.shown = true; } }
    Timer { id: leaveT; interval: 260; onTriggered: if (!hov.hovered && !t.dock.keys) t.shown = false }
    HoverHandler { id: hov; onHoveredChanged: if (!hovered) t.leave() }

    readonly property real clear: dock.thick + 24 + dock.mag * dock.size * 0.42      // por encima de las piezas crecidas
    readonly property real mid: dock.base + dock.warp(spots[app] ?? 0)
    x: dock.pos === "left" ? clear : dock.pos === "right" ? dock.width - clear - width : Math.max(12, Math.min(dock.width - width - 12, mid - width / 2))
    y: dock.tall ? Math.max(12, Math.min(dock.height - height - 12, mid - height / 2)) : dock.height - clear - height
    width: body.width + 20; height: body.height + 20
    radius: Mat.on ? (wins.length ? 22 : 13) : wins.length ? 26 : 18
    color: Mat.paint("tip", Col.mid)
    Relief { h: Mat.pod }
    opacity: shown ? 1 : 0
    visible: opacity > 0
    scale: shown ? 1 : 0.92
    transformOrigin: dock.pos === "left" ? Item.Left : dock.pos === "right" ? Item.Right : Item.Bottom
    Behavior on opacity { AFade {} }
    Behavior on scale { AMed {} }
    RectangularShadow { visible: !Mat.raw; z: -1; anchors.fill: parent; radius: parent.radius; blur: 22; offset.y: 4; color: Qt.rgba(0, 0, 0, 0.35) }

    Grid {
        id: body
        x: 10; y: 10
        columns: t.dock.tall ? 1 : Math.max(1, t.wins.length)
        spacing: 8
        Tx { visible: !t.wins.length; text: t.app ? t.dock.title(t.app) : ""; size: 14; w: 600; leftPadding: 6; rightPadding: 6; width: Math.min(implicitWidth, 200) }
        Repeater {
            model: ScriptModel { values: t.visible ? t.wins : []; objectProp: "address" }
            Item {
                id: v
                required property var modelData
                readonly property var peer: { ToplevelManager.toplevels.values; return Hypr.wayland(modelData); }
                readonly property real tall: t.dock.tall ? 96 : 120
                width: t.dock.tall ? 170 : Math.max(120, Math.min(214, tall * modelData.size[0] / Math.max(1, modelData.size[1])))
                height: tall + 30
                Rectangle { anchors.fill: parent; anchors.margins: -4; radius: Mat.on ? 16 : 20; color: Col.high; visible: va.containsMouse || xb.hovered }
                Rectangle {
                    id: pic
                    width: parent.width; height: v.tall
                    radius: 16
                    color: Col.low
                    Ic { anchors.centerIn: parent; visible: !cast.hasContent; name: "web_asset"; size: 32; color: Col.line }
                    ScreencopyView {
                        id: cast
                        anchors.centerIn: parent
                        captureSource: v.peer
                        live: t.shown
                        constraintSize: Qt.size(pic.width, pic.height)
                        // se reduce en dos pasos: de una vez, el texto se rompe
                        layer.enabled: true
                        layer.textureSize: Qt.size(Math.max(1, width * 2), Math.max(1, height * 2))
                        layer.mipmap: true
                        layer.smooth: true
                        layer.effect: MultiEffect { maskEnabled: true; maskSource: mask; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                    }
                    Rectangle { id: mask; anchors.centerIn: parent; width: cast.width; height: cast.height; radius: 14; visible: false; layer.enabled: true }
                }
                Tx { y: v.tall + 4; x: 6; width: parent.width - 12; height: 24; text: v.modelData.title || v.modelData.class; size: 13; w: v.modelData.address === Hypr.activeAddr ? 700 : 500 }
                MouseArea { id: va; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.MiddleButton; onClicked: m => { if (m.button === Qt.MiddleButton) return Hypr.closeWin(v.modelData.address); Hypr.focusWin(v.modelData.address); t.hide(); } }
                IcBtn { id: xb; visible: va.containsMouse || hovered; anchors { right: parent.right; top: parent.top; margins: 4 } size: 30; icon: "close"; fill: Col.ec; ink: Col.inkEc; tip: Tr.t("Cerrar ventana"); onClicked: Hypr.closeWin(v.modelData.address) }
            }
        }
    }
}
