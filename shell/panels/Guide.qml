import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.ui
import qs.services
import qs.desk

// la guía de la primera sesión: idioma, fondo, sonidos, barra y dock, apps y teclas. Cada elección se aplica al momento
Layer {
    id: l
    name: "guide"
    cover: true
    // cerrarla de cualquier manera cuenta como vista; las novedades no salen detrás
    onShownChanged: if (!shown && alive) { Cfg.set("guide_done", true); Cfg.set("news_seen", ver.text().trim()); }
    FileView { id: ver; path: Quickshell.shellPath("../VERSION"); blockLoading: true; printErrors: false }
    content: Component {
        FocusScope {
            id: g
            property int page: 0
            readonly property real u: Math.min(1.5, height / 860, width / 1280)     // todo crece o encoge con la pantalla
            readonly property var pages: [hello, wall, sounds, places, apps, keys]
            focus: true
            Component.onCompleted: { Walls.scan(); forceActiveFocus(); }
            function go(d) { if (page + d >= pages.length) return Ui.close(); page = Math.max(0, page + d); }
            Keys.onPressed: e => {
                if ([Qt.Key_Right, Qt.Key_PageDown, Qt.Key_Return, Qt.Key_Enter].includes(e.key)) go(1);
                else if (e.key === Qt.Key_Left || e.key === Qt.Key_PageUp) go(-1);
                else return;
                e.accepted = true;
            }

            // elegir fondo: sus piezas cruzan la guía desde el punto pulsado mientras cambian los colores
            property point at: Qt.point(width / 2, height / 2)
            Connections { target: Wall; function onUrlChanged() { if (Walls.busy || late.running) fresh.source = Wall.url; } }
            Timer { id: late; interval: 1500 }
            Connections { target: Walls; function onBusyChanged() { late.restart(); } }
            Rectangle { anchors.fill: parent; color: Mat.paint("wall", Col.bg) }
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }      // ocupa toda la pantalla: un clic perdido no la cierra
            Image { id: fresh; anchors.fill: parent; visible: false; layer.enabled: tiles.visible; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(width, height); asynchronous: true; onStatusChanged: if (status === Image.Ready && !Mo.off) { tiles.origin = g.at; tiles.opacity = 0.55; tiles.start(); melt.restart(); } }
            Mosaic { id: tiles; anchors.fill: parent; src: fresh; NumberAnimation on opacity { id: melt; running: false; from: 0.55; to: 0; duration: 1300; easing.type: Easing.InQuad } }

            // ---- lo que entra en cada página sube, uno detrás de otro
            component Rise: Item {
                id: r
                property int i: 0
                default property alias stuff: inner.data
                implicitWidth: inner.childrenRect.width; implicitHeight: inner.childrenRect.height
                opacity: 0
                Item { id: inner; width: parent.width; height: parent.height; transform: Translate { id: sl; y: 26 } }
                SequentialAnimation { running: true; PauseAnimation { duration: Mo.off ? 0 : r.i * 60 } ParallelAnimation { AFade { target: r; property: "opacity"; to: 1 } AMed { target: sl; property: "y"; to: 0 } } }
            }
            component Big: Tx { size: 54; w: 800; font.letterSpacing: -1.6; height: 58 }

            Component {
                id: hello
                Item {
                    Column {
                        anchors.centerIn: parent
                        spacing: 26
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 6
                            Accessible.role: Accessible.Heading
                            Accessible.name: "mosaiku"
                            Repeater {
                                model: ["m", "o", "s", "a", "i", "k", "u"]
                                Item {
                                    id: lt
                                    required property string modelData
                                    required property int index
                                    readonly property int look: index % 4 === 2 ? 1 : index % 3 === 1 ? 2 : 0
                                    width: 104; height: 104
                                    Rectangle {
                                        id: tile
                                        y: Mo.off ? 0 : -900
                                        width: 104; height: 104
                                        radius: lt.index % 3 === 1 ? 52 : 26
                                        color: [Col.pc, Col.p, Col.t][lt.look]
                                        Relief { h: 10 }
                                        Tx { anchors.centerIn: parent; anchors.verticalCenterOffset: -4; text: lt.modelData; size: 64; w: 800; color: [Col.inkPc, Col.inkP, Col.inkT][lt.look] }
                                    }
                                    // cae y bota, como una pelota
                                    component Fall: NumberAnimation { target: tile; property: "y"; easing.type: Easing.InQuad }
                                    component Jump: NumberAnimation { target: tile; property: "y"; easing.type: Easing.OutQuad }
                                    SequentialAnimation {
                                        running: !Mo.off
                                        PauseAnimation { duration: 250 + lt.index * 90 }
                                        Fall { from: -900; to: 0; duration: 430 }
                                        Jump { to: -70; duration: 150 }
                                        Fall { to: 0; duration: 150 }
                                        Jump { to: -16; duration: 90 }
                                        Fall { to: 0; duration: 90 }
                                    }
                                }
                            }
                        }
                        Rise { i: 14; anchors.horizontalCenter: parent.horizontalCenter; Tx { text: Tr.t("Unas pocas elecciones y tu escritorio queda listo."); size: 20 } }
                        Rise { i: 16; anchors.horizontalCenter: parent.horizontalCenter; Seg { width: 320; fill: true; value: Tr.lang; onPick: v => Cfg.set("lang", v); options: [{ v: "es", t: "Español" }, { v: "en", t: "English" }] } }
                    }
                }
            }
            Component {
                id: wall
                Item {
                    Column {
                        width: parent.width
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 18
                        Rise { width: parent.width; Big { width: parent.width; text: Tr.t("Elige tu fondo") } }
                        Rise { i: 1; width: parent.width; Tx { width: parent.width; text: Tr.t("De él salen los colores de todo, también los de tus apps."); size: 18; color: Col.soft } }
                        Rise {
                            i: 2
                            width: parent.width; height: 260
                            Row {
                                id: car
                                width: parent.width; height: 260
                                spacing: 8
                                // el puesto y hasta cinco más, variados: primero los de Mosaiku y los clásicos
                                property var few: []
                                property string pick: ""
                                function fill() {
                                    const l = Walls.here, was = Cfg.d.wall || Wall.source, p = l.find(v => v.path === was) ?? l.find(v => Walls.base(v.path) === Walls.base(was));
                                    few = [...(p ? [p] : []), ...[...l.filter(v => v.kind !== "mine"), ...l.filter(v => v.kind === "mine")].filter(v => v !== p)].slice(0, 6);
                                    pick = p?.path ?? "";
                                }
                                Component.onCompleted: fill()
                                Connections { target: Walls; function onHereChanged() { car.fill(); } }
                                readonly property real small: (width - 8 * (few.length - 1)) / Math.max(1, few.length + (pick ? 2.2 : 0))
                                Repeater {
                                    model: car.few
                                    WallCard {
                                        id: cd
                                        required property var modelData
                                        path: modelData.path
                                        name: modelData.name
                                        on: car.pick === modelData.path
                                        wait: on && Walls.busy
                                        width: on ? car.small * 3.2 : car.small; height: 260
                                        Behavior on width { AMed {} }
                                        activeFocusOnTab: true
                                        ring: on || activeFocus
                                        border.color: activeFocus ? Col.t : Col.p
                                        function take(x, y) { g.at = mapToItem(g, x, y); car.pick = modelData.path; Walls.apply(modelData.path, {}); }
                                        Keys.onReturnPressed: take(width / 2, height / 2)
                                        Keys.onSpacePressed: take(width / 2, height / 2)
                                        onPicked: m => take(m.x, m.y)
                                    }
                                }
                            }
                        }
                        Rise {
                            i: 3
                            width: parent.width; height: 40
                            Row {
                                spacing: 8
                                function set(o) { g.at = Qt.point(g.width / 2, g.height * 0.7); Walls.apply(car.pick || Wall.source, o); }
                                Seg { value: Cfg.d.material; onPick: v => { g.at = Qt.point(g.width / 2, g.height * 0.7); Walls.apply("", { material: v }); } options: [{ v: "flat", t: Tr.t("Plano") }, { v: "relief", t: Tr.t("Relieve") }, { v: "brutal", t: Tr.t("Brutal") }] }
                                Seg { value: Cfg.d.scheme; onPick: v => parent.set({ scheme: v }); options: [{ v: "expressive", t: Tr.t("Expresiva") }, { v: "tonal", t: Tr.t("Suave") }] }
                                Seg { value: Cfg.d.light; onPick: v => parent.set({ light: v }); options: [{ v: false, t: Tr.t("Oscuro"), i: "dark_mode" }, { v: true, t: Tr.t("Claro"), i: "light_mode" }] }
                                Tx { height: 40; leftPadding: 8; text: Walls.failed; color: Col.e }
                            }
                        }
                    }
                }
            }
            Component {
                id: sounds
                Item {
                    Column {
                        width: parent.width
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 18
                        Rise { width: parent.width; Big { width: parent.width; text: Tr.t("Elige cómo suena") } }
                        Rise { i: 1; width: parent.width; Tx { width: parent.width; text: Tr.t("Toca un material para oírlo. Se cambia cuando quieras en Ajustes, Sonidos."); size: 18; color: Col.soft } }
                        Rise { i: 2; width: parent.width; height: sp.height; SoundPick { id: sp; width: parent.width } }
                        Rise { i: 3; width: parent.width; height: 40; Seg { value: Cfg.d.sounds.on; onPick: v => { Cfg.set("sounds.on", v); if (v) Snd.demo(); } options: [{ v: true, t: Tr.t("Con sonidos"), i: "volume_up" }, { v: false, t: Tr.t("En silencio"), i: "volume_off" }] } }
                    }
                }
            }
            Component {
                id: places
                Item {
                    readonly property bool up: Cfg.d.bar.pos !== "bottom"
                    id: pl
                    Rise {
                        width: (parent.width - 30) * 0.565; height: Math.min(340, width * 0.62)
                        anchors.verticalCenter: parent.verticalCenter
                        WallCard {
                            id: mini
                            width: parent.width; height: parent.height
                            path: Wall.image
                            radius: 28
                            enabled: false
                            component Bit: Rectangle { color: Col.mid; border.width: Mat.on ? 0 : 2; border.color: Col.thin; Relief { h: 4 } }
                            Bit { x: 12; width: mini.width - 24; height: 26; radius: 13; y: pl.up ? 12 : mini.height - 38; Behavior on y { AMed {} } }
                            Bit { x: mini.width * 0.3; width: mini.width * 0.4; height: 44; radius: 22; y: !Cfg.d.dock.on ? mini.height + 20 : mini.height - 44 - (pl.up ? 12 : 46); Behavior on y { AMed {} } Row { anchors.centerIn: parent; spacing: 6; Repeater { model: [Col.pc, Col.sc, Col.tc, Col.sc]; Rectangle { required property color modelData; width: 26; height: 26; radius: 13; color: modelData } } } }
                        }
                    }
                    Column {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        width: (parent.width - 30) * 0.435
                        spacing: 18
                        Rise { i: 1; width: parent.width; Big { width: parent.width; text: Tr.t("Barra y dock"); fontSizeMode: Text.HorizontalFit } }
                        Rise { i: 2; width: parent.width; height: 40; Seg { width: parent.width; fill: true; value: pl.up ? "top" : "bottom"; onPick: v => Cfg.set("bar.pos", v); options: [{ v: "top", t: Tr.t("Arriba"), i: "arrow_upward" }, { v: "bottom", t: Tr.t("Abajo"), i: "arrow_downward" }] } }
                        Rise { i: 3; width: parent.width; height: 40; Seg { width: parent.width; fill: true; value: Cfg.d.dock.on; onPick: v => Cfg.set("dock.on", v); options: [{ v: true, t: Tr.t("Con dock") }, { v: false, t: Tr.t("Sin dock") }] } }
                    }
                }
            }
            Component {
                id: apps
                Item {
                    id: ap
                    property var found: ({})
                    Process { running: true; command: [Env.bin, "apps"]; stdout: StdioCollector { onStreamFinished: { try { ap.found = JSON.parse(text); } catch (e) {} } } }
                    // la elegida siempre entre las que se ven
                    function some(k) { const l = ap.found[k] ?? [], c = Cfg.d.apps[k], i = l.findIndex(v => v.id === c), o = l.slice(0, 3); if (i > 2) o[2] = l[i]; return [{ v: "", t: Tr.t("La del sistema") }, ...o.map(v => ({ v: v.id, t: v.name }))]; }
                    Column {
                        width: parent.width
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 18
                        Rise { width: parent.width; Big { width: parent.width; text: Tr.t("Tus apps") } }
                        Rise { i: 1; width: parent.width; Tx { width: parent.width; text: Tr.t("Las que abren los atajos. Se cambian cuando quieras en Ajustes."); size: 18; color: Col.soft } }
                        Rise {
                            i: 2
                            width: parent.width; height: gp.implicitHeight
                            LGroup {
                                id: gp
                                width: parent.width
                                Repeater {
                                    model: [["browser", "language", Tr.t("Navegador")], ["terminal", "terminal", Tr.t("Terminal")], ["files", "folder", Tr.t("Archivos")]]
                                    LItem { required property var modelData; implicitHeight: 62; icon: modelData[1]; title: modelData[2]; Seg { h: 36; value: Cfg.d.apps[parent.parent.modelData[0]]; onPick: v => Cfg.set("apps." + parent.parent.modelData[0], v); options: ap.some(parent.parent.modelData[0]) } }
                                }
                            }
                        }
                    }
                }
            }
            Component {
                id: keys
                Item {
                    id: kp
                    property var list: []
                    property int beat: 0
                    Process {
                        running: true
                        command: [Env.bin, "keys"]
                        stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); kp.list = ["launcher", "overview", "panel", "tmux", "close"].map(i => j.find(k => k.id === i)).filter(k => k && k.keys); } catch (e) {} } }
                    }
                    Timer { interval: 1100; repeat: true; running: kp.visible && !Mo.off; onTriggered: kp.beat++ }
                    Column {
                        width: parent.width
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 18
                        Rise { width: parent.width; Big { width: parent.width; text: Tr.t("Teclas para empezar") } }
                        Rise {
                            i: 1
                            width: parent.width; height: gk.implicitHeight
                            LGroup {
                                id: gk
                                width: parent.width
                                Repeater {
                                    model: kp.list
                                    LItem {
                                        id: ki
                                        required property var modelData
                                        required property int index
                                        readonly property bool hit: kp.list.length > 0 && kp.beat % kp.list.length === index
                                        implicitHeight: 58
                                        title: modelData[Tr.lang]
                                        Repeater {
                                            model: ki.modelData.keys.split("+").map(k => k.trim()).map(k => ({ SUPER: "Super", SHIFT: Tr.t("Mayús"), CTRL: "Ctrl", ALT: "Alt", comma: ",", space: Tr.t("Espacio") })[k] ?? k)
                                            KeyCap { required property string modelData; text: modelData; color: ki.hit ? (Mat.on ? Col.p : Col.pc) : Mat.on ? Col.sc : Col.top; transform: Translate { y: ki.hit ? 2 : 0; Behavior on y { AFast {} } } Behavior on color { ATint {} } }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ---- pasos, página y botones; se encogen a la vez
            Item {
                width: g.width / g.u; height: g.height / g.u
                scale: g.u
                transformOrigin: Item.TopLeft
                Row {
                    id: steps
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 44
                    spacing: 6
                    Repeater { model: g.pages.length; Rectangle { required property int index; width: 80; height: 8; radius: 4; color: index <= g.page ? Col.p : Mat.on ? Col.high : Col.sc; Relief { h: 2; on: index <= g.page } Dent { on: index > g.page } Behavior on color { ATint {} } } }
                }
                Loader {
                    anchors { top: steps.bottom; topMargin: 22; bottom: foot.top; bottomMargin: 22; horizontalCenter: parent.horizontalCenter }
                    width: Math.min(980, parent.width - 120)
                    sourceComponent: g.pages[g.page]
                }
                Item {
                    id: foot
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 60; rightMargin: 60; bottomMargin: 44 }
                    height: 52
                    Btn { anchors.verticalCenter: parent.verticalCenter; kind: "text"; visible: g.page < g.pages.length - 1; text: Tr.t("Saltar"); onClicked: Ui.close() }
                    Row {
                        anchors.right: parent.right
                        spacing: 3
                        Btn { height: 52; width: 120; enabled: g.page > 0; text: Tr.t("Atrás"); topRightRadius: 8; bottomRightRadius: 8; onClicked: g.go(-1) }
                        Btn { height: 52; width: 150; kind: "filled"; text: g.page === g.pages.length - 1 ? Tr.t("Empezar") : Tr.t("Siguiente"); topLeftRadius: 8; bottomLeftRadius: 8; onClicked: g.go(1) }
                    }
                }
            }
        }
    }
}
