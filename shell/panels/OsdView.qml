import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.ui
import qs.services

// el aviso de volumen, micrófono o brillo: se ve y no se toca
Scope {
    id: o
    readonly property bool on: Osd.kind !== ""
    property bool alive: false
    property string kind: "vol"
    function take() { if (on) { kind = Osd.kind; alive = true; } else gone.restart(); }
    onOnChanged: take()
    Connections { target: Osd; function onKindChanged() { o.take(); } }
    Timer { id: gone; interval: Mo.off ? 10 : 260; onTriggered: if (!o.on) o.alive = false }

    LazyLoader {
        active: o.alive
        PanelWindow {
            id: w
            property bool in_: false
            readonly property bool vis: in_ && o.on
            readonly property bool quiet: o.kind === "vol" ? Audio.muted : o.kind === "mic" ? Audio.micMuted : false
            screen: Quickshell.screens.find(s => s.name === Osd.screen) ?? Quickshell.screens[0]
            color: "transparent"
            anchors { bottom: !Notifs.low; top: Notifs.low }
            margins { bottom: 6; top: 6 }
            implicitWidth: 380
            implicitHeight: 110
            exclusionMode: ExclusionMode.Normal     // sin esto apartaría las ventanas
            WlrLayershell.namespace: "mosaiku-osd"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region {}
            Component.onCompleted: in_ = true
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 24
                width: 320; height: 60
                opacity: w.vis ? 1 : 0
                scale: w.vis ? 1 : 0.94
                transform: Translate { y: w.vis ? 0 : Notifs.low ? -24 : 24; Behavior on y { AMed {} } }
                Behavior on opacity { AFade {} }
                Behavior on scale { AMed {} }
                RectangularShadow { anchors.fill: parent; radius: Mat.on && !Mat.raw ? 20 : 30; blur: 24; offset.y: Mat.on ? 12 : 5; color: Mat.on ? Mat.cast : Qt.rgba(0, 0, 0, 0.36) }
                Rectangle { anchors.fill: parent; radius: Mat.on && !Mat.raw ? 20 : 30; color: Mat.paint("osd", Col.mid); Relief { h: Mat.pod } }
                Slid {
                    anchors { left: parent.left; leftMargin: 14; right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
                    icon: o.kind === "mic" ? (Audio.micMuted ? "mic_off" : "mic") : o.kind === "bright" ? "brightness_6" : Audio.icon
                    tip: o.kind === "mic" ? Tr.t("Micrófono") : o.kind === "bright" ? Tr.t("Brillo") : Tr.t("Volumen")
                    value: o.kind === "mic" ? Audio.micVol : o.kind === "bright" ? Osd.value : Audio.vol
                    dim: w.quiet
                }
            }
        }
    }
}
