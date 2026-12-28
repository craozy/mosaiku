import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.ui
import qs.services

// los widgets de una pantalla. Se guardan en desk.widgets: { k tipo, x, y, ax, ay, id, s pantalla, …lo suyo }.
// ax/ay dicen desde dónde se mide: 0 izquierda o arriba, 1 derecha o abajo, 0.5 el centro del hueco que dejan la barra
// y el dock (lo guardado cuenta siempre 58 por arriba, mida lo que mida la barra). Con Ui.edit se colocan
PanelWindow {
    id: w
    required property var modelData
    readonly property string name: modelData.name
    readonly property bool main: Quickshell.screens[0]?.name === name
    readonly property bool editing: Ui.edit
    readonly property bool keysHere: editing && (Ui.screen || Hypr.screen) === name
    // en pantallas bajas todo encoge a la vez, para que quepa lo mismo entre la barra y el dock (que no encogen)
    readonly property real k: Math.max(0.5, Math.min(1, area.height / 718, width / 1440))
    readonly property var list: Cfg.d.desk.widgets.filter(v => Kinds.by[v.k] && (v.s ? v.s === name || main && !Quickshell.screens.some(s => s.name === v.s) : main))
    property var by: ({})
    onListChanged: { const o = {}; for (const v of list) o[keyOf(v)] = v; by = o; }
    property string sel: ""
    property bool adding: false
    // el teclado, solo con el ratón sobre un widget donde se escribe, o escribiendo: si la mesa lo pidiera siempre, Hyprland no daría el foco a
    // las ventanas nuevas
    property string over: ""             // cuál: al saltar de uno a otro, el aviso de salida llega después del de entrada
    property bool typing: false
    readonly property bool lit: board.Window.active
    onLitChanged: if (!lit) typing = false
    property var regs: []

    screen: modelData
    visible: Cfg.d.desk.on || editing
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "mosaiku-desk"
    WlrLayershell.layer: editing ? WlrLayer.Top : WlrLayer.Bottom
    WlrLayershell.keyboardFocus: keysHere ? WlrKeyboardFocus.Exclusive : over !== "" || typing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"
    // fuera de los widgets, el ratón es del fondo
    mask: Region { regions: w.editing ? [whole] : w.regs }
    Region { id: whole; x: w.area.x; y: w.area.y; width: w.area.width; height: w.area.height }

    // lo que dejan libre la barra y el dock
    readonly property rect area: {
        const b = Cfg.d.bar, d = Cfg.d.dock, up = b.pos !== "bottom", bar = Ui.barZone, dock = d.on && d.hide === "never" ? d.size + 28 : 0;
        const l = d.pos === "left" ? dock : 0, r = d.pos === "right" ? dock : 0, t = (up ? bar : 0) + (d.pos === "top" ? dock : 0), o = (up ? 0 : bar) + (d.pos === "bottom" ? dock : 0);
        return Qt.rect(l, t, Math.max(1, width - l - r), Math.max(1, height - t - o));
    }
    readonly property rect box: Qt.rect(area.x / k, area.y / k, area.width / k, area.height / k)      // lo mismo en medidas de los widgets
    Connections { target: Ui; function onOpenChanged() { if (Ui.open !== "") Ui.edit = false; } }     // abrir otra cosa termina la edición
    onEditingChanged: { sel = ""; adding = false; if (editing) board.forceActiveFocus(); }

    function keyOf(v) { return v.id ?? v.k; }
    function save(fn) { Cfg.set("desk.widgets", fn(JSON.parse(JSON.stringify(Cfg.d.desk.widgets)))); }
    function change(key, what) { save(l => l.map(v => keyOf(v) === key ? Object.assign(v, what) : v)); }
    function drop(key) { if (sel === key) sel = ""; save(l => l.filter(v => keyOf(v) !== key)); board.forceActiveFocus(); }
    function add(kind) {
        const id = kind + "-" + Date.now().toString(36), n = list.filter(v => v.ax === 0.5 && v.ay === 0.5).length % 6;
        adding = false;
        save(l => [...l, Object.assign({ k: kind, id: id, x: n * 24, y: n * 24, ax: 0.5, ay: 0.5 }, main ? {} : { s: name })]);
        sel = id;
        pick.restart();
    }
    Timer { id: pick; interval: 1; onTriggered: { for (let i = 0; i < rep.count; i++) if (rep.itemAt(i)?.modelData === w.sel) rep.itemAt(i).forceActiveFocus(); } }

    // imán: bordes, centro y los otros widgets. Devuelve la posición y las guías que tocan
    function snap(me, nx, ny) {
        const a = box, near = 9 / k;
        const xs = [[a.x + 28, 0], [a.x + a.width - 28, 1], [a.x + a.width / 2, 0.5]], ys = [[a.y + 26, 0], [a.y + a.height - 26, 1], [a.y + a.height / 2, 0.5]];
        for (let i = 0; i < rep.count; i++) {
            const o = rep.itemAt(i);
            if (!o || o === me) continue;
            xs.push([o.x, 0], [o.x + o.width, 1], [o.x + o.width / 2, 0.5], [o.x + o.width + 14, 0], [o.x - 14, 1]);
            ys.push([o.y, 0], [o.y + o.height, 1], [o.y + o.height / 2, 0.5], [o.y + o.height + 14, 0], [o.y - 14, 1]);
        }
        const best = (list, v, size) => { let r = null; for (const [at, f] of list) { const d = at - (v + size * f); if (Math.abs(d) < near && (!r || Math.abs(d) < Math.abs(r[0]))) r = [d, at]; } return r; };
        const gx = best(xs, nx, me.width), gy = best(ys, ny, me.height);
        return { x: gx ? nx + gx[0] : nx, y: gy ? ny + gy[0] : ny, gx: gx ? gx[1] : -1, gy: gy ? gy[1] : -1 };
    }
    // de la posición en pantalla a la guardada, desde el borde que quede más cerca
    function place(key, px, py, pw, ph) {
        const one = (p, s, all) => { const c = (p + s / 2) / all; return c < 0.4 ? [0, p] : c > 0.6 ? [1, all - p - s] : [0.5, p + s / 2 - all / 2]; };
        const [ax, x] = one(px - box.x, pw, box.width), [ay, y] = one(py - box.y, ph, box.height);
        change(key, { ax: ax, ay: ay, x: Math.round(x * 10) / 10, y: Math.round((ay ? y : y + 58) * 10) / 10 });
    }

    // al colocar, el escritorio sube por encima de las ventanas con el fondo detrás; la barra y el dock siguen a la vista
    Item {
        x: w.area.x; y: w.area.y; width: w.area.width; height: w.area.height
        clip: true
        visible: w.editing
        Rectangle { anchors.fill: parent; color: Col.bg }
        Image { x: -w.area.x; y: -w.area.y; width: w.width; height: w.height; source: w.editing ? Wall.url : ""; sourceSize: Qt.size(Math.ceil(w.modelData.width), Math.ceil(w.modelData.height)); fillMode: Image.PreserveAspectCrop; asynchronous: true }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: { w.sel = ""; w.adding = false; board.forceActiveFocus(); } }
    }

    Item {
        id: board
        width: w.width / w.k; height: w.height / w.k
        scale: w.k
        transformOrigin: Item.TopLeft
        focus: true
        Keys.onPressed: e => {
            if (!w.editing) { if (e.key === Qt.Key_Escape) { e.accepted = true; w.letGo(); } return; }
            if (e.key === Qt.Key_Escape) { if (w.adding) w.adding = false; else Ui.edit = false; }
            else if (e.key === Qt.Key_A || e.key === Qt.Key_Plus) { w.adding = !w.adding; }
            else return;
            e.accepted = true;
        }
        Repeater {
            id: rep
            model: ScriptModel { values: w.list.map(v => w.keyOf(v)) }
            Item {
                id: it
                required property string modelData
                property var o: ({})
                readonly property var now: w.by[modelData]
                onNowChanged: if (now) o = now
                Component.onCompleted: { if (now) o = now; w.regs = [...w.regs, reg]; ready = true; }
                Component.onDestruction: w.regs = w.regs.filter(r => r !== reg)
                property bool ready: false
                property bool drag: false
                property real dx: 0
                property real dy: 0
                readonly property bool picked: w.editing && w.sel === modelData
                readonly property real wantX: w.box.x + (o.ax === 1 ? w.box.width - o.x - width : o.ax === 0.5 ? (w.box.width - width) / 2 + o.x : o.x)
                readonly property real wantY: w.box.y + (o.ay === 1 ? w.box.height - o.y - height : o.ay === 0.5 ? (w.box.height - height) / 2 + o.y : o.y - 58)
                width: face.implicitWidth; height: face.implicitHeight
                x: drag ? dx : fitX(wantX)
                y: drag ? dy : fitY(wantY)
                z: drag ? 3 : picked ? 2 : 1
                function fitX(v) { return Math.max(w.box.x + 8, Math.min(w.box.x + w.box.width - 8 - width, v)); }
                function fitY(v) { return Math.max(w.box.y + 8, Math.min(w.box.y + w.box.height - 8 - height, v)); }
                Behavior on x { enabled: it.ready && w.editing && !it.drag; AMed {} }
                Behavior on y { enabled: it.ready && w.editing && !it.drag; AMed {} }
                Region { id: reg; x: Math.floor(it.x * w.k); y: Math.floor(it.y * w.k); width: Math.ceil(it.width * w.k); height: Math.ceil(it.height * w.k) }

                activeFocusOnTab: w.editing
                onActiveFocusChanged: if (activeFocus && w.editing) w.sel = modelData
                Keys.onPressed: e => {
                    if (!w.editing) return;
                    const st = e.modifiers & Qt.ShiftModifier ? 1 : 10, mx = e.key === Qt.Key_Left ? -st : e.key === Qt.Key_Right ? st : 0, my = e.key === Qt.Key_Up ? -st : e.key === Qt.Key_Down ? st : 0;
                    if (mx || my) w.place(modelData, fitX(fitX(wantX) + mx), fitY(fitY(wantY) + my), width, height);
                    else if (e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace) w.drop(modelData);
                    else return;
                    e.accepted = true;
                }

                Widget {
                    id: face
                    k: it.o.k ?? it.modelData
                    o: it.o
                    key: it.modelData
                    screen: w.name
                    still: w.editing
                    grain: w.k * w.devicePixelRatio
                    width: implicitWidth; height: implicitHeight
                    scale: it.drag ? 1.03 : 1
                    Behavior on scale { AFast {} }
                    onTyped: on => { if (on) w.typing = true; else if (w.lit) w.letGo(); }
                    HoverHandler { enabled: !w.editing && face.writes; onHoveredChanged: if (hovered) w.over = it.modelData; else if (w.over === it.modelData) w.over = "" }
                }
                Rectangle {
                    anchors { fill: parent; margins: -5 }
                    visible: w.editing
                    radius: face.bare ? 18 : 37
                    color: ma.containsMouse && !it.picked ? Col.a(Col.p, 0.1) : "transparent"
                    border.width: it.picked ? 4 : 2
                    border.color: it.picked ? Col.t : Col.p
                }
                MouseArea {
                    id: ma
                    property point grip
                    anchors.fill: parent
                    enabled: w.editing
                    visible: enabled
                    hoverEnabled: true
                    preventStealing: true
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    onPressed: m => { w.adding = false; it.forceActiveFocus(); w.sel = it.modelData; grip = Qt.point(m.x, m.y); }
                    onPositionChanged: m => {
                        if (!pressed) return;
                        const p = mapToItem(board, m.x, m.y);
                        if (!it.drag) {
                            if (Math.hypot(m.x - grip.x, m.y - grip.y) < 5) return;
                            it.dx = it.x; it.dy = it.y; it.drag = true;
                        }
                        const nx = it.fitX(p.x - grip.x), ny = it.fitY(p.y - grip.y), s = Cfg.d.desk.snap ? w.snap(it, nx, ny) : { x: nx, y: ny, gx: -1, gy: -1 };
                        it.dx = it.fitX(s.x); it.dy = it.fitY(s.y);
                        gx.at = s.gx; gy.at = s.gy;
                    }
                    onReleased: { if (it.drag) w.place(it.modelData, it.dx, it.dy, it.width, it.height); it.drag = false; gx.at = gy.at = -1; }
                    onCanceled: { it.drag = false; gx.at = gy.at = -1; }
                }
            }
        }
        component Guide_: Rectangle { property real at: -1; visible: at >= 0; color: Col.t; z: 5 }
        Guide_ { id: gx; x: at - 1; y: w.box.y; width: 2; height: w.box.height }
        Guide_ { id: gy; y: at - 1; x: w.box.x; height: 2; width: w.box.width }
    }
    function letGo() { board.forceActiveFocus(); over = ""; typing = false; }

    Loader { active: w.editing; sourceComponent: Component { DeskTools { desk: w } } }
}
