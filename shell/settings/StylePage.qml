import QtQuick
import qs.core
import qs.ui

Page {
    LGroup {
        width: parent.width
        OptSeg { key: "material"; title: Tr.t("Material"); sub: Tr.t("Plano, en relieve (piezas con grosor que se hunden) o brutal (contorno negro y colores planos)"); options: [{ v: "flat", t: Tr.t("Plano") }, { v: "relief", t: Tr.t("Relieve") }, { v: "brutal", t: Tr.t("Brutal") }]; onPicked: Act.theme() }
    }
    LGroup {
        width: parent.width
        OptSeg { key: "lang"; title: Tr.t("Idioma"); options: [{ v: "auto", t: Tr.t("Del sistema") }, { v: "es", t: "Español" }, { v: "en", t: "English" }]; onPicked: Act.hypr() }
        OptSeg { key: "motion"; title: Tr.t("Animaciones"); sub: Tr.t("Suave no rebota"); options: [{ v: "full", t: Tr.t("Completas") }, { v: "soft", t: Tr.t("Suaves") }, { v: "none", t: Tr.t("Ninguna") }]; onPicked: Act.hypr() }
    }
    LGroup {
        width: parent.width
        OptSeg { key: "round"; title: Tr.t("Esquinas de las ventanas"); sub: Tr.t("La barra sigue la misma curva"); options: [{ v: 0, t: Tr.t("Rectas") }, { v: 12, t: Tr.t("Medias") }, { v: 24, t: Tr.t("Grandes") }, { v: 36, t: Tr.t("Máximas") }]; onPicked: Act.hypr() }
        OptSeg { key: "gap"; title: Tr.t("Separación entre ventanas"); options: [{ v: 0, t: Tr.t("Nada") }, { v: 6, t: Tr.t("Poca") }, { v: 12, t: Tr.t("Normal") }, { v: 20, t: Tr.t("Mucha") }]; onPicked: Act.hypr() }
    }
    LGroup {
        width: parent.width
        Opt {
            title: Tr.t("Fuente")
            sub: Tr.t("La de toda la interfaz; la terminal conserva la suya")
            Pick { tip: Tr.t("Fuente"); fonts: true; value: Cfg.d.font; options: [{ v: "", t: Tr.t("La del material") }, ...Qt.fontFamilies().filter(f => f && !/^\.|symbol|icon|icomoon|awesome|emoji/i.test(f)).map(f => ({ v: f, t: f }))]; onPick: v => Cfg.set("font", v) }
        }
        OptSeg { key: "icon_fill"; title: Tr.t("Iconos"); sub: "Material Symbols"; options: [{ v: true, t: Tr.t("Llenos") }, { v: false, t: Tr.t("Línea") }] }
    }
}
