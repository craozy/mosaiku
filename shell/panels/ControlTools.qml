import QtQuick
import Quickshell
import qs.core
import qs.ui
import qs.services

// capturas y utilidades de pantalla
Grid {
    id: g
    columns: 3; spacing: Mat.on ? 11 : 6
    // la captura espera a que el panel se haya ido
    function run(...cmd) { Ui.close(); Quickshell.execDetached(["sh", "-c", "sleep 0.4; exec \"$@\"", "sh", Env.bin, ...cmd]); }
    readonly property bool rec: Extra.recSince > 0
    Repeater {
        model: [
            ["screenshot_region", Tr.t("Zona"), () => g.run("shot", "area")], ["screenshot_monitor", Tr.t("Pantalla"), () => g.run("shot", "full")],
            g.rec ? ["stop_circle", Tr.t("Parar"), () => g.run("rec")] : ["screen_record", Tr.t("Grabar"), () => Ui.show("capture", Ui.screen)],
            ["draw", Tr.t("Editar"), () => g.run("shot", "edit")], ["colorize", Tr.t("Color"), () => g.run("pick")], ["text_fields", Tr.t("Copiar texto"), () => g.run("ocr")],
            ["qr_code_scanner", Tr.t("Leer QR"), () => g.run("qr")], ["content_paste", Tr.t("Portapapeles"), () => Ui.show("clip", Ui.screen)], ["wallpaper", Tr.t("Fondo"), () => Ui.show("wall", Ui.screen)]
        ]
        Rectangle {
            id: b
            required property var modelData
            required property int index
            readonly property bool hot: index === 2 && g.rec
            readonly property bool main: index % 4 === 0
            readonly property color ink: Mat.on ? (hot ? Mat.inkRed : Col.on) : hot ? Col.inkEc : main ? Col.inkPc : Col.on
            width: (g.width - 2 * g.spacing) / 3; height: 88
            radius: Mat.on ? 16 : area.pressed ? 16 : main ? 44 : 24
            transform: Translate { x: Mat.raw ? y : 0; y: Mat.on && area.pressed ? Mat.key : 0 }
            Relief { down: area.pressed }
            color: Mat.on ? (hot ? Mat.red : Col.sc) : hot ? Col.ec : main ? Col.pc : Col.high
            Behavior on radius { AFast {} }
            Behavior on color { ATint {} }
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: modelData[1]
            Keys.onReturnPressed: modelData[2]()
            Keys.onSpacePressed: modelData[2]()
            Rectangle { anchors.fill: parent; radius: parent.radius; color: b.ink; opacity: area.pressed ? 0.14 : area.containsMouse ? 0.08 : 0; Behavior on opacity { AFade {} } }
            Rectangle { anchors.fill: parent; radius: parent.radius; color: "transparent"; border.width: 3; border.color: Col.t; visible: b.activeFocus }
            Column {
                anchors.centerIn: parent
                spacing: 4
                Ic { anchors.horizontalCenter: parent.horizontalCenter; name: b.modelData[0]; size: 26; color: b.ink }
                Tx { anchors.horizontalCenter: parent.horizontalCenter; text: b.modelData[1]; size: 14; w: 600; color: b.ink; width: Math.min(implicitWidth, b.width - 16) }
            }
            MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.modelData[2]() }
        }
    }
}
