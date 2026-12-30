import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs.core
import qs.ui
import qs.services
import qs.lock

// todos los espacios del monitor con sus ventanas en vivo: el de ahora en grande y los demás al lado, más uno libre
Scope {
    id: o
    // el teclado tiene que volver a Hyprland antes de pedirle nada: si no, devuelve el foco a la ventana de antes
    property var next: null
    function leave(f) { next = f; Ui.close(); later.restart(); }
    Timer { id: later; interval: 70; onTriggered: { const f = o.next; o.next = null; f?.(); } }

    Layer {
        name: "overview"
        cover: true
        content: Component {
            Item {
                id: v
                readonly property string first: Ui.screen || Hypr.screen
                property string monName: first
                readonly property var mon: Hypr.mon(monName) ?? Hypr.mons[0] ?? null
                readonly property real mw: mon ? (mon.transform % 2 ? mon.height : mon.width) / (mon.scale || 1) : width
                readonly property real mh: mon ? (mon.transform % 2 ? mon.width : mon.height) / (mon.scale || 1) : height
                readonly property int cur: mon?.activeWorkspace?.id ?? 1
                readonly property int base: Hypr.base(mon?.name ?? "")
                readonly property bool ten: cur > base && cur <= base + 10     // numerados del 1 al 10 por monitor
                function label(id) { return id > base && id <= base + 10 ? id - base : id; }

                // ---- espacios y ventanas
                property var sent: ({})         // recién movidas: ya se dibujan en su sitio nuevo
                function home(w) { return sent[w.address] ?? w.workspace.id; }
                Connections { target: Hypr; function onWindowsChanged() { v.sent = {}; } }
                readonly property var wins: Hypr.windows.filter(w => w.workspace.id > 0 && !w.hidden)
                readonly property var spaces: {
                    const ids = new Set([cur]);
                    for (const s of Hypr.spaces) if (s.id > 0 && s.monitor === monName && (s.windows > 0 || s.id === cur)) ids.add(s.id);
                    for (const w of wins) if (w.monitor === mon?.id || home(w) > base && home(w) <= base + 10) ids.add(home(w));
                    const from = ten ? base : 0;
                    for (let i = 1; i <= 10; i++) if (!ids.has(from + i) && !Hypr.spaces.some(s => s.id === from + i && (s.windows > 0 || s.monitor !== monName))) { ids.add(from + i); break; }
                    return [...ids].sort((a, b) => a - b);
                }
                readonly property var here: wins.filter(w => spaces.includes(home(w)))

                // ---- dónde va cada espacio: { id: [x, y, ancho, alto] }
                // se prueban columnas y tamaños y gana lo que más superficie enseña, con el de ahora siempre mayor
                readonly property var rects: {
                    const W = stage.width, H = stage.height, g = 14, rest = spaces.filter(i => i !== cur), n = rest.length, a = mw > 0 && mh > 0 ? mw / mh : 1.78, r = {};
                    let best = { score: -1, b: Math.min(W, H * a), s: 0, cols: 1 };
                    for (let cols = 1; n && cols <= Math.min(n, 4); cols++) {
                        const rows = Math.ceil(n / cols), top = (H - g * (rows - 1)) / rows * a;
                        for (let q = 1; q > 0.25; q -= 0.05) {
                            const s = top * q, b = Math.min(H * a, W - cols * (s + g)), score = b * b + 1.9 * n * s * s;
                            if (b >= s * 1.5 && score > best.score) best = { score: score, b: b, s: s, cols: cols };
                        }
                    }
                    const { b, s, cols } = best, rows = Math.ceil(n / cols), x0 = (W - b - (n ? cols * (s + g) : 0)) / 2, y0 = (H - (rows * s / a + (rows - 1) * g)) / 2;
                    r[cur] = [x0, (H - b / a) / 2, b, b / a];
                    rest.forEach((id, i) => r[id] = [x0 + b + g + i % cols * (s + g), y0 + Math.floor(i / cols) * (s / a + g), s, s / a]);
                    return r;
                }
                function rect(id) { return rects[id] ?? [0, 0, 0, 0]; }
                function under(p) { for (const id of spaces) { const [x, y, w, h] = rect(id); if (p.x >= x && p.x <= x + w && p.y >= y && p.y <= y + h) return id; } return 0; }

                // ---- buscar y elegir: sel es una dirección de ventana o "ws" + número
                property string query: ""
                function fold(s) { return s.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, ""); }
                function match(w) { return !query || fold(w.title + " " + w.class + " " + (Apps.byId(w.class)?.name ?? "")).includes(fold(query.trim())); }
                property string sel: ""
                readonly property var stops: {
                    const l = [];
                    for (const id of spaces) {
                        const [x, y, w, h] = rect(id), all = here.filter(i => home(i) === id && match(i));
                        for (const i of all) l.push({ id: i.address, ws: id, x: x + (i.at[0] - (mon?.x ?? 0) + i.size[0] / 2) * w / mw, y: y + (i.at[1] - (mon?.y ?? 0) + i.size[1] / 2) * w / mw });
                        if (!all.length && !query) l.push({ id: "ws" + id, ws: id, x: x + w / 2, y: y + h / 2 });
                    }
                    return l;
                }
                readonly property var at: stops.find(s => s.id === sel) ?? null
                onStopsChanged: if (!at) Qt.callLater(pickFirst)
                onQueryChanged: { sel = ""; pickFirst(); }
                function pickFirst() { if (!at) sel = (stops.find(s => s.id === Hypr.activeAddr) ?? stops.find(s => s.ws === cur) ?? stops[0])?.id ?? ""; }
                function move(dx, dy) {
                    if (!at) return pickFirst();
                    let best = null, score = 1e9;
                    for (const s of stops) {
                        const along = (s.x - at.x) * dx + (s.y - at.y) * dy, off = Math.abs((s.x - at.x) * dy) + Math.abs((s.y - at.y) * dx);
                        if (along > 6 && along + off * 2 < score) { best = s; score = along + off * 2; }
                    }
                    if (best) sel = best.id;
                }
                function step(d) { if (stops.length) sel = stops[(stops.indexOf(at) + d + stops.length) % stops.length].id; }

                function goSpace(id) { o.leave(() => Hypr.lua("hl.dsp.focus({ workspace = " + id + " })")); }
                function goWin(a) { o.leave(() => Hypr.focusWin(a)); }
                function use() { if (at) { if (sel.startsWith("ws")) goSpace(at.ws); else goWin(sel); } }
                function send(a, id) { if (!id || home(Hypr.windows.find(w => w.address === a)) === id) return; sent = Object.assign({}, sent, { [a]: id }); Hypr.sendWin(a, id); }
                function shut(a) { step(1); if (sel === a) sel = ""; Hypr.closeWin(a); }

                Component.onCompleted: { find.input.Keys.forwardTo = [v]; find.grab(); Hypr.refresh(); pickFirst(); }
                Keys.onPressed: e => {
                    const ctrl = e.modifiers & Qt.ControlModifier, alt = e.modifiers & Qt.AltModifier;
                    // el número, por tecla o por posición: en algunos teclados la fila de arriba no da cifras
                    let n = e.key >= Qt.Key_0 && e.key <= Qt.Key_9 ? e.key - Qt.Key_0 : (ctrl || alt) && e.nativeScanCode >= 10 && e.nativeScanCode <= 19 ? (e.nativeScanCode - 9) % 10 : -1;
                    if (n === 0) n = 10;
                    if (e.key === Qt.Key_Escape) { if (query) find.text = ""; else Ui.close(); }
                    else if ((ctrl || alt) && n > 0) { const id = (ten ? base : 0) + n; if (ctrl) goSpace(id); else if (at && !sel.startsWith("ws")) send(sel, id); }
                    else if (e.key === Qt.Key_Left) move(-1, 0);
                    else if (e.key === Qt.Key_Right) move(1, 0);
                    else if (e.key === Qt.Key_Up) move(0, -1);
                    else if (e.key === Qt.Key_Down) move(0, 1);
                    else if (e.key === Qt.Key_Tab) step(1);
                    else if (e.key === Qt.Key_Backtab) step(-1);
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) use();
                    else if (e.key === Qt.Key_Delete || ctrl && e.key === Qt.Key_W) { if (at && !sel.startsWith("ws")) shut(sel); }
                    else return;
                    e.accepted = true;
                }

                // ---- fondo
                FileView { id: wallFile; path: Env.state + "/wall.json"; blockLoading: true; printErrors: false }
                readonly property string wall: { try { return "file://" + JSON.parse(wallFile.text()).image; } catch (e) { return ""; } }
                Wall { anchors.fill: parent; source: v.wall; dim: 0 }
                Rectangle { anchors.fill: parent; color: Col.bg; opacity: 0.8 }
                MouseArea { anchors.fill: parent; onClicked: Ui.close() }

                readonly property bool low: height < 860
                Tx { id: title; anchors.horizontalCenter: parent.horizontalCenter; y: v.low ? 20 : 40; text: Tr.t("Todos los espacios"); size: 26; w: 700 }
                Row {
                    id: head
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: title.y + title.height + (v.low ? 10 : 16)
                    spacing: 10
                    Field { id: find; width: 380; implicitHeight: 48; icon: "search"; hint: Tr.t("Buscar una ventana"); onTextChanged: v.query = text }
                    Seg { visible: Hypr.mons.length > 1; h: 48; value: v.monName; options: Hypr.mons.map(m => ({ v: m.name, t: m.name })); onPick: x => { v.sel = ""; v.monName = x; find.grab(); } }
                }

                Item {
                    id: stage
                    anchors { left: parent.left; right: parent.right; top: head.bottom; bottom: keys.top; leftMargin: 40; rightMargin: 40; topMargin: v.low ? 14 : 24; bottomMargin: v.low ? 12 : 20 }
                    property int hover: 0           // el espacio sobre el que se suelta

                    Repeater {
                        model: ScriptModel { values: v.spaces }
                        Item {
                            id: card
                            required property int modelData
                            readonly property var r: v.rect(modelData)
                            readonly property bool now: modelData === v.cur
                            readonly property bool free: !v.here.some(w => v.home(w) === modelData)
                            readonly property bool lit: v.sel === "ws" + modelData || stage.hover === modelData
                            readonly property real round: Math.min(height / 3, now ? 36 : 22)
                            x: r[0]; y: r[1]; width: r[2]; height: r[3]
                            Behavior on x { enabled: ins.done; AMed {} }
                            Behavior on y { enabled: ins.done; AMed {} }
                            Behavior on width { enabled: ins.done; AMed {} }
                            Behavior on height { enabled: ins.done; AMed {} }
                            Rectangle { visible: Mat.on; anchors.fill: parent; radius: card.round; color: card.now ? Col.p : Col.mid; Relief { h: Mat.slab } }
                            ClippingRectangle {
                                anchors.fill: parent
                                radius: card.round
                                color: Col.mid
                                Image { anchors.fill: parent; source: v.wall; sourceSize.width: 960; fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: card.free && !card.now ? 0.35 : 1 }
                            }
                            Rectangle { anchors.fill: parent; anchors.margins: -5; radius: card.round + 5; color: "transparent"; border.width: 5; border.color: card.lit ? Col.t : Col.p; visible: card.now || card.lit }
                            Ic { anchors.centerIn: parent; visible: card.free && !card.now; name: "add"; size: Math.min(56, card.height * 0.3); color: Col.on }
                            MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: v.goSpace(card.modelData); onEntered: if (card.free) v.sel = "ws" + card.modelData }
                        }
                    }
                    Repeater {
                        model: ScriptModel { values: v.here.map(w => w.address) }
                        Item {
                            id: win
                            required property string modelData
                            readonly property var w: Hypr.windows.find(i => i.address === modelData) ?? null
                            readonly property int ws: w ? v.home(w) : 0
                            readonly property var r: v.rect(ws)
                            readonly property real k: r[2] / v.mw
                            readonly property bool on: v.sel === modelData
                            readonly property bool fits: w ? v.match(w) : false
                            readonly property bool drag: grab.drag.active
                            readonly property real hx: r[0] + ((w?.at[0] ?? 0) - (v.mon?.x ?? 0)) * k
                            readonly property real hy: r[1] + ((w?.at[1] ?? 0) - (v.mon?.y ?? 0)) * k
                            width: Math.max(24, (w?.size[0] ?? 0) * k); height: Math.max(20, (w?.size[1] ?? 0) * k)
                            visible: r[2] > 0
                            z: drag ? 900 : on ? 500 : (w?.fullscreen ? 300 : w?.floating ? 200 : 100) - (w?.focusHistoryID ?? 0)
                            opacity: fits ? 1 : 0.14
                            scale: drag ? 0.86 : 1
                            Behavior on opacity { AFade {} }
                            Behavior on scale { AFast {} }
                            Binding { target: win; property: "x"; value: win.hx; when: !win.drag; restoreMode: Binding.RestoreNone }
                            Binding { target: win; property: "y"; value: win.hy; when: !win.drag; restoreMode: Binding.RestoreNone }
                            Behavior on x { enabled: ins.done && !win.drag; AMed {} }
                            Behavior on y { enabled: ins.done && !win.drag; AMed {} }
                            Behavior on width { enabled: ins.done; AMed {} }
                            Behavior on height { enabled: ins.done; AMed {} }
                            readonly property real round: Math.min(ws === v.cur ? 28 : 15, height / 5)
                            ClippingRectangle {
                                anchors.fill: parent
                                radius: win.round
                                color: Col.low
                                ScreencopyView {
                                    id: shot
                                    anchors.fill: parent
                                    property bool pause: false
                                    captureSource: win.w && !pause ? Hypr.wayland(win.w) : null
                                    // al cambiar de tamaño, Hyprland corta la imagen: se vuelve a pedir
                                    onStopped: { pause = true; retry.restart(); }
                                    Timer { id: retry; interval: 150; onTriggered: shot.pause = false }
                                    // con muchas, en vivo solo las del espacio de ahora y la elegida
                                    live: v.here.length <= 12 || win.ws === v.cur || win.on
                                }
                                Image { anchors.centerIn: parent; visible: !shot.hasContent; width: Math.min(64, win.height * 0.5); height: width; source: win.w && !shot.hasContent ? Apps.iconFor(win.w.class) : ""; sourceSize: Qt.size(128, 128) }
                            }
                            Rectangle { anchors.fill: parent; anchors.margins: win.on ? -3 : 0; radius: win.round + (win.on ? 3 : 0); color: "transparent"; border.width: win.on ? 4 : 1; border.color: win.on ? Col.p : Col.thin }
                            MouseArea {
                                id: grab
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                cursorShape: win.drag ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                drag.target: win
                                drag.threshold: 8
                                onEntered: if (win.fits) v.sel = win.modelData
                                onPositionChanged: m => { if (win.drag) stage.hover = v.under(mapToItem(stage, m.x, m.y)); }
                                onReleased: m => { const to = win.drag ? v.under(mapToItem(stage, m.x, m.y)) : 0; stage.hover = 0; if (to) v.send(win.modelData, to); }
                                onCanceled: stage.hover = 0
                                onClicked: m => { if (m.button === Qt.MiddleButton) v.shut(win.modelData); else v.goWin(win.modelData); }
                            }
                            // nombre y cierre, solo en la elegida
                            Rectangle {
                                visible: win.on && !win.drag
                                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Math.min(12, win.height * 0.08) }
                                width: Math.min(Math.max(120, win.width - 20), nm.implicitWidth + 24); height: 32
                                radius: Mat.on && !Mat.raw ? 11 : 16
                                color: Col.pc
                                Row {
                                    id: nm
                                    anchors.centerIn: parent
                                    spacing: 8
                                    Image { id: ico; width: 20; height: 20; anchors.verticalCenter: parent.verticalCenter; source: win.w ? Apps.iconFor(win.w.class) : ""; sourceSize: Qt.size(40, 40); visible: source.toString() !== "" }
                                    Tx { anchors.verticalCenter: parent.verticalCenter; text: win.w?.title || win.w?.class || ""; size: 14; w: 600; color: Col.inkPc; width: Math.min(implicitWidth, Math.max(120, win.width - 20) - (ico.visible ? 52 : 24)) }
                                }
                            }
                            IcBtn { visible: win.on && !win.drag; anchors { right: parent.right; top: parent.top; margins: -8 } size: 34; glyph: 20; icon: "close"; tip: Tr.t("Cerrar la ventana"); fill: Col.ec; ink: Col.inkEc; activeFocusOnTab: false; onClicked: v.shut(win.modelData) }
                        }
                    }
                    // los números van por encima de las ventanas
                    Repeater {
                        model: ScriptModel { values: v.spaces }
                        Rectangle {
                            id: num
                            required property int modelData
                            readonly property var r: v.rect(modelData)
                            readonly property real d: Math.min(40, r[3] * 0.24)
                            z: 600
                            x: r[0] + 14; y: r[1] + r[3] - d - 14
                            Behavior on x { enabled: ins.done; AMed {} }
                            Behavior on y { enabled: ins.done; AMed {} }
                            width: Math.max(d * 1.1, nt.implicitWidth + 22); height: d
                            radius: Mat.on && !Mat.raw ? d * 0.33 : d / 2
                            color: modelData === v.cur ? Col.p : Col.sc
                            Relief {}
                            Tx { id: nt; anchors.centerIn: parent; text: v.label(num.modelData); size: Math.max(1, Math.round(num.d * 0.4)); w: 700; color: num.modelData === v.cur ? Col.inkP : Col.inkSc }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: v.goSpace(num.modelData) }
                        }
                    }
                    Tx { anchors.centerIn: parent; z: 700; visible: v.query !== "" && !v.stops.length; text: Tr.t("Ninguna ventana se llama así"); size: 20; w: 600 }

                    // entrada: sube con el muelle; luego ya se anima cada cosa
                    transform: Translate { y: ins.on ? 0 : 40; Behavior on y { ASlow {} } }
                    Timer { id: ins; property bool on: false; property bool done: false; interval: 350; running: true; onTriggered: done = true; Component.onCompleted: on = true }
                }

                Row {
                    id: keys
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: v.low ? 14 : 28 }
                    spacing: 22
                    component K: Row { property string k; property string t; spacing: 8; KeyCap { text: parent.k } Tx { text: parent.t; size: 14; color: Col.soft; anchors.verticalCenter: parent.verticalCenter } }
                    K { k: "←↑↓→"; t: Tr.t("Elegir") }
                    K { k: Tr.t("Intro"); t: Tr.t("Ir") }
                    K { k: Tr.t("Supr"); t: Tr.t("Cerrar") }
                    K { k: "Ctrl 1…0"; t: Tr.t("Ir al espacio") }
                    K { k: "Alt 1…0"; t: Tr.t("Mandar al espacio") }
                }
            }
        }
    }
}
