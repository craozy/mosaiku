import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.ui
import qs.services

// barra de captura: la capa se va antes de capturar, y si hay espera, cuenta atrás
Scope {
    id: c
    property int delay: 0
    property bool sound: true
    property var next: null
    property int left: 0
    function run(...args) {
        next = args;
        Ui.close();
        if (delay > 0) { left = delay; tick.restart(); } else go.restart();
    }
    // lo que tarda la capa en irse de la pantalla
    Timer { id: go; interval: Mo.off ? 120 : 340; onTriggered: { const n = c.next; c.next = null; if (n) Env.run(...n); } }
    Timer { id: tick; interval: 1000; repeat: true; onTriggered: if (--c.left <= 0) { stop(); go.restart(); } }

    LazyLoader {
        active: c.left > 0
        PanelWindow {
            screen: Quickshell.screens.find(s => s.name === Ui.screen) ?? Quickshell.screens[0]
            anchors.bottom: true
            exclusionMode: ExclusionMode.Normal
            margins.bottom: 40
            implicitWidth: 120; implicitHeight: 120
            color: "transparent"
            WlrLayershell.namespace: "mosaiku-count"
            WlrLayershell.layer: WlrLayer.Overlay
            mask: Region {}
            MShape { anchors.fill: parent; shape: Sh.order[c.left % 8]; color: Col.pc }
            Tx { anchors.centerIn: parent; text: c.left; size: 48; w: 800; color: Col.inkPc }
        }
    }

    Layer {
        name: "capture"
        place: "bc"
        pad: 10
        corner: Mat.pick(40, 22, 36)
        color: Col.mid
        content: Component {
            Item {
                id: bar
                readonly property bool rec: Extra.recSince > 0
                implicitWidth: (rec ? live : row).implicitWidth
                implicitHeight: 48
                focus: true
                Component.onCompleted: Qt.callLater(() => (rec ? stopB : first).forceActiveFocus())
                Keys.onLeftPressed: step(false)
                Keys.onRightPressed: step(true)
                function step(d) { const i = bar.Window.activeFocusItem?.nextItemInFocusChain(d); if (i) i.forceActiveFocus(); }

                // botón de un grupo unido
                component G: Rectangle {
                    id: g
                    property string icon
                    property string text
                    property string tip
                    property bool main: false
                    property bool a: false      // el primero y el último redondean por fuera
                    property bool z_: false
                    readonly property bool hot: main || activeFocus
                    readonly property color ink: main ? Col.inkP : Col.on
                    readonly property real r: area.pressed ? 5 : hot ? 24 : 8
                    signal clicked()
                    height: 48
                    width: text ? gr.implicitWidth + 30 : 48
                    color: main ? Col.p : Mat.on ? Col.sc : Col.top
                    transform: Translate { x: Mat.raw ? y : 0; y: Mat.on && area.pressed ? Mat.key : 0 }
                    Relief { down: area.pressed }
                    topLeftRadius: Mat.raw ? height / 2 : Mat.on ? 14 : a ? 24 : r; bottomLeftRadius: topLeftRadius
                    topRightRadius: Mat.raw ? height / 2 : Mat.on ? 14 : z_ ? 24 : r; bottomRightRadius: topRightRadius
                    Behavior on topLeftRadius { AFast {} }
                    Behavior on topRightRadius { AFast {} }
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: text || tip
                    Keys.onReturnPressed: clicked()
                    Keys.onSpacePressed: clicked()
                    onActiveFocusChanged: tips.over(g, activeFocus)
                    Rectangle { anchors.fill: parent; topLeftRadius: g.topLeftRadius; bottomLeftRadius: topLeftRadius; topRightRadius: g.topRightRadius; bottomRightRadius: topRightRadius; color: g.ink; opacity: area.pressed ? 0.14 : area.containsMouse ? 0.08 : 0; Behavior on opacity { AFade {} } }
                    Rectangle { anchors.fill: parent; anchors.margins: -1; radius: 24; color: "transparent"; border.width: 3; border.color: Col.t; visible: g.activeFocus }
                    Row {
                        id: gr
                        anchors.centerIn: parent
                        spacing: 8
                        Ic { visible: g.icon !== ""; name: g.icon; size: 21; color: g.ink; anchors.verticalCenter: parent.verticalCenter }
                        Tx { visible: g.text !== ""; text: g.text; w: 600; color: g.ink; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: g.clicked(); onContainsMouseChanged: tips.over(g, containsMouse) }
                }

                Row {
                    id: row
                    visible: !bar.rec
                    spacing: 10
                    Row {
                        spacing: Mat.on ? 8 : 3
                        G { id: first; a: true; main: true; icon: "screenshot_region"; text: Tr.t("Zona"); onClicked: c.run("shot", "area") }
                        G { icon: "select_window"; text: Tr.t("Ventana"); onClicked: c.run("shot", "window") }
                        G { z_: true; icon: "screenshot_monitor"; text: Tr.t("Pantalla"); onClicked: c.run("shot", "full") }
                    }
                    Row {
                        spacing: Mat.on ? 8 : 3
                        G { a: true; icon: "text_fields"; tip: Tr.t("Copiar el texto de una zona"); onClicked: c.run("ocr") }
                        G { icon: "qr_code_scanner"; tip: Tr.t("Leer un código QR"); onClicked: c.run("qr") }
                        G { z_: true; icon: "colorize"; tip: Tr.t("Copiar un color"); onClicked: c.run("pick") }
                    }
                    Row {
                        spacing: 3
                        G { a: true; icon: "screen_record"; text: Tr.t("Grabar zona"); onClicked: c.run("rec", "area", c.sound ? "on" : "mute") }
                        G { icon: "videocam"; tip: Tr.t("Grabar la pantalla"); onClicked: c.run("rec", "full", c.sound ? "on" : "mute") }
                        G { z_: true; icon: c.sound ? "volume_up" : "volume_off"; tip: c.sound ? Tr.t("Grabar con sonido") : Tr.t("Grabar sin sonido"); onClicked: c.sound = !c.sound }
                    }
                    G { a: true; z_: true; icon: "timer"; text: Tr.t("%1 s", c.delay); tip: Tr.t("Esperar antes de capturar"); onClicked: c.delay = [0, 3, 5, 10][([0, 3, 5, 10].indexOf(c.delay) + 1) % 4] }
                    IcBtn { size: 48; glyph: 24; icon: "close"; tip: Tr.t("Cerrar"); onClicked: Ui.close() }
                }
                Row {
                    id: live
                    visible: bar.rec
                    spacing: 12
                    leftPadding: 14
                    Rectangle { width: 14; height: 14; radius: 7; color: Col.e; anchors.verticalCenter: parent.verticalCenter; SequentialAnimation on opacity { running: bar.rec && !Mo.off; loops: Animation.Infinite; NumberAnimation { to: 0.25; duration: 700 } NumberAnimation { to: 1; duration: 700 } } }
                    Tx { text: Tr.t("Grabando %1", Extra.recText); w: 600; font.features: ({ "tnum": 1 }); anchors.verticalCenter: parent.verticalCenter }
                    Btn { id: stopB; implicitHeight: 48; kind: "danger"; icon: "stop"; text: Tr.t("Parar"); onClicked: { Ui.close(); Env.run("rec"); } }
                    IcBtn { size: 48; glyph: 24; icon: "close"; tip: Tr.t("Cerrar"); onClicked: Ui.close() }
                }
                Bubble { id: tips; parent: bar }
            }
        }
    }
}
