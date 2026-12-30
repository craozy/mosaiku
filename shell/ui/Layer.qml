import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.core

// una capa que se abre con Ui.open === name: la ventana solo existe mientras se ve.
// place: tl tc tr cl cc cr bl bc br, o "at" (bajo el punto pulsado, Ui.at). Clic fuera o Escape la cierran
Scope {
    id: l
    required property string name
    property string place: "cc"
    property bool plain: false          // sin tarjeta: el contenido pinta su propio fondo
    property bool dim: false            // oscurece lo de detrás
    property bool cover: false          // tapa también la barra (capas a pantalla completa)
    property bool keys: true
    property real pad: 16
    property real gap: 12
    property real corner: Mat.pick(32, 24, 28)
    property color color: Col.low
    property Component content          // su raíz define implicitWidth e implicitHeight (o anchors.fill con cover)
    readonly property bool shown: Ui.open === name
    signal opened()
    signal closed()
    property bool alive: false
    onShownChanged: { if (shown) alive = true; else gone.restart(); }
    Component.onCompleted: if (shown) alive = true
    Timer { id: gone; interval: Mo.off ? 10 : 260; onTriggered: if (!l.shown) l.alive = false }

    LazyLoader {
        active: l.alive
        PanelWindow {
            id: win
            screen: Quickshell.screens.find(s => s.name === Ui.screen) ?? Quickshell.screens[0]
            color: "transparent"
            anchors { left: true; right: true; top: true; bottom: true }
            exclusionMode: l.cover ? ExclusionMode.Ignore : ExclusionMode.Normal
            WlrLayershell.namespace: "mosaiku-" + l.name
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: l.keys && l.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { width: l.shown ? win.width : 0; height: l.shown ? win.height : 0 }
            property bool in_: false
            Component.onCompleted: { in_ = true; l.opened(); }
            Component.onDestruction: l.closed()
            readonly property bool vis: in_ && l.shown

            Rectangle { anchors.fill: parent; color: "black"; opacity: l.dim && win.vis ? 0.45 : 0; Behavior on opacity { AFade {} } }
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: Ui.close() }
            Item {
                id: box
                focus: true
                Keys.onEscapePressed: Ui.close()
                readonly property string p: l.place
                readonly property real sx: win.screen?.x ?? 0
                width: l.cover ? win.width : Math.min(win.width - 2 * l.gap, ld.implicitWidth + 2 * l.pad)
                height: l.cover ? win.height : Math.min(win.height - 2 * l.gap, ld.implicitHeight + 2 * l.pad)
                x: l.cover ? 0 : p === "at" ? Math.max(l.gap, Math.min(win.width - width - l.gap, Ui.at.x - sx - width / 2)) : p[1] === "l" ? l.gap : p[1] === "r" ? win.width - width - l.gap : (win.width - width) / 2
                y: l.cover ? 0 : p === "at" ? (Cfg.d.bar.pos === "bottom" ? win.height - height - l.gap : l.gap) : p[0] === "t" ? l.gap : p[0] === "b" ? win.height - height - l.gap : (win.height - height) / 2
                readonly property int from: l.cover ? 0 : p === "at" ? (Cfg.d.bar.pos === "bottom" ? 1 : -1) : p[0] === "t" ? -1 : p[0] === "b" ? 1 : 0
                opacity: win.vis ? 1 : 0
                scale: win.vis || l.cover ? 1 : 0.92
                transformOrigin: from < 0 ? Item.Top : from > 0 ? Item.Bottom : Item.Center
                transform: Translate { y: win.vis ? 0 : box.from * 24; Behavior on y { AMed {} } }
                Behavior on opacity { AFade {} }
                Behavior on scale { AMed {} }
                RectangularShadow { visible: !l.plain && !l.cover; anchors.fill: parent; radius: l.corner; blur: Mat.on ? 40 : 28; offset.y: Mat.on ? 22 : 6; offset.x: Mat.on ? 10 : 0; color: Mat.on ? Mat.cast : Qt.rgba(0, 0, 0, 0.38) }
                Rectangle { visible: !l.plain && !l.cover; anchors.fill: parent; radius: l.corner; color: Mat.paint(l.name, l.color); Relief { h: Mat.slab } }
                MouseArea { anchors.fill: parent; visible: !l.cover; acceptedButtons: Qt.AllButtons }
                Loader {
                    id: ld
                    focus: true
                    x: l.cover ? 0 : l.pad; y: x
                    width: l.cover ? parent.width : Math.min(implicitWidth, parent.width - 2 * l.pad)
                    height: l.cover ? parent.height : Math.min(implicitHeight, parent.height - 2 * l.pad)
                    sourceComponent: l.content
                }
            }
        }
    }
}
