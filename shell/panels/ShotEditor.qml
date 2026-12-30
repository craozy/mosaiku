import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.ui
import qs.services

// dibujar sobre una captura. Todo se guarda en píxeles de la imagen, así que el resultado sale a su tamaño real
Scope {
    id: s
    property string file
    signal saved(string file)
    function edit(f) { if (!f) return; file = f; Ui.show("editor", Hypr.screen); }

    Layer {
        name: "editor"
        cover: true
        content: Component {
            Rectangle {
                id: ed
                color: Col.bg
                focus: true
                readonly property string src: "file://" + s.file.split("/").map(encodeURIComponent).join("/")
                readonly property int iw: img.implicitWidth
                readonly property int ih: img.implicitHeight
                readonly property bool ok: img.status === Image.Ready
                readonly property real unit: Math.max(iw, ih) / 1000

                readonly property var tools: [["pen", "edit", Tr.t("Lápiz"), "P"], ["marker", "ink_highlighter", Tr.t("Marcador"), "M"], ["line", "horizontal_rule", Tr.t("Línea"), "L"], ["arrow", "north_east", Tr.t("Flecha"), "F"], ["box", "rectangle", Tr.t("Caja"), "C"], ["ring", "circle", Tr.t("Círculo"), "O"], ["text", "title", Tr.t("Texto"), "T"], ["pix", "grid_on", Tr.t("Pixelar"), "X"], ["blur", "blur_on", Tr.t("Difuminar"), "B"], ["crop", "crop", Tr.t("Recortar"), "R"], ["stk", "add_reaction", Tr.t("Pegatina"), "G"]]
                readonly property var stickers: [["check", "c9"], ["close", "c4"], ["priority_high", "tri"], ["question_mark", "c12"], ["favorite", "c7"], ["star", "sun"], ["thumb_up", "c6"], ["mood", "circle"]]
                readonly property var inks: [[Col.p, Col.inkP], [Col.t, Col.inkT], [Col.e, Col.inkE], [Col.on, Col.bg]]
                property string tool: "pen"
                property int ink: 1
                property int size: 1
                property int stk: 0
                property int sel: -1            // texto o pegatina elegidos
                property bool asking: false     // ¿descartar?
                property bool saving: false
                property string fault

                // ---- historia: cada paso es la lista entera
                property var hist: [[]]
                property int at: 0
                readonly property var ops: hist[at]
                readonly property var crop: { for (let i = ops.length - 1; i >= 0; i--) if (ops[i].t === "crop") return ops[i]; return null; }
                function put(list) { hist = [...hist.slice(0, at + 1), list]; at = hist.length - 1; }
                function undo() { finish(); sel = -1; if (at > 0) at--; }
                function redo() { sel = -1; if (at < hist.length - 1) at++; }
                function drop() { if (sel >= 0) { const i = sel; sel = -1; put(ops.filter((_, k) => k !== i)); } }

                function pickTool(t) { finish(); sel = -1; tool = t; }
                function quit() { if (at > 0 && ops.length) asking = true; else Ui.close(); }
                Component.onCompleted: forceActiveFocus()
                // otra captura con el editor abierto: se empieza de cero
                Connections { target: s; function onFileChanged() { typing.visible = false; ed.sel = -1; ed.asking = false; ed.fault = ""; ed.at = 0; ed.hist = [[]]; } }
                Keys.onPressed: e => {
                    const ctrl = e.modifiers & Qt.ControlModifier, up = e.text.toUpperCase();
                    if (e.key === Qt.Key_Escape) { if (asking) asking = false; else if (sel >= 0) sel = -1; else quit(); }
                    else if (asking || saving) return;
                    else if (ctrl && e.key === Qt.Key_Z) { if (e.modifiers & Qt.ShiftModifier) redo(); else undo(); }
                    else if (ctrl && e.key === Qt.Key_Y) redo();
                    else if (ctrl && (e.key === Qt.Key_S || e.key === Qt.Key_C)) save();
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) save();
                    else if (e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace) drop();
                    else if (!ctrl && up >= "1" && up <= "4") ink = Number(up) - 1;
                    else if (e.text === "+" || e.text === "-") size = Math.max(0, Math.min(2, size + (e.text === "+" ? 1 : -1)));
                    else if (!ctrl && up && tools.some(t => t[3] === up)) pickTool(tools.find(t => t[3] === up)[0]);
                    else return;
                    e.accepted = true;
                }

                // ---- barra de herramientas
                Rectangle {
                    id: bar
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: Math.max(16, Math.min(76, ed.height * 0.045))
                    width: tr.implicitWidth + 16; height: 56
                    radius: Mat.on ? 20 : 28
                    color: Mat.paint("edit", Col.mid)
                    Relief { h: Mat.pod }
                    component Cut: Rectangle { width: 1; height: 40; color: Col.thin }
                    component T: IcBtn { ink: on ? (Mat.on ? Col.inkP : Col.inkPc) : Col.on; fill: on ? (Mat.on ? Col.p : Col.pc) : "transparent"; glyph: 21; onHoveredChanged: tips.over(this, hovered); onActiveFocusChanged: tips.over(this, activeFocus) }
                    Row {
                        id: tr
                        anchors.centerIn: parent
                        spacing: 3
                        Repeater { model: ed.tools; T { required property var modelData; icon: modelData[1]; tip: modelData[2] + " · " + modelData[3]; on: ed.tool === modelData[0]; onClicked: ed.pickTool(modelData[0]) } }
                        Cut {}
                        Repeater {
                            model: 4
                            T {
                                id: k
                                required property int index
                                tip: Tr.t("Color %1", index + 1)
                                onClicked: { ed.ink = index; if (ed.sel >= 0) ed.put(ed.ops.map((o, i) => i === ed.sel ? Object.assign({}, o, { c: String(ed.inks[k.index][0]), ink: String(ed.inks[k.index][1]) }) : o)); }
                                Rectangle { anchors.centerIn: parent; width: 24; height: 24; radius: ed.ink === k.index ? 6 : 12; color: ed.inks[k.index][0]; Behavior on radius { AFast {} } }
                            }
                        }
                        Cut {}
                        Repeater { model: 3; T { id: z_; required property int index; tip: [Tr.t("Fino"), Tr.t("Medio"), Tr.t("Grueso")][index]; on: ed.size === index; onClicked: ed.size = index; Rectangle { anchors.centerIn: parent; width: [6, 11, 17][z_.index]; height: width; radius: width / 2; color: z_.ink } } }
                        Cut {}
                        T { icon: "undo"; tip: Tr.t("Deshacer"); enabled: ed.at > 0; onClicked: ed.undo() }
                        T { icon: "redo"; tip: Tr.t("Rehacer"); enabled: ed.at < ed.hist.length - 1; onClicked: ed.redo() }
                        T { icon: "close"; tip: Tr.t("Cerrar"); onClicked: ed.quit() }
                    }
                }
                Rectangle {
                    id: picks
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: bar.y + 64
                    z: 3
                    width: sr.implicitWidth + 16; height: 56
                    radius: Mat.on ? 20 : 28
                    color: Mat.on ? Col.mid : Col.high
                    Relief { h: Mat.pod }
                    visible: ed.tool === "stk"
                    Row { id: sr; anchors.centerIn: parent; spacing: 3; Repeater { model: ed.stickers; IcBtn { required property var modelData; required property int index; icon: modelData[0]; tip: Tr.t("Pegatina %1", index + 1); glyph: 22; on: ed.stk === index; ink: on ? Col.inkPc : Col.on; fill: on ? Col.pc : "transparent"; onClicked: ed.stk = index } } }
                }
                Bubble { id: tips; parent: ed; below: true; visible: opacity > 0 && !picks.visible }

                // ---- la imagen
                Item {
                    id: area
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; top: bar.bottom; leftMargin: 20; rightMargin: 20; topMargin: 14; bottomMargin: 86 }
                    Tx { anchors.centerIn: parent; visible: img.status === Image.Error; text: Tr.t("No se puede abrir la imagen"); size: 18; color: Col.soft }
                    Item {
                        id: hold
                        // las capturas pequeñas se amplían para poder dibujar
                        readonly property real k: ed.ok ? Math.min(area.width / ed.iw, area.height / ed.ih, 4) : 1
                        readonly property bool crisp: k >= 2
                        anchors.centerIn: parent
                        width: ed.iw * k; height: ed.ih * k
                        visible: ed.ok
                        Item {
                            id: frame       // al guardar se ajusta al recorte y se fotografía a tamaño real
                            width: ed.iw; height: ed.ih
                            scale: hold.k
                            transformOrigin: Item.TopLeft
                            clip: true
                            Item {
                                id: comp
                                width: ed.iw; height: ed.ih
                                Image { id: img; source: ed.src; cache: false; smooth: !hold.crisp; mipmap: true }
                                Repeater { model: ed.ops.filter(o => o.t === "pix" || o.t === "blur"); ShotOp { required property var modelData; op: modelData; src: ed.src; full: Qt.size(ed.iw, ed.ih) } }
                                Loader { active: !!draw.op && ["pix", "blur"].includes(draw.op.t); sourceComponent: ShotOp { op: draw.op; src: ed.src; full: Qt.size(ed.iw, ed.ih) } }
                                Repeater {
                                    id: rep
                                    model: ed.ops
                                    ShotOp {
                                        required property var modelData
                                        required property int index
                                        op: ["pix", "blur", "crop"].includes(modelData.t) ? null : modelData
                                        full: Qt.size(ed.iw, ed.ih)
                                        transform: Translate { x: index === ed.sel ? draw.dx : 0; y: index === ed.sel ? draw.dy : 0 }
                                    }
                                }
                                Loader { active: !!draw.op && !["pix", "blur", "crop"].includes(draw.op.t); sourceComponent: ShotOp { op: draw.op; full: Qt.size(ed.iw, ed.ih) } }
                                TextInput {
                                    id: typing
                                    visible: false
                                    property real px: 20
                                    font { family: Mat.font; pixelSize: px; weight: 700 }
                                    color: ed.inks[ed.ink][0]
                                    // sin dejar pasar la tecla: Intro con el editor guarda
                                    Keys.onReturnPressed: ed.finish()
                                    Keys.onEnterPressed: ed.finish()
                                    Keys.onEscapePressed: { text = ""; ed.finish(); }
                                    Rectangle { anchors.fill: parent; anchors.margins: -6 / hold.k; radius: 8 / hold.k; color: "transparent"; border.color: Col.t; border.width: 2 / hold.k }
                                }
                            }
                        }
                        // recorte: lo de fuera se oscurece
                        Item {
                            id: cut
                            readonly property var r: draw.op?.t === "crop" ? draw.op : ed.crop
                            readonly property real l: r ? Math.min(r.x1, r.x2) * hold.k : 0
                            readonly property real t: r ? Math.min(r.y1, r.y2) * hold.k : 0
                            readonly property real w: r ? Math.abs(r.x2 - r.x1) * hold.k : 0
                            readonly property real h: r ? Math.abs(r.y2 - r.y1) * hold.k : 0
                            anchors.fill: parent
                            visible: !!r && !ed.saving
                            component Dark: Rectangle { color: Qt.rgba(0, 0, 0, 0.62) }
                            Dark { width: parent.width; height: cut.t }
                            Dark { y: cut.t + cut.h; width: parent.width; height: parent.height - y }
                            Dark { y: cut.t; width: cut.l; height: cut.h }
                            Dark { x: cut.l + cut.w; y: cut.t; width: parent.width - x; height: cut.h }
                            Rectangle { x: cut.l; y: cut.t; width: cut.w; height: cut.h; color: "transparent"; border.width: 2; border.color: Col.p }
                            Repeater { model: ed.tool === "crop" ? 4 : 0; Rectangle { required property int index; x: cut.l + (index % 2 ? cut.w : 0) - 7; y: cut.t + (index > 1 ? cut.h : 0) - 7; width: 14; height: 14; radius: 7; color: Col.p } }
                        }
                        // marco de lo elegido
                        Rectangle {
                            readonly property Item it: ed.sel >= 0 ? rep.itemAt(ed.sel) : null
                            visible: !!it && !ed.saving
                            x: ((it?.x ?? 0) + draw.dx) * hold.k - 6; y: ((it?.y ?? 0) + draw.dy) * hold.k - 6
                            width: (it?.width ?? 0) * hold.k + 12; height: (it?.height ?? 0) * hold.k + 12
                            radius: 12; color: "transparent"; border.width: 2; border.color: Col.t
                        }
                        MouseArea {
                            id: draw
                            property var op: null
                            property real dx: 0
                            property real dy: 0
                            property point from
                            property bool moving: false
                            property var keep: null     // el recorte que se arrastra entero
                            anchors.fill: parent
                            anchors.margins: -12        // se puede empezar un poco fuera del borde
                            hoverEnabled: true
                            cursorShape: ed.tool === "text" ? Qt.IBeamCursor : Qt.CrossCursor
                            function p(m) { return Qt.point(Math.max(0, Math.min(ed.iw, (m.x - 12) / hold.k)), Math.max(0, Math.min(ed.ih, (m.y - 12) / hold.k))); }
                            function hit(q) { for (let i = ed.ops.length - 1; i >= 0; i--) { const it = rep.itemAt(i); if (it?.free && q.x >= it.x && q.x <= it.x + it.width && q.y >= it.y && q.y <= it.y + it.height) return i; } return -1; }
                            onPressed: m => {
                                const q = p(m), t = ed.tool, was = typing.visible;
                                ed.finish();
                                ed.forceActiveFocus();
                                from = q; moving = false; dx = 0; dy = 0; keep = null;
                                const c = String(ed.inks[ed.ink][0]);
                                if (t === "text" || t === "stk") {
                                    ed.sel = hit(q);
                                    if (ed.sel >= 0) { moving = true; return; }
                                    if (was) return;
                                    if (t === "text") { typing.px = ed.unit * [20, 32, 48][ed.size]; typing.x = q.x; typing.y = q.y - typing.px * 0.6; typing.text = ""; typing.visible = true; Qt.callLater(typing.forceActiveFocus); }
                                    else { const z = ed.unit * [44, 70, 110][ed.size]; ed.put([...ed.ops, { t: "stk", c: c, ink: String(ed.inks[ed.ink][1]), g: ed.stickers[ed.stk][0], shape: ed.stickers[ed.stk][1], x: q.x - z / 2, y: q.y - z / 2, size: z }]); ed.sel = ed.ops.length - 1; }
                                    return;
                                }
                                if (t === "crop" && ed.crop) {
                                    const r = ed.crop, near = 18 / hold.k, xs = [r.x1, r.x2], ys = [r.y1, r.y2];
                                    for (const i of [0, 1]) for (const j of [0, 1]) if (Math.hypot(q.x - xs[i], q.y - ys[j]) < near) { op = { t: "crop", x1: xs[1 - i], y1: ys[1 - j], x2: xs[i], y2: ys[j] }; return; }
                                    if (q.x > r.x1 && q.x < r.x2 && q.y > r.y1 && q.y < r.y2) { keep = r; op = r; return; }
                                }
                                if (t === "pen" || t === "marker") op = { t: t, c: c, w: Math.max(2, ed.unit * (t === "pen" ? [5, 9, 16] : [20, 34, 52])[ed.size]), pts: [[q.x, q.y]] };
                                else op = { t: t, c: c, w: t === "pix" || t === "blur" ? Math.max(8, ed.unit * [9, 14, 24][ed.size]) : Math.max(2, ed.unit * [4, 7, 12][ed.size]), x1: q.x, y1: q.y, x2: q.x, y2: q.y };
                            }
                            onPositionChanged: m => {
                                if (!pressed) return;
                                const q = p(m);
                                if (moving) { dx = q.x - from.x; dy = q.y - from.y; return; }
                                if (keep) { const w = keep.x2 - keep.x1, h = keep.y2 - keep.y1, x = Math.max(0, Math.min(ed.iw - w, keep.x1 + q.x - from.x)), y = Math.max(0, Math.min(ed.ih - h, keep.y1 + q.y - from.y)); op = { t: "crop", x1: x, y1: y, x2: x + w, y2: y + h }; return; }
                                if (!op) return;
                                if (op.pts) { const l = op.pts[op.pts.length - 1]; if (Math.hypot(q.x - l[0], q.y - l[1]) * hold.k >= 2) op = Object.assign({}, op, { pts: [...op.pts, [q.x, q.y]] }); return; }
                                let { x, y } = q;
                                if (m.modifiers & Qt.ShiftModifier) {      // recto o cuadrado
                                    const ax = x - op.x1, ay = y - op.y1;
                                    if (op.t === "line" || op.t === "arrow") { const a = Math.round(Math.atan2(ay, ax) / (Math.PI / 12)) * Math.PI / 12, n = Math.hypot(ax, ay); x = op.x1 + n * Math.cos(a); y = op.y1 + n * Math.sin(a); }
                                    else { const n = Math.min(Math.abs(ax), Math.abs(ay)); x = op.x1 + n * Math.sign(ax); y = op.y1 + n * Math.sign(ay); }
                                }
                                op = Object.assign({}, op, { x2: x, y2: y });
                            }
                            onReleased: {
                                if (moving) { moving = false; const a = dx, b = dy; dx = 0; dy = 0; if (Math.hypot(a, b) > 1) ed.put(ed.ops.map((o, i) => i === ed.sel ? Object.assign({}, o, { x: o.x + a, y: o.y + b }) : o)); return; }
                                let o = op;
                                op = null; keep = null;
                                if (!o) return;
                                if (!o.pts && Math.hypot(o.x2 - o.x1, o.y2 - o.y1) * hold.k < 5) { if (o.t === "crop") ed.put(ed.ops.filter(x => x.t !== "crop")); return; }
                                if (o.t === "crop") {
                                    o = { t: "crop", x1: Math.round(Math.min(o.x1, o.x2)), y1: Math.round(Math.min(o.y1, o.y2)), x2: Math.round(Math.max(o.x1, o.x2)), y2: Math.round(Math.max(o.y1, o.y2)) };
                                    if (o.x2 - o.x1 < 2 || o.y2 - o.y1 < 2) return;
                                    ed.put([...ed.ops.filter(x => x.t !== "crop"), o]);
                                } else ed.put([...ed.ops, o]);
                            }
                            onDoubleClicked: m => {
                                const i = hit(p(m)), o = ed.ops[i];
                                if (o?.t !== "text") return;
                                ed.sel = -1; moving = false;
                                ed.put(ed.ops.filter((_, k) => k !== i));
                                typing.px = o.size; typing.x = o.x; typing.y = o.y; typing.text = o.s; typing.visible = true;
                                Qt.callLater(typing.forceActiveFocus);
                            }
                            onWheel: w => {
                                const up = w.angleDelta.y > 0;
                                if (ed.sel < 0) { ed.size = Math.max(0, Math.min(2, ed.size + (up ? 1 : -1))); return; }
                                ed.put(ed.ops.map((o, i) => i === ed.sel ? Object.assign({}, o, { size: Math.max(8, o.size * (up ? 1.12 : 1 / 1.12)) }) : o));
                            }
                        }
                    }
                }
                function finish() {
                    if (!typing.visible) return;
                    const t = typing.text.trim();
                    typing.visible = false;
                    ed.forceActiveFocus();
                    if (t) put([...ops, { t: "text", c: String(inks[ink][0]), s: t, x: typing.x, y: typing.y, size: typing.px }]);
                }

                // ---- guardar y copiar
                function save() {
                    if (!ok || saving) return;
                    finish();
                    sel = -1; fault = ""; saving = true;
                    const r = crop;
                    if (r) { frame.width = r.x2 - r.x1; frame.height = r.y2 - r.y1; comp.x = -r.x1; comp.y = -r.y1; }
                    const w = frame.width, h = frame.height, tmp = Quickshell.env("XDG_RUNTIME_DIR") + "/mosaiku-edit.png";
                    const went = frame.grabToImage(g => {
                        frame.width = iw; frame.height = ih; comp.x = 0; comp.y = 0;
                        if (!g.saveToFile(tmp)) { failed(); return; }
                        store.exec(["sh", "-c", "b=${2%.*}; b=${b%_edit*}_edit; o=$b.png; n=2; while [ -e \"$o\" ]; do o=${b}$n.png; n=$((n + 1)); done; mv -- \"$1\" \"$o\" && { wl-copy --type image/png < \"$o\"; printf %s \"$o\"; }", "sh", tmp, s.file]);
                    }, Qt.size(w, h));
                    if (!went) failed();
                }
                function failed() { saving = false; fault = Tr.t("No se pudo guardar"); }
                Process {
                    id: store
                    stdout: StdioCollector { id: got }
                    onExited: code => { const f = got.text; if (code !== 0 || !f) { ed.failed(); return; } ed.saving = false; Ui.close(); s.saved(f); }
                }
                Btn {
                    anchors { right: parent.right; bottom: parent.bottom; margins: 20 }
                    implicitHeight: 52; pad: 22
                    kind: "filled"
                    icon: ed.fault ? "error" : "content_copy"
                    text: ed.saving ? Tr.t("Guardando…") : ed.fault || Tr.t("Copiar y guardar")
                    enabled: ed.ok && !ed.saving
                    onClicked: ed.save()
                }

                // ---- ¿descartar?
                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(0, 0, 0, 0.45)
                    visible: opacity > 0
                    opacity: ed.asking ? 1 : 0
                    z: 30
                    Behavior on opacity { AFade {} }
                    onVisibleChanged: if (visible) stay.forceActiveFocus(); else ed.forceActiveFocus()
                    MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: ed.asking = false }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 400; height: ask.height + 48
                        radius: Mat.on ? 24 : 32
                        color: Mat.on ? Col.mid : Col.high
                        Relief { h: Mat.slab }
                        MouseArea { anchors.fill: parent }
                        Column {
                            id: ask
                            x: 24; y: 24
                            width: parent.width - 48
                            spacing: 8
                            Tx { text: Tr.t("¿Cerrar sin guardar?"); size: 20; w: 700 }
                            Tx { text: Tr.t("Se pierde lo dibujado. La captura original sigue guardada."); width: parent.width; wrapMode: Text.WordWrap; color: Col.soft }
                            Item { width: 1; height: 8 }
                            Row {
                                anchors.right: parent.right
                                spacing: 8
                                Btn { id: lose; kind: "text"; text: Tr.t("Descartar"); KeyNavigation.tab: stay; KeyNavigation.backtab: stay; KeyNavigation.right: stay; onClicked: Ui.close() }
                                Btn { id: stay; kind: "filled"; KeyNavigation.tab: lose; KeyNavigation.backtab: lose; KeyNavigation.left: lose; text: Tr.t("Seguir editando"); onClicked: ed.asking = false }
                            }
                        }
                    }
                }
            }
        }
    }
}
