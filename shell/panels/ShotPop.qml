import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core
import qs.ui
import qs.services

// la miniatura que sale al capturar o al terminar de grabar; se va sola si nadie la mira
Scope {
    id: s
    property string file
    property bool shown: false
    property string screen
    property string thumb               // en los vídeos, el primer fotograma
    readonly property bool video: /\.(mp4|mkv|webm|gif)$/i.test(file)
    signal edit(string file)
    function shot(f) { if (!f) return; thumb = ""; file = f; screen = Hypr.screen; if (video) frame.running = true; else thumb = f; shown = true; alive.active = true; gone.restart(); }
    function hide() { shown = false; }
    function url(f) { return f ? "file://" + f.split("/").map(encodeURIComponent).join("/") : ""; }
    function quote(f) { return "'" + f.replace(/'/g, "'\\''") + "'"; }
    function open() { Env.launch("xdg-open " + quote(file)); hide(); }
    function folder() { Env.launch("xdg-open " + quote(file.slice(0, file.lastIndexOf("/")))); hide(); }
    function copy() { Snd.play("copia"); Quickshell.execDetached(["sh", "-c", s.video ? "printf 'file://%s\\r\\n' \"$1\" | wl-copy --type text/uri-list" : "wl-copy --type image/png < \"$1\"", "sh", file]); done.restart(); }
    // a la papelera; sin papelera, se borra
    function trash() { Quickshell.execDetached(["sh", "-c", "gio trash -- \"$1\" 2>/dev/null || rm -f -- \"$1\"", "sh", file]); hide(); }
    Process {
        id: frame
        readonly property string out: Quickshell.env("XDG_RUNTIME_DIR") + "/mosaiku-frame.png"
        command: ["ffmpeg", "-v", "quiet", "-y", "-ss", "0.3", "-i", s.file, "-frames:v", "1", "-vf", "scale=720:-2", out]
        onExited: code => { if (code === 0) s.thumb = out; }
    }
    // deja sitio a lo que se abra: la barra de captura cae en el mismo rincón
    Connections { target: Ui; function onOpenChanged() { if (Ui.open) s.hide(); } }
    Timer { id: gone; interval: 8000; onTriggered: s.shown = false }
    Timer { id: done; interval: 1500 }

    LazyLoader {
        id: alive
        PanelWindow {
            id: win
            screen: Quickshell.screens.find(x => x.name === s.screen) ?? Quickshell.screens[0]
            anchors { right: true; bottom: true }
            exclusionMode: ExclusionMode.Normal
            implicitWidth: 400; implicitHeight: card.height + 40
            color: "transparent"
            WlrLayershell.namespace: "mosaiku-shot"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            mask: Region { item: card }
            property bool in_: false
            readonly property bool vis: in_ && s.shown
            Component.onCompleted: in_ = true
            Timer { interval: Mo.off ? 10 : 360; running: win.in_ && !s.shown; onTriggered: alive.active = false }
            Rectangle {
                id: card
                x: win.vis ? 28 : 400
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 12
                width: 360; height: col.height + 28
                radius: Mat.on ? 24 : 32
                color: Mat.paint("shot", Col.mid)
                Relief { h: Mat.pod }
                opacity: win.vis ? 1 : 0
                Behavior on x { AMed {} }
                Behavior on opacity { AFade {} }
                focus: true
                Keys.onEscapePressed: s.hide()
                HoverHandler { id: over; onHoveredChanged: if (hovered) gone.stop(); else if (s.shown) gone.restart() }
                RectangularShadow { anchors.fill: parent; z: -1; radius: parent.radius; blur: 28; offset.y: Mat.on ? 14 : 6; color: Mat.on ? Mat.cast : Qt.rgba(0, 0, 0, 0.38) }
                Column {
                    id: col
                    x: 14; y: 14
                    width: 332
                    spacing: 14
                    Rectangle {
                        id: pic
                        width: parent.width; height: 180
                        radius: 24
                        color: Col.top
                        activeFocusOnTab: true
                        Accessible.role: Accessible.Button
                        Accessible.name: Tr.t("Abrir")
                        Keys.onReturnPressed: s.open()
                        Image {
                            id: img
                            anchors.fill: parent
                            anchors.margins: small ? 14 : 0
                            // las capturas pequeñas o muy alargadas se ven enteras; las demás llenan el hueco
                            readonly property bool small: implicitWidth / Math.max(1, implicitHeight) > 2.6 || implicitWidth / Math.max(1, implicitHeight) < 1.2 || implicitWidth < 330
                            source: s.url(s.thumb)
                            sourceSize.width: 720
                            cache: false
                            asynchronous: true
                            fillMode: small ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                            visible: false
                            layer.enabled: true
                        }
                        Rectangle { id: mask; anchors.fill: img; radius: img.small ? 8 : 24; visible: false; layer.enabled: true }
                        MultiEffect { anchors.fill: img; source: img; maskEnabled: true; maskSource: mask; maskThresholdMin: 0.5; maskSpreadAtMin: 1; visible: img.status === Image.Ready }
                        Ic { anchors.centerIn: parent; visible: s.video; name: "play_circle"; size: 64; color: Col.pi }
                        Rectangle { anchors.fill: parent; radius: 24; color: Col.on; opacity: press.containsMouse ? 0.1 : 0; Behavior on opacity { AFade {} } }
                        Rectangle { anchors.fill: parent; radius: 24; color: "transparent"; border.width: 3; border.color: Col.t; visible: pic.activeFocus }
                        // arrastrarla la lleva a otra app
                        Item { id: ghost; Drag.active: press.drag.active; Drag.dragType: Drag.Automatic; Drag.supportedActions: Qt.CopyAction; Drag.mimeData: ({ "text/uri-list": s.url(s.file) + "\r\n" }) }
                        MouseArea { id: press; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; drag.target: ghost; onClicked: s.open() }
                    }
                    Item {
                        width: parent.width; height: 40
                        Tx { x: 4; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 132; w: 700; text: done.running ? Tr.t("Copiado") : s.video ? Tr.t("Grabación guardada") : Tr.t("Captura copiada") }
                        Row {
                            anchors.right: parent.right
                            IcBtn { icon: done.running ? "check" : "content_copy"; tip: Tr.t("Copiar"); onClicked: s.copy() }
                            IcBtn { icon: "delete"; tip: Tr.t("Borrar"); onClicked: s.trash() }
                            IcBtn { icon: "close"; tip: Tr.t("Cerrar"); onClicked: s.hide() }
                        }
                    }
                    Seg {
                        width: parent.width
                        fill: true
                        value: s.video ? "open" : "edit"
                        options: s.video ? [{ v: "open", t: Tr.t("Abrir"), i: "play_arrow" }, { v: "folder", t: Tr.t("Carpeta"), i: "folder_open" }]
                                         : [{ v: "edit", t: Tr.t("Editar"), i: "draw" }, { v: "text", t: Tr.t("Texto"), i: "text_fields" }, { v: "folder", t: Tr.t("Carpeta"), i: "folder_open" }]
                        onPick: v => { if (v === "edit") { s.edit(s.file); s.hide(); } else if (v === "text") { Env.run("ocr", s.file); s.hide(); } else if (v === "open") s.open(); else s.folder(); }
                    }
                }
            }
        }
    }
}
