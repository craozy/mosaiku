import QtQuick
import qs.core
import qs.ui

Page {
    id: pg
    Seg {
        id: tabs
        h: 44
        options: [{ v: "order", t: Tr.t("Orden"), i: pg.tight ? "" : "drag_indicator" }, { v: "mods", t: Tr.t("Módulos"), i: pg.tight ? "" : "widgets" }, { v: "shape", t: Tr.t("Posición y forma"), i: pg.tight ? "" : "toolbar" }]
        value: Ui.barTab
        onPick: v => { Ui.barTab = v; pg.contentY = 0; }
    }
    Tx { visible: Ui.barTab === "order"; width: parent.width; wrapMode: Text.WordWrap; color: Col.soft; text: Tr.t("Arrastra un módulo sobre otro para juntarlos en un mismo grupo, o a un hueco para dejarlo solo. La barra cambia al soltar. Con el teclado: flechas para mover y Supr para quitar.") }
    Loader { width: parent.width; active: Ui.barTab === "order"; visible: active; sourceComponent: BarOrder { page: pg } }
    Loader { id: md; width: parent.width; active: Ui.barTab === "mods"; visible: active; sourceComponent: BarDesigns { page: pg } }
    Loader { width: parent.width; active: Ui.barTab === "shape"; visible: active; sourceComponent: BarShape {} }
    Btn { visible: Ui.barTab !== "shape"; anchors.right: parent.right; text: Tr.t("Restablecer"); icon: "restart_alt"; onClicked: Cfg.reset(Ui.barTab === "order" ? "bar.layout" : "bar.mods") }
}
