import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.ui
import qs.services

// el dock de una pantalla: apps ancladas, las abiertas y Ajustes. Ui.open === "dock" le da el teclado
PanelWindow {
    id: w
    required property var modelData
    readonly property string name: modelData.name
    readonly property var c: Cfg.d.dock
    readonly property string pos: ["left", "right"].includes(c.pos) ? c.pos : "bottom"
    readonly property bool tall: pos !== "bottom"
    readonly property int air: Mat.on ? 8 : 4         // entre pieza y pieza
    readonly property real size: Math.max(36, Math.min(88, c.size))
    readonly property real thick: size + 16
    readonly property real room: 252             // sitio para la vista previa y para crecer
    readonly property bool here: c.on && (c.screens === "all" || c.screens === name || !Quickshell.screens.some(s => s.name === c.screens) && Quickshell.screens[0]?.name === name)
    // lo que ocupa la barra debajo: el dock se apoya encima de ella
    readonly property real under: { const b = Cfg.d.bar, mine = b.screens === name || !Quickshell.screens.some(s => s.name === b.screens); return b.pos === "bottom" && mine ? Ui.barZone : 0; }
    // Hyprland reparte los bordes por orden de llegada: si nace una barra después (otra pantalla), el dock vuelve a entrar detrás
    property bool again: false
    Connections { target: Ui; function onBarBorn(name) { if (name === w.name) { w.again = true; back.restart(); } } }
    Timer { id: back; interval: 60; onTriggered: w.again = false }
    readonly property bool keys: Ui.open === "dock" && Ui.screen === name
    screen: modelData
    visible: here && !again
    anchors { bottom: true; top: tall; left: pos !== "right"; right: pos !== "left" }
    implicitWidth: thick + 12 + room
    implicitHeight: thick + 12 + room
    color: "transparent"
    WlrLayershell.namespace: "mosaiku-dock"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: keys ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusiveZone: here && c.hide === "never" ? thick + 12 : 0
    mask: Region {
        Region { x: w.away ? 0 : plate.x; y: w.away ? 0 : plate.y; width: w.away ? 0 : plate.width; height: w.away ? 0 : plate.height }
        Region { x: w.tall ? w.pos === "left" ? 0 : w.width - 4 : (w.width - w.total) / 2; y: w.tall ? (w.height - w.total) / 2 : w.height - 4; width: w.c.hide === "never" ? 0 : w.tall ? 4 : w.total; height: w.c.hide === "never" ? 0 : w.tall ? w.total : 4 }
        Region { x: tip.x - 6; y: tip.y - 6; width: tip.shown ? tip.width + 12 : 0; height: tip.shown ? tip.height + 24 : 0 }
    }

    // ---------------- qué hay: ids en orden; "|" separa y "set" es Ajustes
    readonly property var pinned: {
        if (Array.isArray(Cfg.mine.dock?.apps)) return c.apps;
        // sin elegir nada: el navegador, los archivos y la terminal de Ajustes, o los que haya
        const mine = kind => { const id = (Cfg.d.apps[kind] || "").replace(/\.desktop$/, ""); return id && Apps.all.find(e => e.id === id); };
        const has = cat => cat === "TerminalEmulator" && Apps.all.find(e => e.id === "kitty") || Apps.all.find(e => Array.from(e.categories ?? []).includes(cat));
        const o = [];
        for (const [kind, cat] of [["browser", "WebBrowser"], ["files", "FileManager"], ["terminal", "TerminalEmulator"]]) { const e = mine(kind) || has(cat); if (e && !o.includes(e.id)) o.push(e.id); }
        return o;
    }
    property var trial: null                    // el orden mientras se arrastra
    readonly property var pins: trial ?? pinned
    readonly property var groups: {             // id -> ventanas
        const o = {};
        for (const v of Hypr.windows) {
            if (!v.class) continue;
            const id = /quickshell/i.test(v.class) ? "set" : pinned.find(p => Apps.same(p, v.class)) ?? entry(v.class)?.id ?? "win:" + v.class;
            if (o[id]) o[id].push(v); else o[id] = [v];
        }
        return o;
    }
    property var run: []                        // abiertas, por orden de llegada
    onGroupsChanged: { const ids = Object.keys(groups), keep = run.filter(i => ids.includes(i)), next = [...keep, ...ids.filter(i => !keep.includes(i))]; if (next.join() !== run.join()) run = next; }
    readonly property var order: { const more = run.filter(i => !pins.includes(i) && i !== drag && i !== "set"); return [...pins, ...(pins.length && more.length ? ["|1"] : []), ...more, "|2", "set"]; }
    // en brutal, la app en uso se abre en una píldora con su nombre
    readonly property string front: Mat.raw && !tall && drag === "" ? order.find(i => (groups[i] ?? []).some(v => v.address === Hypr.activeAddr)) ?? "" : ""
    TextMetrics { id: tag; font.family: Mat.font; font.pixelSize: 15; font.weight: 700; text: w.front ? w.title(w.front) : "" }
    function wide(id) { return id[0] === "|" ? 10 : id === front ? size + Math.min(150, Math.ceil(tag.advanceWidth)) + 14 : size; }
    readonly property var spots: { const o = {}; let at = 8; for (const id of order) { o[id] = at + wide(id) / 2; at += wide(id) + air; } o.end = at + 8 - air; return o; }
    readonly property real total: spots.end

    function entry(id) { return Apps.all.length && !id.startsWith("win:") ? Apps.byId(id) : null; }     // la lista llega poco a poco
    function title(id) { return id === "set" ? Tr.t("Ajustes") : entry(id)?.name ?? id.replace("win:", ""); }
    function use(id) {
        tip.hide();
        if (id === "set") return Ui.goSettings("");
        const l = groups[id] ?? [], e = entry(id);
        if (!l.length) { if (e) Apps.open(e); return; }
        // varias ventanas: cada pulsación pasa a la siguiente
        const sorted = [...l].sort((a, b) => a.address < b.address ? -1 : 1), i = sorted.findIndex(v => v.address === Hypr.activeAddr);
        Hypr.focusWin((i < 0 ? l[0] : sorted[(i + 1) % sorted.length]).address);
    }
    function pin(id) { Cfg.set("dock.apps", pinned.includes(id) ? pinned.filter(p => p !== id) : [...pinned, id]); }
    function badge(id) { if (!c.badges || id === "set") return 0; const n = title(id).toLowerCase(); return Notifs.list.filter(e => e.entry && Apps.same(id, e.entry) || e.app.toLowerCase() === n).length; }

    // ---------------- esconderse
    readonly property bool covered: {
        if (c.hide !== "smart") return false;
        const m = Hypr.mon(name), ws = Hypr.space(name);
        const r = tall ? [pos === "left" ? 0 : modelData.width - thick - 12, (modelData.height - total) / 2, thick + 12, total] : [(modelData.width - total) / 2, modelData.height - under - thick - 12, total, thick + 12];
        return !!m && Hypr.windows.some(v => v.workspace.id === ws && !v.hidden && v.at[0] - m.x < r[0] + r[2] && v.at[0] - m.x + v.size[0] > r[0] && v.at[1] - m.y < r[1] + r[3] && v.at[1] - m.y + v.size[1] > r[1]);
    }
    property bool wanted: false                 // el ratón o el teclado lo quieren a la vista
    readonly property bool busy: over.containsMouse || over.pressed || edge.containsMouse || tip.shown || menu.shown || drag !== "" || keys
    onBusyChanged: if (busy) { gone.stop(); wanted = true; } else gone.restart()
    Timer { id: gone; interval: 450; onTriggered: w.wanted = false }
    readonly property bool away: !wanted && (c.hide === "always" || covered)
    MouseArea { id: edge; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton; enabled: w.c.hide !== "never"; visible: enabled }

    // ---------------- aumento: cada punto se aparta del ratón lo que crecen las piezas de en medio
    property real nose: 0                       // dónde está el ratón, sobre el dock sin ampliar
    property real mag: c.magnify && over.containsMouse && drag === "" && !menu.shown && !Mo.off ? 1 : 0
    Behavior on mag { AMed {} }
    readonly property real reach: size * 2.3
    function warp(u) { const d = Math.max(-reach, Math.min(reach, u - nose)); return u + mag * 0.42 * (d / 2 + reach / (2 * Math.PI) * Math.sin(Math.PI * d / reach)); }

    // ---------------- la placa
    readonly property real base: tall ? (height - total) / 2 : (width - total) / 2     // del borde de la ventana al principio del dock
    Item {
        id: slide
        anchors.fill: parent
        transform: Translate { x: w.away ? (w.pos === "left" ? -1 : w.pos === "right" ? 1 : 0) * (w.thick + 24) : 0; y: w.away && !w.tall ? w.thick + 24 : 0; Behavior on x { AMed {} } Behavior on y { AMed {} } }
        Rectangle {
            id: plate
            readonly property real a: w.base + w.warp(0)
            readonly property real b: w.base + w.warp(w.total)
            x: w.pos === "left" ? 12 : w.pos === "right" ? w.width - width - 12 : a
            y: w.tall ? a : w.height - height - 12
            width: w.tall ? w.thick : b - a
            height: w.tall ? b - a : w.thick
            radius: Mat.on && !Mat.raw ? 24 : w.thick / 2
            color: Mat.on ? Mat.ink : Col.mid
            RectangularShadow { visible: Mat.on; z: -2; anchors.fill: parent; radius: parent.radius; blur: 20; offset.y: 8; color: Mat.cast }
            Relief { h: Mat.raw ? 1 : Mat.slab }
            Behavior on color { ATint {} }
        }
        MouseArea {
            id: over
            // sobresale un poco para que las piezas que crecen no pierdan el ratón
            x: plate.x - (w.pos === "right" ? 24 : 0); y: plate.y - (w.tall ? 0 : 24)
            width: plate.width + (w.tall ? 24 : 0); height: plate.height + (w.tall ? 0 : 24)
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            property string held: ""
            property point from
            function along(m) { const p = mapToItem(slide, m.x, m.y); return (w.tall ? p.y : p.x) - w.base; }
            // la pieza bajo el ratón: se deshace el aumento buscando a qué punto del dock sin ampliar cae
            function hit(m) { const u = along(m); for (const id of w.order) { const s = w.spots[id], h = w.wide(id) / 2 + w.air / 2; if (u >= w.warp(s - h) && u < w.warp(s + h)) return id[0] === "|" ? "" : id; } return ""; }
            cursorShape: w.hot !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor
            onPositionChanged: m => {
                w.nose = along(m);
                w.hot = hit(m);
                if (!(m.buttons & Qt.LeftButton) || !held || held === "set") return;
                if (w.drag === "" && Math.hypot(m.x - from.x, m.y - from.y) > 9) { tip.hide(); w.drag = held; }
                if (w.drag !== "") w.haul(mapToItem(slide, m.x, m.y));
            }
            onEntered: { w.nose = along({ x: mouseX, y: mouseY }); w.hot = hit({ x: mouseX, y: mouseY }); }
            onExited: if (!pressed) w.hot = ""
            onPressed: m => { held = hit(m); from = Qt.point(m.x, m.y); }
            onReleased: m => {
                const id = held;
                held = "";
                if (w.drag !== "") return w.land();
                if (!id || hit(m) !== id) return;
                if (m.button === Qt.LeftButton) w.use(id);
                else if (m.button === Qt.MiddleButton) { const e = w.entry(id); if (e) Apps.open(e); }
                else w.ask(id);
            }
            onCanceled: { held = ""; w.drag = ""; w.trial = null; }
        }
        Repeater {
            model: ScriptModel { values: w.order }
            Item {
                id: it
                required property string modelData
                readonly property string app: modelData
                readonly property bool sep: app[0] === "|"
                readonly property var wins: w.groups[app] ?? []
                readonly property bool on: wins.some(v => v.address === Hypr.activeAddr)
                readonly property bool lit: w.hot === app && w.drag === "" || w.keys && w.pickAt === app
                property real c: w.spots[app] ?? 0
                property bool ready: false
                Component.onCompleted: ready = true
                Behavior on c { enabled: it.ready; AMed {} }
                readonly property real h: w.wide(app) / 2
                readonly property real a: w.warp(c - h)
                readonly property real side: w.warp(c + h) - a
                property real rise: lit && !sep ? 6 : 0
                Behavior on rise { AFast {} }
                x: w.pos === "left" ? 20 + rise : w.pos === "right" ? w.width - 20 - width - rise : w.base + a
                y: w.tall ? w.base + a : w.height - 20 - height - rise
                width: sep && w.tall ? w.size : side
                height: sep && !w.tall ? w.size : side * w.size / (app === w.front ? w.wide(app) : w.tall && sep ? w.size : sep ? w.wide(app) : w.size)
                opacity: w.drag === app ? 0.25 : 1
                Rectangle { visible: it.sep; anchors.centerIn: parent; width: w.tall ? 32 : 2; height: w.tall ? 2 : 32; radius: 1; color: Mat.raw ? "#5a5464" : Mat.on ? Mat.edge(Mat.ink) : Col.thin }
                Loader { active: !it.sep; anchors.fill: parent; sourceComponent: Component { DockIcon { app: it.app; label: it.app === w.front ? tag.text : ""; entry: w.entry(it.app); running: it.wins.length > 0; lit: it.lit; here: it.on; focused: w.keys && w.pickAt === it.app; urgent: it.wins.some(v => Hypr.hot.includes(v.address)); badge: w.badge(it.app); name: w.title(it.app) } } }
                Rectangle {
                    readonly property real long: it.on ? 24 : it.wins.length > 1 ? 16 : 8
                    visible: it.wins.length > 0
                    width: w.tall ? 4 : long; height: w.tall ? long : 4
                    radius: 2
                    color: it.on ? Mat.raw ? Mat.paper : Col.p : Mat.on ? "#8d857c" : Col.line
                    Behavior on width { AFast {} }
                    Behavior on height { AFast {} }
                    x: w.pos === "left" ? -6 - it.rise : w.pos === "right" ? it.width + 2 + it.rise : (it.width - width) / 2
                    y: w.tall ? (it.height - height) / 2 : it.height + 2 + it.rise
                }
            }
        }
        // lo que se lleva el ratón al arrastrar
        Loader {
            active: w.drag !== ""
            x: w.held.x - w.size / 2; y: w.held.y - w.size / 2
            width: w.size; height: w.size
            scale: 1.12
            opacity: w.off && w.pinned.includes(w.drag) ? 0.55 : 1
            sourceComponent: Component { DockIcon { app: w.drag; entry: w.entry(w.drag); running: true; lit: true; name: "" } }
        }
    }
    property string hot: ""
    onHotChanged: if (hot && drag === "" && !menu.shown) tip.aim(hot); else tip.leave()

    // ---------------- arrastrar: entre las ancladas se coloca, fuera del dock se suelta
    property string drag: ""
    property point held
    property bool off: false
    function haul(p) {
        held = p;
        const u = (tall ? p.y : p.x) - base, far = pos === "left" ? p.x - 12 - thick : pos === "right" ? width - 12 - thick - p.x : height - 12 - thick - p.y;
        off = far > size * 0.6;
        const rest = pinned.filter(i => i !== drag);
        let i = 0, at = 8;
        for (const id of rest) { if (u > at + size / 2) i++; at += size + air; }
        // una abierta sin anclar solo se ancla si se lleva hasta las ancladas
        const keep = pinned.includes(drag) || u < at + size / 2;
        const next = off || !keep ? rest : [...rest.slice(0, i), drag, ...rest.slice(i)];
        if (next.join() !== (trial ?? []).join() || !trial) trial = next;
    }
    function land() {
        const next = trial;
        drag = "";
        if (next && next.join() !== pinned.join()) Cfg.set("dock.apps", next);
        trial = null;
        off = false;
    }

    // ---------------- vista previa de las ventanas
    DockTip { id: tip; dock: w; z: 3 }

    // ---------------- teclado
    property string pickAt: ""
    readonly property var stops: order.filter(i => i[0] !== "|")
    onKeysChanged: { pickAt = keys ? stops.find(i => (groups[i] ?? []).some(v => v.address === Hypr.activeAddr)) ?? stops[0] : ""; if (keys) deck.forceActiveFocus(); else tip.leave(); }
    onPickAtChanged: if (keys && pickAt) tip.aim(pickAt)
    Item {
        id: deck
        focus: true
        Keys.onPressed: e => {
            const back = w.tall ? Qt.Key_Up : Qt.Key_Left, on = w.tall ? Qt.Key_Down : Qt.Key_Right, i = w.stops.indexOf(w.pickAt), id = w.pickAt;
            const step = e.key === back || e.key === Qt.Key_Backtab ? -1 : e.key === on || e.key === Qt.Key_Tab ? 1 : 0;
            if (step && e.modifiers & Qt.ControlModifier) {
                const p = w.pinned.indexOf(id), q = p + step;
                if (p >= 0 && q >= 0 && q < w.pinned.length) { const l = [...w.pinned]; [l[p], l[q]] = [l[q], l[p]]; Cfg.set("dock.apps", l); }
            } else if (step) w.pickAt = w.stops[(i + step + w.stops.length) % w.stops.length];
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { Ui.close(); w.use(id); }
            else if (e.key === Qt.Key_Menu || e.key === Qt.Key_F10 || e.key === Qt.Key_M) w.ask(id, true);
            else if (e.key === Qt.Key_Escape) Ui.close();
            else return;
            e.accepted = true;
        }
    }

    // ---------------- menú
    function ask(id, byKeys) { tip.hide(); if (id === "set") return Ui.goSettings("dock"); menu.app = id; menu.byKeys = !!byKeys; Ui.show("dockmenu-" + name, name); }
    // de la pieza al centro de su lado interior, en coordenadas de la pantalla
    function spot(id) { const u = base + (spots[id] ?? 0), W = modelData.width, H = modelData.height, y = H - under - height + u; return pos === "left" ? Qt.point(thick + 24, y) : pos === "right" ? Qt.point(W - thick - 24, y) : Qt.point((W - width) / 2 + u, H - under - thick - 24); }
    DockMenu { id: menu; dock: w }
}
