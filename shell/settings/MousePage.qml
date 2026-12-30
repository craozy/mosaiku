import QtQuick
import Quickshell.Io
import qs.core
import qs.ui

// el puntero (estilo, color y tamaño) y cómo se comporta el ratón. Los estilos se bajan de la web de sus autores al elegirlos
Page {
    id: pg
    property var now: ({})
    Ask { args: ["input"]; onGot: j => pg.now = j }
    function cur(k, dflt) { return Cfg.d.input[k] ?? now[k] ?? dflt; }
    function put(o) { Cfg.set("input", Object.assign({}, Cfg.d.input, o)); Act.hypr(); }
    function signed(n) { return (n > 0 ? "+" : n < 0 ? "−" : "") + Math.abs(n); }

    // ---- los punteros
    property var fams: []               // [{ id, name, repo, license, colors: [{ theme, es, en, dot }] }]; los ya instalados de fuera, sin repo
    property var pics: ({})             // tema -> las tres muestras; [] si no se pudieron sacar
    property string used: ""            // suelto a propósito: los ajustes cambian antes de que termine de ponerse
    Component.onCompleted: used = Cfg.d.cursor.theme
    property var chosen: ({})           // familia -> color que enseña su tarjeta
    property string busy: ""
    property string error: ""
    readonly property var fam: fams.find(f => f.colors.some(c => c.theme === used)) ?? null
    // el que sigue al tema cambia con él: al cambiar los colores se piden otra vez sus muestras
    Connections { target: Col; function onRevChanged() { fresh.restart(); } }
    Timer { id: fresh; interval: 700; onTriggered: if (pg.used.startsWith("auto:")) one.exec([Env.bin, "cursors", "show", pg.used]) }
    function shown(f) { return chosen[f.id] ?? (f.colors.find(c => c.theme === used) ?? f.colors.find(c => !c.theme.startsWith("auto:"))).theme; }
    function take(theme) {
        if (busy || theme === used) return;
        busy = theme; error = "";
        setter.exec([Env.bin, "cursors", "put", theme, String(Cfg.d.cursor.size)]);
    }
    Process {
        running: true
        command: [Env.bin, "cursors", "show"]
        stdout: SplitParser { onRead: l => pg.heard(l) }
    }
    Process { id: one; stdout: SplitParser { onRead: l => pg.heard(l) } }
    function heard(l) {
        let j;
        try { j = JSON.parse(l); } catch (e) { return; }
        if (j.families) {
            if (!used) used = j.now;
            fams = [...j.more.map(t => ({ id: t, name: t, repo: "", license: "", colors: [{ theme: t, es: "", en: "", dot: [] }] })), ...j.families];
        } else if (j.theme) pics = Object.assign({}, pics, { [j.theme]: j.pics });
    }
    Process {
        id: setter
        stdout: StdioCollector {
            onStreamFinished: {
                let j = {};
                try { j = JSON.parse(text); } catch (e) {}
                if (j.ok) {
                    // la tarjeta que se deja sigue enseñando el color que tenía
                    if (pg.fam) pg.chosen = Object.assign({}, pg.chosen, { [pg.fam.id]: pg.used });
                    pg.used = j.ok;
                    if (pg.fam) pg.chosen = Object.assign({}, pg.chosen, { [pg.fam.id]: j.ok });
                    pg.sample(j.ok);
                }
                else pg.error = j.error ?? Tr.t("No se pudo cambiar el puntero");
                pg.busy = "";
            }
        }
    }
    function sample(theme) { if (!pics[theme]?.length) one.exec([Env.bin, "cursors", "show", theme]); }

    Note { visible: !Act.ours; text: Tr.t("Hyprland usa tu propia configuración: esto se guarda, pero no se aplica hasta que uses la de Mosaiku.") }
    Head { text: Tr.t("Estilo del puntero") }
    Note { visible: pg.error !== ""; bad: true; icon: "error"; text: pg.error }
    Grid {
        id: grid
        width: parent.width
        spacing: 8
        columns: Math.max(2, Math.floor(width / 190))
        Repeater {
            model: pg.fams
            Rectangle {
                id: card
                required property var modelData
                readonly property string theme: pg.shown(modelData)
                readonly property bool on: pg.fam?.id === modelData.id
                readonly property var pic: pg.pics[theme] ?? null
                width: (grid.width - grid.spacing * (grid.columns - 1)) / grid.columns
                height: 116
                radius: Mat.on ? 18 : on ? 32 : 20
                Relief { line: card.on ? 3 : 0 }
                color: on || Mat.on ? Col.sc : Col.high
                Behavior on radius { AFast {} }
                Behavior on color { ATint {} }
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData.name
                Accessible.checked: on
                Keys.onReturnPressed: pg.take(theme)
                Keys.onSpacePressed: pg.take(theme)
                Rectangle { anchors.fill: parent; radius: parent.radius; color: Col.on; opacity: ar.containsMouse && !card.on ? 0.07 : 0 }
                Rectangle { anchors.fill: parent; radius: parent.radius; color: "transparent"; border.width: 3; border.color: Col.t; visible: card.activeFocus }
                // un gris medio: ahí se ven igual los claros y los oscuros
                Rectangle {
                    x: 8; y: 8; width: parent.width - 16; height: 66
                    radius: Mat.on ? 11 : card.on ? 24 : 14
                    color: Col.light ? "#a9a6a8" : "#7d797c"
                    Behavior on radius { AFast {} }
                    Row {
                        anchors.centerIn: parent
                        spacing: 14
                        opacity: card.pic?.length && pg.busy !== card.theme ? 1 : 0
                        Behavior on opacity { AFade {} }
                        Repeater { model: card.pic ?? []; Image { required property string modelData; width: 40; height: 40; source: "file://" + modelData; sourceSize: Qt.size(96, 96); fillMode: Image.PreserveAspectFit; asynchronous: true } }
                    }
                    Load { anchors.centerIn: parent; implicitWidth: 30; implicitHeight: 30; visible: !card.pic || pg.busy === card.theme; color: "white" }
                    Ic { anchors.centerIn: parent; visible: card.pic?.length === 0 && pg.busy !== card.theme; name: "cloud_off"; size: 26; color: "white" }
                }
                Tx { x: 16; y: 82; width: parent.width - 32 - (card.on ? 24 : 0); text: card.modelData.name; w: 600; color: card.on ? Col.inkSc : Col.on }
                Ic { visible: card.on; anchors { right: parent.right; rightMargin: 14 } y: 81; name: "check"; size: 20; color: Col.inkSc }
                MouseArea { id: ar; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pg.take(card.theme) }
            }
        }
    }
    LGroup {
        width: parent.width
        Opt {
            visible: (pg.fam?.colors.length ?? 0) > 1
            title: Tr.t("Color")
            sub: pg.fam?.colors.find(c => c.theme === pg.used)?.[Tr.lang] ?? ""
            Row {
                spacing: 8
                Repeater {
                    model: pg.fam?.colors ?? []
                    Rectangle {
                        id: dot
                        required property var modelData
                        readonly property bool on: modelData.theme === pg.used
                        readonly property bool auto_: modelData.theme.startsWith("auto:")
                        width: 36; height: 36
                        radius: on ? 12 : 18
                        color: auto_ ? Col.bg : modelData.dot[0] ?? "transparent"
                        border.width: 5; border.color: auto_ ? Col.p : modelData.dot[1] ?? "transparent"
                        Behavior on radius { AFast {} }
                        activeFocusOnTab: true
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: modelData[Tr.lang]
                        Accessible.checked: on
                        Keys.onReturnPressed: go()
                        Keys.onSpacePressed: go()
                        function go() { pg.chosen = Object.assign({}, pg.chosen, { [pg.fam.id]: modelData.theme }); pg.take(modelData.theme); }
                        Rectangle { anchors.fill: parent; anchors.margins: -4; radius: parent.radius + 4; color: "transparent"; border.width: 3; border.color: dot.activeFocus ? Col.t : Col.p; visible: dot.on || dot.activeFocus }
                        Ic { visible: dot.auto_; anchors.centerIn: parent; name: "palette"; size: 16; color: Col.pi }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: dot.go() }
                    }
                }
            }
        }
        OptSeg { key: ""; title: Tr.t("Tamaño del puntero"); value: Cfg.d.cursor.size; options: [{ v: 20, t: Tr.t("Pequeño") }, { v: 24, t: Tr.t("Normal") }, { v: 32, t: Tr.t("Grande") }, { v: 48, t: Tr.t("Enorme") }]; onPicked: v => { Cfg.set("cursor.size", v); pg.error = ""; sized.restart(); } }
        Opt { visible: !!pg.fam?.repo; title: Tr.t("De %1", pg.fam?.repo ?? ""); sub: Tr.t("Licencia %1. Se descarga de su página", pg.fam?.license ?? "") ; Btn { text: Tr.t("Ver"); icon: "open_in_new"; onClicked: Qt.openUrlExternally("https://github.com/" + pg.fam.repo) } }
    }
    Timer { id: sized; interval: 500; onTriggered: if (pg.used && !pg.busy) { pg.busy = pg.used; setter.exec([Env.bin, "cursors", "put", pg.used, String(Cfg.d.cursor.size)]); } }

    // ---- cómo se comporta
    component SwI: OptSw { property string k; property bool dflt: false; on: pg.cur(k, dflt); onFlipped: v => pg.put({ [k]: v }) }
    component SlI: Opt { id: si; property real value; property string shown; property real step: 0.05; signal done(real v); property alias pos: sli.shown; Slid { id: sli; width: si.roomy ? 300 : si.inner; wheel: false; tip: si.title; value: si.value; valueText: si.shown; step: si.step; onDone: v => si.done(v) } }
    Head { text: Tr.t("Movimiento") }
    LGroup {
        width: parent.width
        SlI { title: Tr.t("Velocidad del puntero"); value: (pg.cur("sensitivity", 0) + 1) / 2; step: 0.025; shown: pg.signed(Math.round(pos * 40 - 20) * 5); onDone: v => pg.put({ sensitivity: Math.round(v * 40 - 20) / 20 }) }
        Opt { title: Tr.t("Aceleración"); sub: Tr.t("Más rápido cuanto más rápido lo mueves"); Seg { h: 34; options: [{ v: "flat", t: Tr.t("Sin ella") }, { v: "adaptive", t: Tr.t("Con ella") }]; value: pg.cur("accel", "") || "adaptive"; onPick: v => pg.put({ accel: v }) } }
        OptSw { title: Tr.t("Activar la ventana al pasar por encima"); sub: Tr.t("Sin esto, hay que hacer clic en ella"); on: pg.cur("follow", 1) === 1; onFlipped: v => pg.put({ follow: v ? 1 : 2 }) }
    }
    Head { text: Tr.t("Rueda y botones") }
    LGroup {
        width: parent.width
        SlI { title: Tr.t("Velocidad de la rueda"); value: (pg.cur("scroll", 1) - 0.25) / 2.75; step: 0.25 / 2.75; shown: "×" + Number(Math.round((0.25 + pos * 2.75) * 4) / 4).toLocaleString(Tr.loc, "f", 2); onDone: v => pg.put({ scroll: Math.round((0.25 + v * 2.75) * 4) / 4 }) }
        SwI { k: "natural"; title: Tr.t("Desplazamiento natural"); sub: Tr.t("La página sigue a la rueda, como en el móvil") }
        SwI { k: "left"; title: Tr.t("Para zurdos"); sub: Tr.t("Cambia el botón izquierdo por el derecho") }
        OptSw { key: "cursor.paste"; title: Tr.t("Pegar con el botón central"); sub: Tr.t("Pega lo último que seleccionaste"); onFlipped: Act.hypr() }
    }
    Head { text: Tr.t("Esconder el puntero") }
    LGroup {
        width: parent.width
        OptSw { key: "cursor.typing"; title: Tr.t("Mientras escribes"); sub: Tr.t("Vuelve al mover el ratón"); onFlipped: Act.hypr() }
        OptSeg { key: "cursor.idle"; title: Tr.t("Al dejarlo quieto"); options: [{ v: 0, t: Tr.t("Nunca") }, { v: 3, t: "3 s" }, { v: 10, t: "10 s" }, { v: 30, t: "30 s" }]; onPicked: Act.hypr() }
    }
}
