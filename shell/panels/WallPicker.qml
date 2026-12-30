import QtQuick
import Quickshell.Io
import qs.core
import qs.ui
import qs.services
import qs.desk

// elegir el fondo y los colores. Nada cambia hasta «Aplicar»; las muestras son los colores que saldrían de verdad
Layer {
    name: "wall"
    color: Col.mid
    pad: 20
    content: Component {
        FocusScope {
            id: b
            readonly property real room: (Window.window?.height ?? 900) - 24 - 40
            readonly property bool low: room < 600
            implicitWidth: Math.min(880, (Window.window?.width ?? 1280) - 80)
            implicitHeight: col.implicitHeight
            focus: true

            property string group: "all"
            readonly property var favs: Cfg.d.wall_fav
            readonly property bool web: group === "web"
            readonly property bool make: group === "make"
            property string madeCode: ""        // el último que se hizo y se puso
            readonly property bool wait: Walls.busy || Walls.bringing || Walls.keeping || mk.keeping
            readonly property var list: web ? Walls.web : Walls.here.filter(v => group === "all" || group === "fav" && favs.includes(v.path) || v.kind === group)
            property string path: Cfg.d.wall
            readonly property int at: list.findIndex(v => v.path === path)
            readonly property var now: list.find(v => v.path === path) ?? Walls.list.find(v => v.path === path) ?? null
            property string scheme: Cfg.d.scheme
            property string palette: Cfg.d.palette
            property string tone: Cfg.d.tone
            property bool light: Cfg.d.light
            property string sent: ""            // el último aplicado (Cfg.d.wall guarda la ruta sin enlaces)
            readonly property bool dirty: make ? mk.code + mk.live !== madeCode || scheme !== Cfg.d.scheme || palette !== Cfg.d.palette || tone !== Cfg.d.tone : path !== Cfg.d.wall && path !== sent || scheme !== Cfg.d.scheme || palette !== Cfg.d.palette || tone !== Cfg.d.tone || light !== Cfg.d.light
            property bool adding: false
            Connections { target: Walls; function onAdded(first) { dir.text = ""; b.adding = false; b.group = "mine"; b.wanted = first; } function onListChanged() { if (b.wanted && Walls.list.some(v => v.path === b.wanted)) { b.path = b.wanted; b.wanted = ""; } } }
            property string wanted: ""          // el primero de los recién traídos, en cuanto salga en la lista
            Connections { target: Walls; function onAdapted(p) { b.group = "mine"; b.wanted = p; } }
            Connections { target: Walls; function onFailedChanged() { if (Walls.failed) b.sent = ""; } }
            Connections { target: Walls; function onMade(p) { b.path = p; b.sent = p; b.madeCode = mk.code + mk.live; } }
            onMakeChanged: if (make) adding = false
            Component.onCompleted: { if (Cfg.d.wall.startsWith(Walls.madeDir + "/" + mk.code)) madeCode = mk.code + mk.live; Walls.failed = ""; Walls.scan(); car.forceActiveFocus(); }
            onListChanged: if (list.length && !list.some(v => v.path === path)) path = list[0].path
            onAtChanged: { car.aim(); if (web && at >= list.length - 10) Walls.more(); }
            onWebChanged: {
                if (!web) { path = Cfg.d.wall; return; }
                adding = false;
                if (!Walls.web.length) seek();
                find.grab();
            }
            function seek() { Walls.seek(find.text.trim(), Window.window?.screen?.name ?? ""); }

            function go(d) { if (list.length) path = list[Math.max(0, Math.min(list.length - 1, at + d))].path; }
            function fav() { if (path && !web) Cfg.set("wall_fav", favs.includes(path) ? favs.filter(p => p !== path) : [...favs, path]); }
            // la ola del mosaico sale de donde se pulsó
            function apply(from) {
                if (!dirty || !path || wait) return;
                const p = from.mapToItem(null, from.width / 2, from.height / 2), s = Window.window?.screen;
                Ui.at = Qt.point((s?.x ?? 0) + p.x, (s?.y ?? 0) + p.y + (Cfg.d.bar.pos === "bottom" ? 0 : Ui.barZone));
                const o = { light: light, scheme: scheme, palette: palette, tone: tone };
                if (make) { mk.o = o; mk.keep(); return; }
                sent = path;
                if (now?.kind === "web") Walls.applyWeb(now, o); else Walls.apply(path, o);
            }

            // ---- los colores que saldrían
            property var pal: null
            property var known: ({})
            readonly property bool there: now?.kind !== "web" || !!Walls.webGot[now.id]
            readonly property string ask: path && there ? [path, "palette=" + palette, "scheme=" + scheme, "light=" + light].join("\n") : ""
            onAskChanged: { if (known[ask]) pal = known[ask]; else soon.restart(); }
            Timer { id: soon; interval: 160; onTriggered: if (!seer.running && b.ask) { seer.key = b.ask; seer.exec([Env.bin, "preview", ...b.ask.split("\n")]); } }
            Process {
                id: seer
                property string key
                stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); if (j.primary) { b.known = Object.assign({}, b.known, { [seer.key]: j }); if (seer.key === b.ask) b.pal = j; } } catch (e) {} } }
                onExited: if (key !== b.ask) soon.restart()
            }

            Column {
                id: col
                width: parent.width
                spacing: b.low ? 10 : 14
                Item {
                    width: parent.width; height: 40
                    Tx { text: Tr.t("Fondo"); size: 26; w: 700; height: 40 }
                    Row {
                        anchors.right: parent.right
                        spacing: 6
                        Seg { h: 34; anchors.verticalCenter: parent.verticalCenter; value: b.group; onPick: v => b.group = v; options: [{ v: "all", t: Tr.t("Todos") }, { v: "mine", t: Tr.t("Míos") }, { v: "mosaiku", t: "Mosaiku" }, ...(Cfg.d.material === "flat" ? [{ v: "classic", t: Tr.t("Clásicos") }] : []), { v: "web", t: "Web", i: "public" }, { v: "make", t: Tr.t("Crear"), i: "auto_awesome" }, { v: "fav", i: "favorite", tip: Tr.t("Favoritos") }] }
                        IcBtn { visible: !b.web && !b.make; icon: "create_new_folder"; tip: Tr.t("Añadir una carpeta"); on: b.adding; onClicked: { b.adding = !b.adding; if (b.adding) dir.grab(); } }
                        IcBtn { icon: "close"; tip: Tr.t("Cerrar"); onClicked: Ui.close() }
                    }
                }
                Field {
                    id: dir
                    visible: b.adding
                    width: parent.width
                    icon: "folder"
                    hint: Tr.t("Una carpeta, por ejemplo ~/Fondos, o un repositorio de GitHub con fondos")
                    Load { visible: Walls.adding; implicitWidth: 30; implicitHeight: 30; anchors.verticalCenter: parent.verticalCenter }
                    onAccepted: {
                        if (/^https?:\/\//.test(text.trim())) { Walls.addRepo(text.trim()); return; }
                        const p = text.trim().replace(/^~(?=\/|$)/, Env.home).replace(/\/+$/, "");
                        if (!p.startsWith("/")) return;
                        if (!(Cfg.d.wall_dirs ?? []).includes(p)) Cfg.set("wall_dirs", [...(Cfg.d.wall_dirs ?? []), p]);
                        text = "";
                        b.adding = false;
                        b.group = "mine";
                        Walls.scan();
                        car.forceActiveFocus();
                    }
                }
                Field {
                    id: find
                    visible: b.web
                    width: parent.width
                    icon: "search"
                    hint: Tr.t("Buscar en wallhaven.cc, por ejemplo «forest»; vacío, los mejores del mes")
                    onAccepted: b.seek()
                    Keys.onDownPressed: car.forceActiveFocus()
                    Tx { anchors.verticalCenter: parent.verticalCenter; visible: Walls.webScreen !== ""; text: Tr.t("%1 o más", Walls.webScreen); size: 14; color: Col.soft }
                }
                Field {
                    id: tell
                    visible: b.make
                    width: parent.width
                    icon: "auto_awesome"
                    hint: Tr.t("Describe tu fondo, por ejemplo «un faro en la tormenta»")
                    input.enabled: !Walls.drawing
                    onAccepted: Walls.draw_(text, "")
                    Connections { target: Walls; function onDrawn() { tell.text = ""; } }
                    Tx { visible: Walls.drawing; anchors.verticalCenter: parent.verticalCenter; property int s: 0; text: Walls.sceneStep + " " + s + " s"; color: Col.soft; Timer { running: Walls.drawing; repeat: true; interval: 500; triggeredOnStart: true; onTriggered: parent.s = (Date.now() - Walls.sceneSince) / 1000 } }
                    Load { visible: Walls.drawing; implicitWidth: 30; implicitHeight: 30; anchors.verticalCenter: parent.verticalCenter }
                    Btn { visible: Walls.drawing; height: 40; kind: "text"; text: Tr.t("Cancelar"); anchors.verticalCenter: parent.verticalCenter; onClicked: Walls.stopDrawing() }
                    Btn { visible: !Walls.drawing && !!mk.kind.s && tell.text.trim() !== ""; height: 40; text: Tr.t("Cambiar esta"); anchors.verticalCenter: parent.verticalCenter; onClicked: Walls.draw_(tell.text, mk.kind.v) }
                    Btn { visible: !Walls.drawing && tell.text.trim() !== ""; height: 40; kind: "filled"; text: Tr.t("Crear"); anchors.verticalCenter: parent.verticalCenter; onClicked: Walls.draw_(tell.text, "") }
                }
                WallMake {
                    id: mk
                    property var o
                    visible: b.make
                    width: parent.width
                    height: Math.max(204, Math.min(250, b.room - 470 + (b.low ? 66 : 0)))
                    light: b.light
                    onKept: (recipe, file) => Walls.make(recipe, file, o)
                    onLost: Walls.failed = Tr.t("No se pudo guardar el fondo")
                }
                Flickable {
                    id: car
                    visible: !b.make
                    width: parent.width
                    height: Math.max(110, Math.min(190, b.room - 450 + (b.low ? 66 : 0) - (b.adding || b.web ? 66 : 0)))
                    readonly property int count: b.list.length
                    // con pocos, llenan el ancho; con muchos, se desliza
                    readonly property real room: width - 8 * (count - 1)
                    readonly property real big: count > 1 ? Math.min(400, Math.max(96, room / (count + 2.2)) * 3.2) : width
                    readonly property real small: count > 1 ? Math.max(96, (room - big) / (count - 1)) : width
                    contentWidth: Math.max(1, count * (small + 8) - 8 + big - small)
                    contentHeight: height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    activeFocusOnTab: true
                    Keys.onLeftPressed: b.go(-1)
                    Keys.onRightPressed: b.go(1)
                    Keys.onReturnPressed: b.apply(car)
                    Keys.onSpacePressed: b.fav()
                    function aim() {
                        if (b.at < 0) return;
                        slide.to = Math.max(0, Math.min(contentWidth - width, b.at * (small + 8) + big / 2 - width / 2));
                        slide.restart();
                    }
                    onContentWidthChanged: aim()
                    onWidthChanged: aim()
                    NumberAnimation { id: slide; target: car; property: "contentX"; duration: Mo.off ? 0 : 380; easing.type: Easing.OutCubic }
                    WheelHandler { acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; onWheel: e => b.go(e.angleDelta.y + e.angleDelta.x > 0 ? -1 : 1) }
                    Repeater {
                        model: b.list
                        Item {
                            id: spot
                            required property var modelData
                            required property int index
                            readonly property bool on: b.path === modelData.path
                            x: index * (car.small + 8) + (index > b.at && b.at >= 0 ? car.big - car.small : 0)
                            width: on ? car.big : car.small
                            height: car.height
                            property bool ready: false
                            Component.onCompleted: ready = true
                            Behavior on x { enabled: spot.ready; AMed {} }
                            Behavior on width { enabled: spot.ready; AMed {} }
                            // solo se leen las imágenes cercanas a lo que se ve
                            Loader {
                                anchors.fill: parent
                                active: spot.x + spot.width > car.contentX - 500 && spot.x < car.contentX + car.width + 500
                                sourceComponent: Component {
                                    WallCard {
                                        id: card
                                        path: spot.modelData.path
                                        name: spot.modelData.name
                                        on: spot.on
                                        there: spot.modelData.kind !== "web" || !!Walls.webGot[spot.modelData.id]
                                        fav: b.favs.includes(path)
                                        intro: !!spot.modelData.intro
                                        duo: on && b.tone === "duo" && !Walls.own(spot.modelData) && b.pal ? b.pal.primary : null
                                        wait: on && b.wait
                                        onPicked: { car.forceActiveFocus(); b.path = path; }
                                        onChosen: b.apply(card)
                                    }
                                }
                            }
                        }
                    }
                    Column {
                        x: (car.width - width) / 2; y: (car.height - height) / 2
                        visible: b.web ? !b.list.length : Walls.ready && !b.list.length
                        spacing: 10
                        Load { visible: b.web && Walls.webBusy; anchors.horizontalCenter: parent.horizontalCenter }
                        Ic { visible: !(b.web && Walls.webBusy); anchors.horizontalCenter: parent.horizontalCenter; name: b.web ? (Walls.webFailed ? "cloud_off" : "search_off") : b.group === "fav" ? "favorite" : "wallpaper"; size: 40; color: Col.pi }
                        Tx { anchors.horizontalCenter: parent.horizontalCenter; text: b.web ? (Walls.webBusy ? Tr.t("Buscando fondos…") : Walls.webFailed || Tr.t("Nada con esas palabras para esta pantalla. En inglés suele haber más")) : b.group === "fav" ? Tr.t("Marca un fondo con el corazón y sale aquí") : b.group === "classic" ? Tr.t("Los clásicos se descargan de Wikimedia Commons") : Tr.t("No hay fondos en tu carpeta de imágenes"); color: Col.soft }
                        Btn { visible: b.web && Walls.webFailed !== ""; anchors.horizontalCenter: parent.horizontalCenter; icon: "refresh"; text: Tr.t("Reintentar"); onClicked: b.seek() }
                        Btn { visible: b.group === "classic"; anchors.horizontalCenter: parent.horizontalCenter; icon: "download"; text: Walls.fetching ? Tr.t("Descargando…") : Tr.t("Descargar"); enabled: !Walls.fetching; onClicked: Walls.fetch() }
                    }
                }
                Item {
                    width: parent.width; height: 48
                    IcBtn { id: heart; visible: !b.make; enabled: !!b.now && !b.web; anchors.verticalCenter: parent.verticalCenter; icon: "favorite"; tip: Tr.t("Favorito"); on: b.favs.includes(b.path); onClicked: b.fav() }
                    IcBtn { id: bin; visible: !b.make && !!b.now?.made && b.path !== Cfg.d.wall && b.path !== b.sent; anchors { left: heart.right; verticalCenter: parent.verticalCenter } icon: "delete"; tip: Tr.t("Borrar este fondo"); onClicked: { if (b.favs.includes(b.path)) b.fav(); Walls.drop(b.path); } }
                    // las fotos propias pueden pasar al estilo del material; en plano ya está «Dos tonos»
                    readonly property bool can: !b.make && !b.web && Cfg.d.material !== "flat" && !!b.now && !b.now.mat
                    Btn { id: turn; visible: parent.can; anchors { right: sws.left; rightMargin: 14; verticalCenter: parent.verticalCenter } height: 40; icon: "auto_fix_high"; text: Walls.adapting ? Tr.t("Adaptando…") : Tr.t("Adaptar al tema"); enabled: !Walls.adapting; onClicked: Walls.adapt(b.path) }
                    Column {
                        anchors { left: b.make ? parent.left : bin.visible ? bin.right : heart.right; leftMargin: b.make ? 4 : 10; right: turn.visible ? turn.left : sws.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        Tx { width: parent.width; text: b.make ? mk.name : b.now?.name ?? ""; size: 20; w: 700 }
                        Tx { width: parent.width; text: b.make ? Tr.t("Se monta al ponerlo y al entrar") : (b.now?.sub ?? "") + (b.now?.intro ? " · " + Tr.t("con entrada animada") : ""); color: Col.soft }
                    }
                    Row {
                        id: sws
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: 4
                        Repeater {
                            model: ["primary", "primary_container", "secondary", "secondary_container", "tertiary", "tertiary_container"]
                            Rectangle {
                                required property string modelData
                                required property int index
                                width: 43; height: 36
                                topLeftRadius: index ? 8 : 18; bottomLeftRadius: topLeftRadius
                                topRightRadius: index === 5 ? 18 : 8; bottomRightRadius: topRightRadius
                                color: b.make ? mk.colors[index] : b.pal ? b.pal[modelData] : Col.top
                                Behavior on color { ColorAnimation { duration: Mo.off ? 0 : 300 } }
                            }
                        }
                    }
                }
                Flow {
                    width: parent.width
                    spacing: 8
                    Seg { value: b.scheme; onPick: v => b.scheme = v; options: [{ v: "expressive", t: Tr.t("Expresiva") }, { v: "tonal", t: Tr.t("Suave") }] }
                    Seg { value: b.light; onPick: v => b.light = v; options: [{ v: false, t: Tr.t("Oscuro"), i: "dark_mode" }, { v: true, t: Tr.t("Claro"), i: "light_mode" }] }
                    Seg { visible: b.make ? Cfg.d.material === "flat" : !Walls.own(b.now); value: b.tone; onPick: v => b.tone = v; options: [{ v: "duo", t: Tr.t("Dos tonos") }, { v: "original", t: Tr.t("Original") }] }
                }
                Head { visible: !b.low; text: Tr.t("Paleta") }
                Flow {
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: [["auto", Tr.t("Automática"), ""], ["violet", Tr.t("Violeta"), "#7f56d9"], ["wine", Tr.t("Vino"), "#a83e5c"], ["denim", Tr.t("Vaquero"), "#3f6bc4"], ["slate", Tr.t("Pizarra"), "#566f8c"], ["moss", Tr.t("Musgo"), "#5f8a3c"], ["sand", Tr.t("Arena"), "#b89650"], ["mint", Tr.t("Menta"), "#2fae82"], ["peach", Tr.t("Melocotón"), "#e08a56"], ["sky", Tr.t("Cielo"), "#2f9fd0"], ["plum", Tr.t("Ciruela"), "#a64fb5"], ["lemon", Tr.t("Limón"), "#bfa92a"], ["ocean", Tr.t("Océano"), "#1f8a96"], ["rust", Tr.t("Óxido"), "#b2542a"], ["ash", Tr.t("Ceniza"), "#8a8d94"], ["forest", Tr.t("Bosque"), "#2f8f55"], ["dusk", Tr.t("Crepúsculo"), "#6a63c4"], ["amber", Tr.t("Ámbar"), "#d6962a"], ["coral", Tr.t("Coral"), "#e0614f"], ["teal", Tr.t("Turquesa"), "#24a69a"], ...(/^#/.test(Cfg.d.palette) ? [[Cfg.d.palette, Tr.t("Tuya"), Cfg.d.palette]] : [])]
                        Chip {
                            required property var modelData
                            readonly property var auto_: b.known[[b.path, "palette=auto", "scheme=" + b.scheme, "light=" + b.light].join("\n")]
                            text: modelData[1]
                            dot: modelData[2] || (auto_?.primary ?? Col.p)
                            on: b.palette === modelData[0]
                            onClicked: b.palette = modelData[0]
                        }
                    }
                }
                Item {
                    width: parent.width; height: 48
                    Tx { anchors { left: parent.left; right: acts.left; rightMargin: 12; verticalCenter: parent.verticalCenter } text: Walls.failed || (b.make ? Walls.sceneFailed : "") || (b.web && b.list.length ? Walls.webFailed : ""); color: Col.e; w: 500 }
                    Row {
                        id: acts
                        anchors.right: parent.right
                        spacing: 8
                        Btn { height: 48; kind: "text"; text: Tr.t("Cerrar"); onClicked: Ui.close() }
                        Btn { id: ok; height: 48; pad: 26; kind: "filled"; text: Walls.bringing ? Tr.t("Descargando…") : b.wait ? Tr.t("Aplicando…") : b.dirty ? Tr.t("Aplicar") : Tr.t("Puesto"); enabled: b.dirty && !b.wait; onClicked: b.apply(ok) }
                    }
                }
            }
        }
    }
}
