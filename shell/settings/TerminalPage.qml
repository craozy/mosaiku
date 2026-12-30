import QtQuick
import qs.core
import qs.ui

// la terminal: el prompt de zsh, con su miniatura, y lo básico de kitty. Lo que no se ha tocado enseña lo que usa kitty ahora
Page {
    id: pg
    property var j: ({})
    Ask { args: ["terminal", "show"]; onGot: j => pg.j = j }
    Connections { target: Col; function onRevChanged() { fresh.restart(); } }
    Timer { id: fresh; interval: 500; onTriggered: { again.args = []; again.args = ["terminal", "show"]; } }
    Ask { id: again; onGot: j => pg.j = j }

    readonly property var t: Cfg.d.term
    readonly property var now: j.now ?? ({})
    readonly property var pal: j.palette ?? []
    readonly property color bg: j.bg ?? Col.low
    readonly property color fg: j.fg ?? Col.on
    readonly property string font: t.font || now.font || "monospace"
    readonly property real size: t.size || now.size || 11
    readonly property int pad: t.pad >= 0 ? t.pad : now.pad ?? 0
    readonly property int opacity_: t.opacity || now.opacity || 100
    readonly property string cursor: t.cursor || now.cursor || "block"
    readonly property bool trail: t.trail >= 0 ? t.trail > 0 : !!now.trail
    readonly property bool zsh: j.zsh !== false && !j.p10k
    readonly property bool kitty: j.kitty !== false
    function put(k, v) { Cfg.set("term." + k, v); Act.later("terminal", "apply"); }

    readonly property var kinds: [
        { v: "ruta", t: Tr.t("Ruta"), s: Tr.t("La carpeta, la rama y la hora") },
        { v: "minimo", t: Tr.t("Mínimo"), s: Tr.t("Solo lo justo") },
        { v: "lineas", t: Tr.t("Dos líneas"), s: Tr.t("Escribes siempre desde el borde") },
        { v: "bloques", t: Tr.t("Bloques"), s: Tr.t("Unidos por flechas") },
        { v: "capsulas", t: Tr.t("Cápsulas"), s: Tr.t("Redondeadas, y en rojo si algo falla") }]

    Note { visible: !pg.zsh; text: pg.j.p10k ? Tr.t("Usas Powerlevel10k: su prompt manda sobre estos.") : Tr.t("Los prompts son para zsh con Mosaiku. Actívalo con «%1».", "mosaiku update --apps zsh") }

    // ---- cómo queda, con la fuente y los márgenes elegidos
    Rectangle {
        width: parent.width
        height: Math.max(110, Math.min(280, demo.height + pg.pad * 2))
        radius: 24
        color: Col.sc
        clip: true
        Rectangle {
            anchors.fill: parent
            radius: 24
            color: Qt.alpha(pg.bg, pg.opacity_ / 100)
            clip: true
            Column {
                id: demo
                x: pg.pad; y: pg.pad
                readonly property real px: pg.size * 96 / 72
                spacing: Math.round(px * 0.2)
                Row {
                    Component { id: none; Item {} }
                    PromptLine { kind: pg.t.prompt; pal: pg.pal; fg: pg.fg; family: pg.font; px: demo.px; cmd: "ls" }
                }
                Text { font.family: pg.font; font.pixelSize: demo.px; color: pg.fg; textFormat: Text.PlainText; text: "README.md  config  shell  0O 1lI {} => !=" }
                PromptLine {
                    kind: pg.t.prompt; pal: pg.pal; fg: pg.fg; family: pg.font; px: demo.px
                    tail: Component {
                        Item {
                            width: demo.px * 0.6
                            Rectangle {
                                readonly property bool block: pg.cursor === "block"
                                width: pg.cursor === "beam" ? 2 : parent.width; height: pg.cursor === "underline" ? 2 : demo.px * 1.2
                                y: pg.cursor === "underline" ? demo.px * 1.25 : (parent.height - height) / 2
                                color: pg.j.cur ?? Col.p
                                SequentialAnimation on opacity { running: !Mo.off; loops: Animation.Infinite; PauseAnimation { duration: 600 } NumberAnimation { to: 0; duration: 80 } PauseAnimation { duration: 450 } NumberAnimation { to: 1; duration: 80 } }
                            }
                        }
                    }
                }
            }
        }
    }

    Head { text: Tr.t("Prompt") }
    Flow {
        id: grid
        width: parent.width
        spacing: 8
        readonly property int columns: width > 560 ? 2 : 1
        opacity: pg.zsh ? 1 : 0.5
        layer.enabled: Mat.on && !pg.zsh
        enabled: pg.zsh
        Repeater {
            model: pg.kinds
            Rectangle {
                id: card
                required property var modelData
                required property int index
                readonly property bool on: pg.t.prompt === modelData.v
                // el último, si se queda solo, ocupa toda la fila
                width: grid.columns === 2 && index === pg.kinds.length - 1 && index % 2 === 0 ? grid.width : Math.floor((grid.width - grid.spacing * (grid.columns - 1)) / grid.columns)
                height: 132
                radius: Mat.on ? 18 : on ? 32 : 20
                Relief { line: card.on ? 3 : 0 }
                color: on || Mat.on ? Col.sc : Col.high
                Behavior on radius { AFast {} }
                Behavior on color { ATint {} }
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData.t
                Accessible.checked: on
                Keys.onReturnPressed: pg.put("prompt", modelData.v)
                Keys.onSpacePressed: pg.put("prompt", modelData.v)
                Rectangle { anchors.fill: parent; radius: parent.radius; color: Col.on; opacity: ar.containsMouse && !card.on ? 0.07 : 0 }
                Rectangle { anchors.fill: parent; radius: parent.radius; color: "transparent"; border.width: 3; border.color: Col.t; visible: card.activeFocus }
                Rectangle {
                    x: 8; y: 8; width: parent.width - 16; height: 72
                    radius: Mat.on ? 11 : card.on ? 24 : 14
                    color: pg.bg
                    clip: true
                    Behavior on radius { AFast {} }
                    PromptLine { x: 16; anchors.verticalCenter: parent.verticalCenter; kind: card.modelData.v; pal: pg.pal; fg: pg.fg; family: pg.font; px: 13; cmd: "git push" }
                }
                Column {
                    anchors { left: parent.left; leftMargin: 18; right: parent.right; rightMargin: card.on ? 46 : 18; bottom: parent.bottom; bottomMargin: 9 }
                    Tx { width: parent.width; text: card.modelData.t; w: 600; color: card.on ? Col.inkSc : Col.on }
                    Tx { width: parent.width; text: card.modelData.s; size: 13; color: card.on ? Col.inkSc : Col.soft }
                }
                Ic { visible: card.on; anchors { right: parent.right; rightMargin: 16; bottom: parent.bottom; bottomMargin: 15 } name: "check"; size: 22; color: Col.inkSc }
                MouseArea { id: ar; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pg.put("prompt", card.modelData.v) }
            }
        }
    }

    // ---- kitty
    component Sl: Opt { id: si; property real value; property string shown; property real step: 0.05; signal done(real v); property alias pos: sli.shown; Slid { id: sli; width: si.roomy ? 300 : si.inner; wheel: false; tip: si.title; value: si.value; valueText: si.shown; step: si.step; onDone: v => si.done(v) } }
    Note { visible: !pg.kitty; text: Tr.t("Lo de abajo es para kitty, que no está instalada.") }
    Head { text: Tr.t("Letra") }
    LGroup {
        width: parent.width
        enabled: pg.kitty
        opacity: enabled ? 1 : 0.5
        Opt {
            title: Tr.t("Fuente de la terminal")
            sub: Tr.t("De ancho fijo, para que todo cuadre")
            Pick { tip: Tr.t("Fuente de la terminal"); fonts: true; value: pg.font; text: pg.font; options: (pg.j.fonts ?? []).map(f => ({ v: f, t: f })); onPick: v => pg.put("font", v) }
        }
        Opt {
            id: size_
            title: Tr.t("Tamaño de la letra")
            IcBtn { icon: "remove"; tip: Tr.t("Más pequeña"); tonal: true; enabled: pg.size > 6; onClicked: pg.put("size", Math.max(6, pg.size - 1)) }
            Tx { width: 52; height: 40; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: pg.size + " pt"; w: 600; font.features: ({ "tnum": 1 }) }
            IcBtn { icon: "add"; tip: Tr.t("Más grande"); tonal: true; enabled: pg.size < 32; onClicked: pg.put("size", Math.min(32, pg.size + 1)) }
        }
        Opt {
            title: Tr.t("Conseguir más fuentes")
            sub: Tr.t("Se instalan desde el lanzador")
            Repeater {
                model: [["JetBrains Mono", "ttf-jetbrains-mono"], ["Fira Code", "ttf-fira-code"], ["Cascadia", "ttf-cascadia-code"]].filter(f => !(pg.j.fonts ?? []).some(x => x.startsWith(f[0])))
                Btn { required property var modelData; implicitHeight: 36; size: 14; pad: 14; text: modelData[0]; onClicked: Env.run("launcher", "+" + modelData[1]) }
            }
        }
    }
    Head { text: Tr.t("Ventana") }
    LGroup {
        width: parent.width
        enabled: pg.kitty
        opacity: enabled ? 1 : 0.5
        Sl { title: Tr.t("Margen"); value: pg.pad / 40; step: 0.05; shown: Math.round(pos * 40) + " px"; onDone: v => pg.put("pad", Math.round(v * 40)) }
        Sl { title: Tr.t("Opacidad"); sub: Tr.t("Se nota en las ventanas que abras desde ahora"); value: (pg.opacity_ - 50) / 50; step: 0.1; shown: Math.round(50 + pos * 50) + " %"; onDone: v => pg.put("opacity", Math.round(50 + v * 50)) }
        Opt { title: Tr.t("Cursor"); Seg { h: 34; value: pg.cursor; onPick: v => pg.put("cursor", v); options: [{ v: "block", t: Tr.t("Bloque") }, { v: "beam", t: Tr.t("Barra fina") }, { v: "underline", t: Tr.t("Subrayado") }] } }
        OptSw { title: Tr.t("Estela del cursor"); sub: Tr.t("Deja un rastro al saltar de un sitio a otro"); on: pg.trail; onFlipped: v => pg.put("trail", v ? 1 : 0) }
    }
    Btn { anchors.right: parent.right; visible: JSON.stringify(Cfg.d.term) !== JSON.stringify(Cfg.base.term); icon: "restart_alt"; text: Tr.t("Restablecer"); onClicked: { Cfg.reset("term"); Act.later("terminal", "apply"); fresh.interval = 1500; fresh.restart(); } }
}
