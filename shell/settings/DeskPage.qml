import QtQuick
import qs.core
import qs.services
import qs.ui

Page {
    id: pg
    Component.onCompleted: Extra.wxWatch++
    Component.onDestruction: Extra.wxWatch--
    readonly property var wx: Extra.weather
    LGroup {
        width: parent.width
        OptSw { key: "desk.on"; title: Tr.t("Widgets en el escritorio") }
        Opt { title: Tr.t("Editar widgets"); sub: Tr.t("Arrastra, añade y quita sobre el escritorio"); Btn { kind: "filled"; text: Tr.t("Editar"); enabled: Cfg.d.desk.on; onClicked: { Ui.settings = false; Ui.edit = true; } } }
        OptSw { key: "desk.snap"; title: Tr.t("Ajustar a la cuadrícula") }
        Opt { title: Tr.t("Colocación de fábrica"); sub: Tr.t("Los widgets de serie, en su sitio"); Btn { text: Tr.t("Restablecer"); onClicked: Cfg.reset("desk.widgets") } }
    }
    Head { text: Tr.t("El tiempo") }
    LGroup {
        width: parent.width
        Opt {
            id: city
            title: Tr.t("Ciudad")
            sub: !Cfg.d.weather.city ? Tr.t("Sin ciudad no se pregunta nada fuera") : pg.wx.error === "unknown" ? Tr.t("No se encuentra esa ciudad") : pg.wx.error === "net" ? Tr.t("Sin conexión con open-meteo.com") : pg.wx.error ? Tr.t("Preguntando a open-meteo.com…") : Tr.t("%1: %2°, %3", pg.wx.place, pg.wx.temp, Extra.skyText(pg.wx.code).toLowerCase())
            Field {
                id: fd
                implicitHeight: 44
                width: city.roomy ? 280 : city.inner
                hint: Tr.t("Escribe tu ciudad")
                text: Cfg.d.weather.city
                function save() { const c = text.trim(); if (c !== Cfg.d.weather.city) { Extra.weather = { error: "wait" }; Cfg.set("weather.city", c); } }
                onAccepted: save()
                IcBtn { size: 34; icon: fd.text.trim() !== Cfg.d.weather.city ? "check" : "close"; visible: fd.text !== ""; tip: icon === "check" ? Tr.t("Guardar") : Tr.t("Quitar"); on: icon === "check"; onClicked: { if (icon === "close") fd.text = ""; fd.save(); } }
            }
        }
    }
}
