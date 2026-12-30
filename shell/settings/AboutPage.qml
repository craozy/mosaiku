import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.services
import qs.ui

Page {
    id: pg
    property string version: ""
    property string sys: ""
    property bool sure: false
    Process { running: true; command: [Env.bin, "version"]; stdout: StdioCollector { onStreamFinished: pg.version = text.trim() } }
    Process { running: true; command: ["sh", "-c", ". /etc/os-release; echo \"$PRETTY_NAME · Linux $(uname -r | cut -d- -f1)\"; hyprctl version 2>/dev/null | head -1 | cut -d' ' -f1,2"]; stdout: StdioCollector { onStreamFinished: pg.sys = text.trim().split("\n").join(" · ") } }
    Row {
        spacing: 4
        Repeater {
            model: ["m", "o", "s", "a", "i", "k", "u"]
            Rectangle {
                id: l
                required property string modelData
                required property int index
                readonly property real d: Math.min(66, (pg.inner - 24) / 7)
                width: d; height: d
                Relief { h: 5 }
                radius: index % 3 === 1 ? d / 2 : 16
                color: index % 4 === 2 ? Col.p : index % 3 === 1 ? Col.t : Col.pc
                Tx { anchors.centerIn: parent; text: l.modelData; size: l.d * 0.6; w: 800; color: l.index % 4 === 2 ? Col.inkP : l.index % 3 === 1 ? Col.inkT : Col.inkPc }
                transform: Translate { id: tr; y: 0 }
                SequentialAnimation { running: !Mo.off; PropertyAction { target: tr; property: "y"; value: -300 } PauseAnimation { duration: l.index * 60 } NumberAnimation { target: tr; property: "y"; to: 0; duration: 700; easing.type: Easing.OutBounce } }
            }
        }
    }
    LGroup {
        width: parent.width
        Opt {
            title: Tr.t("Versión")
            sub: "Mosaiku " + pg.version + (Extra.fresh ? ". " + Tr.t("Hay una nueva: %1", Extra.fresh) : Extra.freshSaid ? ". " + Extra.freshSaid : "")
            Btn { text: Tr.t("Novedades"); kind: "text"; onClicked: Ui.show("news", Hypr.screen) }
            Btn { visible: !Extra.fresh; text: Extra.asking ? Tr.t("Buscando…") : Tr.t("Comprobar"); icon: "refresh"; enabled: !Extra.asking; onClicked: Extra.askFresh(true) }
            Btn { visible: Extra.fresh !== ""; kind: "filled"; text: Tr.t("Actualizar"); icon: "download"; onClicked: Env.run("term", "upgrade") }
        }
        OptSw { key: "update_check"; title: Tr.t("Avisar de versiones nuevas"); sub: Tr.t("Pregunta a GitHub una vez al día, sin enviar nada de tu equipo"); onFlipped: v => { if (v) Extra.askFresh(true); else Extra.fresh = ""; } }
        Opt { title: Tr.t("Este equipo"); sub: pg.sys }
        Opt { title: Tr.t("Guía de inicio"); Btn { text: Tr.t("Abrir"); onClicked: { Ui.settings = false; Ui.show("guide", Hypr.screen); } } }
        Opt { title: Tr.t("Tus ajustes"); sub: "~/.config/mosaiku/settings.json"; Btn { text: Tr.t("Ver carpeta"); onClicked: Env.launch("xdg-open ~/.config/mosaiku") } }
    }
    Head { text: Tr.t("Llevarte tus ajustes") }
    ShareBox { width: parent.width }
    LGroup {
        width: parent.width
        Opt {
            title: Tr.t("Volver a la configuración anterior")
            sub: pg.sure ? Tr.t("Se abre la terminal y allí te lo vuelve a preguntar antes de tocar nada.") : Tr.t("Deja todo como estaba antes de Mosaiku")
            Btn { visible: pg.sure; kind: "text"; text: Tr.t("Cancelar"); onClicked: pg.sure = false }
            Btn { kind: "danger"; text: pg.sure ? Tr.t("Abrir la terminal") : Tr.t("Restaurar"); onClicked: { if (pg.sure) Env.run("term", "restore"); pg.sure = !pg.sure; } }
        }
    }
}
