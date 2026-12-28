import QtQuick
import qs.core
import qs.services
import qs.ui

Page {
    SpotCard {
        title: Tr.t("Dónde se abre")
        value: Cfg.d.launcher.pos
        note: Tr.t("Toca un punto de la pantalla y pruébalo.")
        onPick: v => Cfg.set("launcher.pos", v)
        Btn { kind: "filled"; text: Tr.t("Abrir el lanzador"); onClicked: Ui.show("launcher", Hypr.screen) }
    }
    LGroup {
        width: parent.width
        OptSeg { key: "launcher.icons"; title: Tr.t("Iconos de las apps"); options: [{ v: "tint", t: Tr.t("A juego") }, { v: "original", t: Tr.t("Originales") }, { v: "letters", t: Tr.t("Iniciales") }] }
        OptSw { key: "launcher.recent"; title: Tr.t("Primero lo que más usas") }
    }
    Head { text: Tr.t("Al empezar a escribir") }
    LGroup {
        width: parent.width
        Repeater {
            model: [["=", Tr.t("Hacer una cuenta")], [">", Tr.t("Ejecutar un comando")], ["/", Tr.t("Portapapeles")], ["!", Tr.t("Emoji")], ["#", Tr.t("Color")], ["@", Tr.t("Música")]]
            Opt { required property var modelData; title: modelData[1]; KeyCap { text: modelData[0] } }
        }
    }
}
