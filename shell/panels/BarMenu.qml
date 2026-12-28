import QtQuick
import qs.core
import qs.ui

// clic derecho en la barra
Layer {
    name: "barmenu"
    place: "at"
    color: Col.mid
    pad: 12
    content: Component {
        PopBody {
            wide: 328
            title: Tr.t("Barra")
            Seg { width: parent.width; fill: true; options: [{ v: "top", t: Tr.t("Arriba") }, { v: "bottom", t: Tr.t("Abajo") }]; value: Cfg.d.bar.pos; onPick: v => Cfg.set("bar.pos", v) }
            Seg { width: parent.width; fill: true; h: 34; options: [{ v: "groups", t: Tr.t("Grupos") }, { v: "zones", t: Tr.t("Zonas") }, { v: "whole", t: Tr.t("Entera") }, { v: "notch", t: Tr.t("Notch") }]; value: Cfg.d.bar.shape; onPick: v => Cfg.set("bar.shape", v) }
            LGroup {
                width: parent.width
                LItem { press: true; title: Tr.t("Segundos"); onClicked: Cfg.set("bar.seconds", !Cfg.d.bar.seconds); Sw { on: Cfg.d.bar.seconds; tip: Tr.t("Segundos"); activeFocusOnTab: false; onToggled: Cfg.set("bar.seconds", !on) } }
                LItem { press: true; title: Tr.t("Mostrar dock"); onClicked: Cfg.set("dock.on", !Cfg.d.dock.on); Sw { on: Cfg.d.dock.on; tip: Tr.t("Mostrar dock"); activeFocusOnTab: false; onToggled: Cfg.set("dock.on", !on) } }
            }
            Row {
                spacing: 8
                Btn { text: Tr.t("Editar piezas"); onClicked: Ui.goSettings("bar") }
                Btn { text: Tr.t("Fondo"); onClicked: Ui.show("wall", Ui.screen) }
            }
        }
    }
}
