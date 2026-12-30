import QtQuick
import Quickshell
import qs.core
import qs.ui

// pantallas: se prepara todo aquí y se prueba de una vez; hasta confirmarlo no se guarda nada
Page {
    id: pg
    property var mons: []               // lo que dice «mosaiku monitors»
    property var draft: ({})            // nombre -> { enabled, w, h, rate, x, y, scale, transform, vrr, hdr, sdr }
    property string sel: ""
    readonly property var m: mons.find(o => o.name === sel) ?? null
    readonly property var d: draft[sel] ?? null
    readonly property bool changed: mons.some(o => JSON.stringify(draft[o.name]) !== JSON.stringify(first(o)))
    readonly property var lit: mons.filter(o => draft[o.name]?.enabled)

    Ask { id: ask; args: ["monitors"]; onGot: j => pg.take(j) }
    function again() { ask.args = []; ask.args = ["monitors"]; }
    Timer { id: late; interval: 900; onTriggered: pg.again() }
    Connections { target: Quickshell; function onScreensChanged() { if (!Act.trial) late.restart(); } }
    Connections { target: Act; function onTrialEnded() { late.restart(); } }

    function first(o) {
        const s = Cfg.d.monitors[o.name] ?? {};
        return { enabled: o.enabled, w: o.width, h: o.height, rate: rates(o, o.width, o.height).find(r => Math.abs(r - o.rate) < 0.06) ?? o.rate, x: o.x, y: o.y, scale: o.scale, transform: o.transform, vrr: s.vrr ?? "games", hdr: o.hdr, sdr: s.sdr ?? 40 };
    }
    function take(j) {
        if (Act.trial) return;
        mons = j;
        draft = Act.obj(j.map(o => [o.name, first(o)]));
        if (!j.some(o => o.name === sel)) sel = j[0]?.name ?? "";
    }
    function modes(o) { return o.modes.map(t => t.match(/^(\d+)x(\d+)@([\d.]+)/)).filter(x => x).map(x => [+x[1], +x[2], +x[3]]); }
    function rates(o, w, h) { return [...new Set(modes(o).filter(x => x[0] === w && x[1] === h).map(x => x[2]))].sort((a, b) => b - a); }
    function sizes(o) { return [...new Set(modes(o).map(x => x[0] + "x" + x[1]))].map(s => s.split("x").map(Number)).sort((a, b) => b[0] * b[1] - a[0] * a[1]); }
    // Hyprland solo acepta escalas que dan un tamaño entero
    function scales(w, h) { return [100, 120, 125, 400 / 3, 150, 160, 500 / 3, 180, 187.5, 200, 225, 250, 300].map(p => Math.round(p * 1.2) / 120).filter(s => { const a = w / s, b = h / s; return Math.abs(a - Math.round(a)) < 0.001 && Math.abs(b - Math.round(b)) < 0.001 && a >= 640 && b >= 360; }).map(s => Math.round(s * 1e6) / 1e6); }
    function size(t) { const r = t.transform % 2 === 1; return [Math.round((r ? t.h : t.w) / t.scale), Math.round((r ? t.w : t.h) / t.scale)]; }

    // cambia el elegido; si cambia de tamaño, los de su derecha y los de debajo se corren lo mismo
    function put(o) {
        const n = JSON.parse(JSON.stringify(draft)), t = n[sel], was = size(t);
        Object.assign(t, o);
        const now = size(t);
        for (const k in n) if (k !== sel && n[k].enabled) { if (n[k].x >= t.x + was[0]) n[k].x += now[0] - was[0]; if (n[k].y >= t.y + was[1]) n[k].y += now[1] - was[1]; }
        draft = zero(n);
    }
    function zero(n) {
        const on = Object.values(n).filter(t => t.enabled);
        if (!on.length) return n;
        const x = Math.min(...on.map(t => t.x)), y = Math.min(...on.map(t => t.y));
        for (const t of on) { t.x -= x; t.y -= y; }
        return n;
    }
    function hits(a, as, b, bs) { return a[0] < b.x + bs[0] && a[0] + as[0] > b.x && a[1] < b.y + bs[1] && a[1] + as[1] > b.y; }
    // deja un monitor pegado a otro, en el hueco más cercano a donde se suelta
    function dock(name, x, y) {
        const n = JSON.parse(JSON.stringify(draft)), t = n[name], s = size(t), rest = Object.keys(n).filter(k => k !== name && n[k].enabled).map(k => n[k]);
        if (!rest.length) return;
        let best = null;
        for (const o of rest) {
            const z = size(o), snap = (v, list, lo, hi) => { v = Math.max(lo, Math.min(hi, v)); const c = list.find(q => Math.abs(q - v) < 90); return Math.round(c ?? v); };
            const ys = snap(y, [o.y, o.y + z[1] - s[1], o.y + (z[1] - s[1]) / 2], o.y - s[1] + 60, o.y + z[1] - 60), xs = snap(x, [o.x, o.x + z[0] - s[0], o.x + (z[0] - s[0]) / 2], o.x - s[0] + 60, o.x + z[0] - 60);
            for (const c of [[o.x + z[0], ys], [o.x - s[0], ys], [xs, o.y + z[1]], [xs, o.y - s[1]]]) {
                if (rest.some(r => hits(c, s, r, size(r)))) continue;
                const far = Math.hypot(c[0] - x, c[1] - y);
                if (!best || far < best[2]) best = [c[0], c[1], far];
            }
        }
        if (!best) return;
        t.x = best[0]; t.y = best[1];
        draft = zero(n);
    }
    function flip(on) {
        const n = JSON.parse(JSON.stringify(draft)), t = n[sel];
        t.enabled = on;
        if (on) { const r = Object.keys(n).filter(k => k !== sel && n[k].enabled).map(k => n[k]); t.x = Math.max(0, ...r.map(o => o.x + size(o)[0])); t.y = 0; if (!t.scale) t.scale = 1; if (!t.w) { const z = sizes(m)[0]; if (z) { t.w = z[0]; t.h = z[1]; t.rate = rates(m, z[0], z[1])[0]; } } }
        draft = zero(n);
    }
    function apply() {
        Act.tryMonitors(Act.obj(mons.map(o => {
            const t = draft[o.name];
            return [o.name, t.enabled ? { enabled: true, mode: t.w + "x" + t.h + "@" + t.rate, position: t.x + "x" + t.y, scale: t.scale, transform: t.transform, vrr: t.vrr, hdr: t.hdr, sdr: t.sdr } : { enabled: false }];
        })));
    }

    Note { visible: !Act.ours; text: Tr.t("Hyprland usa tu propia configuración: podrás probar los cambios, pero al reiniciar volverá lo que diga ella.") }
    Note { visible: Act.trialError !== ""; bad: true; icon: "error"; text: Tr.t("No se pudo: %1", Act.trialError) }

    // ---- el mapa
    Rectangle {
        id: map
        width: parent.width; height: pg.tight ? 190 : 240
        radius: Mat.on ? 20 : 28
        color: Col.high
        Dent {}
        readonly property var all: pg.lit.map(o => { const t = pg.draft[o.name], s = pg.size(t); return [t.x, t.y, t.x + s[0], t.y + s[1]]; })
        readonly property real mw: Math.max(1, ...all.map(a => a[2]))
        readonly property real mh: Math.max(1, ...all.map(a => a[3]))
        property real k: Math.min((width - 48) / mw, (height - 48) / mh, 0.13)
        Tx { visible: !pg.mons.length; anchors.centerIn: parent; color: Col.soft; text: Tr.t("Preguntando a Hyprland…") }
        Repeater {
            model: pg.lit.map(o => o.name)
            Rectangle {
                id: b
                required property string modelData
                required property int index
                readonly property var t: pg.draft[modelData] ?? { x: 0, y: 0, w: 1, h: 1, scale: 1, transform: 0 }
                readonly property var s: pg.size(t)
                readonly property bool on: pg.sel === modelData
                readonly property real ox: (map.width - map.mw * map.k) / 2
                readonly property real oy: (map.height - map.mh * map.k) / 2
                x: ox + t.x * map.k; y: oy + t.y * map.k
                width: s[0] * map.k - 4; height: s[1] * map.k - 4
                z: ba.pressed ? 2 : 1
                radius: Math.min(on && !Mat.on ? 32 : 18, height / 3)
                Relief { h: 0 }
                color: on ? Col.p : Col.sc
                clip: true
                Behavior on x { enabled: !ba.pressed; AMed {} }
                Behavior on y { enabled: !ba.pressed; AMed {} }
                Behavior on radius { AFast {} }
                Behavior on color { ATint {} }
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: modelData
                onActiveFocusChanged: if (activeFocus) pg.sel = modelData
                Keys.onPressed: e => {
                    const v = ({ [Qt.Key_Left]: [-1, 0], [Qt.Key_Right]: [1, 0], [Qt.Key_Up]: [0, -1], [Qt.Key_Down]: [0, 1] })[e.key];
                    if (!v || pg.lit.length < 2) return;
                    const o = pg.draft[pg.lit.find(q => q.name !== modelData).name];
                    pg.dock(modelData, v[0] ? v[0] * 99999 : o.x, v[1] ? v[1] * 99999 : o.y);
                    e.accepted = true;
                }
                Rectangle { anchors.fill: parent; radius: parent.radius; color: "transparent"; border.width: 3; border.color: Col.t; visible: b.activeFocus }
                Column {
                    anchors.centerIn: parent
                    width: parent.width - 12
                    Tx { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: b.index + 1; size: 26; w: 700; color: b.on ? Col.inkP : Col.inkSc }
                    Tx { visible: b.height > 74; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: b.modelData; size: 14; w: 600; color: b.on ? Col.inkP : Col.inkSc }
                    Tx { visible: b.height > 96; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: b.t.w + "×" + b.t.h + " · " + Math.round(b.t.rate) + " Hz"; size: 12; color: b.on ? Col.inkP : Col.inkSc }
                    Tx { visible: b.height > 112 && text !== ""; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: [b.t.hdr ? "HDR" : "", (pg.mons.find(o => o.name === b.modelData)?.can_vrr && b.t.vrr !== "off") ? "VRR" : ""].filter(q => q).join(" · "); size: 12; w: 700; color: b.on ? Col.inkP : Col.inkSc }
                }
                MouseArea {
                    id: ba
                    property point from
                    property point was
                    property bool go: false
                    anchors.fill: parent
                    preventStealing: true
                    cursorShape: go ? Qt.ClosedHandCursor : pg.lit.length > 1 ? Qt.OpenHandCursor : Qt.PointingHandCursor
                    onGoChanged: map.z = go ? 5 : 0
                    onPressed: m => { pg.sel = b.modelData; from = mapToItem(map, m.x, m.y); was = Qt.point(b.x, b.y); go = false; }
                    onPositionChanged: m => {
                        const p = mapToItem(map, m.x, m.y);
                        if (!pressed || pg.lit.length < 2 || !go && Math.hypot(p.x - from.x, p.y - from.y) < 6) return;
                        go = true;
                        b.x = was.x + p.x - from.x; b.y = was.y + p.y - from.y;
                    }
                    onReleased: { if (go) { const px = (b.x - b.ox) / map.k, py = (b.y - b.oy) / map.k; pg.dock(b.modelData, px, py); } settle(); b.forceActiveFocus(); }
                    onCanceled: settle()
                    function settle() { go = false; b.x = Qt.binding(() => b.ox + b.t.x * map.k); b.y = Qt.binding(() => b.oy + b.t.y * map.k); }
                }
            }
        }
    }
    Tx { visible: pg.lit.length > 1; width: parent.width; size: 13; color: Col.soft; wrapMode: Text.WordWrap; leftPadding: 4; text: Tr.t("Arrastra una pantalla para colocarla junto a otra, o usa las flechas.") }
    Flow {
        visible: pg.mons.length > 1
        width: parent.width; spacing: 6
        Repeater { model: pg.mons; Chip { required property var modelData; text: modelData.name + (pg.draft[modelData.name]?.enabled ? "" : " · " + Tr.t("apagada")); icon: "desktop_windows"; on: pg.sel === modelData.name; onClicked: pg.sel = modelData.name } }
    }

    // ---- el elegido
    Loader {
        width: parent.width
        active: pg.m !== null && pg.d !== null
        visible: active
        sourceComponent: Column {
            spacing: 12
            Head { text: pg.m.label === pg.m.name ? pg.m.name : pg.m.label + " (" + pg.m.name + ")"; width: parent.width }
            LGroup {
                width: parent.width
                OptSw { visible: pg.mons.length > 1; title: Tr.t("Usar esta pantalla"); sub: on && pg.lit.length === 1 ? Tr.t("Es la única encendida") : ""; on: pg.d.enabled; enabled: !on || pg.lit.length > 1; opacity: enabled ? 1 : 0.7; onFlipped: v => pg.flip(v) }
                Opt {
                    visible: pg.d.enabled
                    title: Tr.t("Resolución")
                    readonly property var list: pg.sizes(pg.m)
                    Pick { tip: Tr.t("Resolución"); options: parent.parent.list.map((s, i) => ({ v: s[0] + "x" + s[1], t: s[0] + " × " + s[1], s: i === 0 ? Tr.t("La mayor que admite") : "" })); value: pg.d.w + "x" + pg.d.h; text: pg.d.w + " × " + pg.d.h; onPick: v => { const [w, h] = v.split("x").map(Number), sc = pg.scales(w, h); pg.put({ w: w, h: h, rate: pg.rates(pg.m, w, h)[0] ?? 60, scale: sc.includes(pg.d.scale) ? pg.d.scale : 1 }); } }
                }
                Opt {
                    visible: pg.d.enabled
                    title: Tr.t("Frecuencia")
                    readonly property var list: { const l = pg.rates(pg.m, pg.d.w, pg.d.h); return (l.length ? l : [pg.d.rate]).map(r => ({ v: r, t: (Math.abs(r - Math.round(r)) < 0.02 ? Math.round(r) : r.toFixed(2)) + " Hz" })); }
                    Seg { visible: parent.parent.list.length <= 4; h: 34; options: visible ? parent.parent.list : []; value: pg.d.rate; onPick: v => pg.put({ rate: v }) }
                    Pick { visible: parent.parent.list.length > 4; tip: Tr.t("Frecuencia"); options: parent.parent.list; value: pg.d.rate; onPick: v => pg.put({ rate: v }) }
                }
                Opt {
                    visible: pg.d.enabled
                    title: Tr.t("Escala"); sub: Tr.t("El tamaño de todo")
                    Pick { tip: Tr.t("Escala"); options: [...new Set([...pg.scales(pg.d.w, pg.d.h), pg.d.scale])].sort((a, b) => a - b).map(s => ({ v: s, t: Math.round(s * 100) + " %", s: Tr.t("como %1 × %2", Math.round(pg.d.w / s), Math.round(pg.d.h / s)) })); value: pg.d.scale; text: Math.round(pg.d.scale * 100) + " %"; onPick: v => pg.put({ scale: v }) }
                }
                Opt { visible: pg.d.enabled; title: Tr.t("Girar"); Seg { h: 34; options: [{ v: 0, t: "0°" }, { v: 1, t: "90°" }, { v: 2, t: "180°" }, { v: 3, t: "270°" }]; value: pg.d.transform; onPick: v => pg.put({ transform: v }) } }
            }
            LGroup {
                visible: pg.d.enabled
                width: parent.width
                OptSw { visible: pg.m.can_hdr; title: Tr.t("HDR"); sub: Tr.t("Más brillo y color en juegos y vídeos compatibles"); on: pg.d.hdr; onFlipped: v => pg.put({ hdr: v }) }
                Opt { visible: !pg.m.can_hdr; title: Tr.t("HDR"); sub: Tr.t("Este monitor no lo admite"); Tx { text: Tr.t("No disponible"); color: Col.soft } }
                Opt { id: sdr; visible: pg.m.can_hdr && pg.d.hdr; title: Tr.t("Brillo del contenido normal"); sub: Tr.t("Para que el escritorio no se vea apagado"); Slid { width: sdr.roomy ? 280 : sdr.inner; wheel: false; tip: sdr.title; value: pg.d.sdr / 100; onDone: v => pg.put({ sdr: Math.round(v * 100) }) } }
                Opt { visible: pg.m.can_vrr; title: Tr.t("Refresco variable (VRR)"); sub: Tr.t("Evita cortes en la imagen al jugar"); Seg { h: 34; options: [{ v: "off", t: Tr.t("Apagado") }, { v: "games", t: Tr.t("En juegos") }, { v: "on", t: Tr.t("Siempre") }]; value: pg.d.vrr; onPick: v => pg.put({ vrr: v }) } }
                Opt { visible: !pg.m.can_vrr; title: Tr.t("Refresco variable (VRR)"); sub: Tr.t("Este monitor no lo admite"); Tx { text: Tr.t("No disponible"); color: Col.soft } }
            }
        }
    }
    Row {
        anchors.right: parent.right
        spacing: 8
        Btn { visible: pg.changed; kind: "text"; text: Tr.t("Descartar"); onClicked: pg.take(pg.mons) }
        Btn { kind: "filled"; text: Tr.t("Probar cambios"); enabled: pg.changed && !Act.trial; onClicked: pg.apply() }
    }
}
