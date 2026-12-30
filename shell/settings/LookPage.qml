import QtQuick
import Quickshell.Widgets
import qs.core
import qs.services
import qs.ui

Page {
    id: pg
    readonly property var palettes: [
        ["auto", Tr.t("Automática"), ""], ["violet", Tr.t("Violeta"), "#7f56d9"], ["wine", Tr.t("Vino"), "#a83e5c"], ["denim", Tr.t("Vaquero"), "#3f6bc4"], ["slate", Tr.t("Pizarra"), "#566f8c"], ["moss", Tr.t("Musgo"), "#5f8a3c"],
        ["sand", Tr.t("Arena"), "#b89650"], ["mint", Tr.t("Menta"), "#2fae82"], ["peach", Tr.t("Melocotón"), "#e08a56"], ["sky", Tr.t("Cielo"), "#2f9fd0"], ["plum", Tr.t("Ciruela"), "#a64fb5"], ["lemon", Tr.t("Limón"), "#bfa92a"],
        ["ocean", Tr.t("Océano"), "#1f8a96"], ["rust", Tr.t("Óxido"), "#b2542a"], ["ash", Tr.t("Ceniza"), "#8b8d92"], ["forest", Tr.t("Bosque"), "#2f8f55"], ["dusk", Tr.t("Crepúsculo"), "#6a63c4"], ["amber", Tr.t("Ámbar"), "#d6962a"],
        ["coral", Tr.t("Coral"), "#e0614f"], ["teal", Tr.t("Turquesa"), "#24a69a"]
    ]
    readonly property var apps: [["kitty", "kitty"], ["alacritty", "Alacritty"], ["foot", "foot"], ["tmux", "tmux"], ["btop", "btop"], ["cava", "cava"], ["spotify-player", "spotify-player"], ["vesktop", "Vesktop"], ["zen", "Zen Browser"], ["gtk", Tr.t("Apps de GTK")], ["qt", Tr.t("Apps de Qt")]]

    ClippingRectangle {
        width: parent.width; height: 180
        radius: Mat.on ? 20 : 28
        color: Col.high
        Image { anchors.fill: parent; source: Act.image ? "file://" + Act.image : ""; sourceSize.width: 1400; fillMode: Image.PreserveAspectCrop; asynchronous: true }
        Tx { visible: !Act.image; anchors.centerIn: parent; text: Tr.t("Sin fondo elegido"); color: Col.soft }
        Rectangle { visible: Act.painting; anchors { right: parent.right; top: parent.top; margins: 14 } width: 52; height: 52; radius: 26; color: Col.mid; Load { anchors.centerIn: parent; width: 34; height: 34 } }
    }
    Row {
        width: parent.width; spacing: 4
        Repeater {
            model: [Col.p, Col.pc, Col.s, Col.sc, Col.t, Col.tc, Col.top]
            Rectangle {
                required property color modelData
                required property int index
                width: (parent.width - 24) / 7; height: 36
                color: modelData
                radius: 8
                topLeftRadius: index ? 8 : 18; bottomLeftRadius: topLeftRadius
                topRightRadius: index < 6 ? 8 : 18; bottomRightRadius: topRightRadius
            }
        }
    }
    Note { visible: Act.error !== ""; bad: true; icon: "error"; text: Act.error }
    LGroup {
        width: parent.width
        Opt { title: Tr.t("Fondo de pantalla"); sub: Act.source.split("/").pop(); Btn { text: Tr.t("Cambiar"); icon: "wallpaper"; onClicked: Ui.show("wall", Hypr.screen) } }
        OptSw { key: "light"; title: Tr.t("Modo claro"); sub: Tr.t("Barra, ventanas y apps compatibles"); onFlipped: Act.theme() }
        OptSeg { key: "scheme"; title: Tr.t("Estilo de color"); sub: Tr.t("Cómo salen los colores del fondo"); options: [{ v: "expressive", t: Tr.t("Expresiva") }, { v: "tonal", t: Tr.t("Suave") }]; onPicked: Act.theme() }
        OptSeg { key: "tone"; title: Tr.t("Imagen"); sub: Tr.t("Teñida con la paleta o tal como es"); options: [{ v: "duo", t: Tr.t("Dos tonos") }, { v: "original", t: Tr.t("Original") }]; onPicked: Act.theme() }
        OptSeg { key: "wall_fx"; title: Tr.t("Transición"); sub: Tr.t("Cómo entra un fondo nuevo"); options: [{ v: "mosaic", t: Tr.t("Mosaico") }, { v: "fade", t: Tr.t("Fundido") }, { v: "none", t: Tr.t("Ninguna") }] }
        OptSeg { key: "wall_intro"; title: Tr.t("Entrada animada"); sub: Tr.t("Los fondos que traen un vídeo que acaba en ellos"); options: [{ v: "all", t: Tr.t("Siempre") }, { v: "start", t: Tr.t("Al entrar") }, { v: "pick", t: Tr.t("Al elegirlo") }, { v: "off", t: Tr.t("Nunca") }] }
    }
    Head { text: Tr.t("Fondos con IA") }
    LGroup {
        width: parent.width
        Opt {
            id: ai
            title: Tr.t("Programa de IA")
            sub: Tr.t("Una orden que lee la petición por la entrada y escribe la respuesta. Lo que describas se le envía")
            Field { width: ai.roomy ? 280 : ai.inner; implicitHeight: 44; hint: Tr.t("Sin programa"); text: Cfg.d.wall_ai; input.onEditingFinished: if (text.trim() !== Cfg.d.wall_ai) Cfg.set("wall_ai", text.trim()) }
        }
    }
    Head { text: Tr.t("Paleta") }
    Flow {
        width: parent.width; spacing: 6
        Repeater {
            model: pg.palettes
            Chip { required property var modelData; text: modelData[1]; dot: modelData[2] || Col.p; on: Cfg.d.palette === modelData[0]; onClicked: { Cfg.set("palette", modelData[0]); Act.theme(); } }
        }
    }
    Head { text: Tr.t("Tus apps") }
    LGroup {
        width: parent.width
        OptSw { key: "apps_theme"; title: Tr.t("Colorear también las apps"); sub: Tr.t("Al apagarlo dejan de cambiar; se quedan con los últimos colores"); onFlipped: v => { if (v) Act.theme(); } }
    }
    Flow {
        visible: Cfg.d.apps_theme
        width: parent.width; spacing: 6
        Repeater {
            model: pg.apps
            Chip {
                required property var modelData
                text: modelData[1]
                on: !Cfg.d.apps_off.includes(modelData[0])
                icon: on ? "check" : ""
                onClicked: { const was = on; Cfg.set("apps_off", was ? [...Cfg.d.apps_off, modelData[0]] : Cfg.d.apps_off.filter(a => a !== modelData[0])); if (!was) Act.theme(); }
            }
        }
    }
    Tx { visible: Cfg.d.apps_theme; width: parent.width; leftPadding: 4; size: 13; color: Col.soft; wrapMode: Text.WordWrap; text: Tr.t("Solo cambian las que tengas instaladas.") }
}
