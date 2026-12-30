import QtQuick
import qs.core
import qs.ui

// ordenar la barra: arrastrar un módulo (o un grupo por su asa) entre zonas; sobre otro, se juntan
Column {
    id: ed
    property var page
    spacing: 4
    width: parent?.width ?? 600
    readonly property bool tight: width < 520
    readonly property var lay: Mods.lay
    readonly property var labels: ({ l: Tr.t("Izquierda"), c: Tr.t("Centro"), r: Tr.t("Derecha"), off: Tr.t("Sin usar") })

    // ---- arrastre
    property var items: []              // lo que se lleva
    property bool group: false
    property point at: Qt.point(0, 0)
    property var to: null
    readonly property bool busy: items.length > 0
    property string keep: ""            // módulo que recupera el foco al redibujar

    function box(i) { return i.mapToItem(ed, 0, 0, i.width, i.height); }
    function has(r, p, e) { return p.x >= r.x - e && p.x <= r.x + r.width + e && p.y >= r.y - e && p.y <= r.y + r.height + e; }
    // el primero que queda detrás del punto, leyendo por renglones
    function index(rects, p) { const i = rects.findIndex(r => p.y < r.y || (p.y <= r.y + r.height && p.x < r.x + r.width / 2)); return i < 0 ? rects.length : i; }
    function mark(rects, i, area) {
        const r = rects[i], q = rects[i - 1];
        // al final de un renglón la marca va tras el anterior, no al principio del siguiente
        if (r && (!q || Math.abs(q.y - r.y) < 4)) return Qt.rect(r.x - 4, r.y, 4, r.height);
        if (q) return Qt.rect(q.x + q.width, q.y, 4, q.height);
        return Qt.rect(area.x, area.y, 4, 40);
    }
    function target(p) {
        for (let n = 0; n < 4; n++) {
            const zi = zs.itemAt(n), zr = box(zi), z = zi.modelData, area = box(zi.area);
            if (!has(zr, p, 2)) continue;
            if (z === "off") { const cs = zi.chips().map(box), i = index(cs, p); return { z: z, i: i, zone: z, mark: mark(cs, i, area) }; }
            const gs = zi.groups(), rs = gs.map(box);
            for (let g = 0; g < gs.length; g++) {
                if (!has(rs[g], p, 0)) continue;
                if (p.x < rs[g].x + 9) return { z: z, g: g, zone: z, fresh: true, mark: mark(rs, g, area) };
                if (p.x > rs[g].x + rs[g].width - 9) return { z: z, g: g + 1, zone: z, fresh: true, mark: Qt.rect(rs[g].x + rs[g].width, rs[g].y, 4, rs[g].height) };
                const cs = gs[g].chips().map(box), i = index(cs, p);
                return { z: z, g: g, i: i, join: true, zone: z, hot: z + g, mark: mark(cs, i, area) };
            }
            const g = index(rs, p);
            return { z: z, g: g, zone: z, fresh: true, mark: mark(rs, g, area) };
        }
        return null;
    }
    function move(p) { at = p; to = target(p); }
    function drop() {
        const t = to, w = items, whole = group;
        stop();
        if (!t) return;
        // un grupo soltado sobre sí mismo se queda como está
        if (whole && t.join && Mods.lay[t.z][t.g].includes(w[0])) return;
        keep = w[0];
        Qt.callLater(Mods.save, Mods.put(w, t));
    }
    function stop() { items = []; to = null; }
    function set(l, k) { if (!l) return; keep = k ?? ""; Qt.callLater(Mods.save, l); }

    // cerca de un borde, la página se desplaza sola
    Timer {
        interval: 16; repeat: true
        running: ed.busy && ed.page
        onTriggered: {
            const y = ed.mapToItem(ed.page, ed.at).y, d = y < 40 ? -8 : y > ed.page.height - 40 ? 8 : 0, was = ed.page.contentY;
            if (!d) return;
            ed.page.contentY = Math.max(0, Math.min(Math.max(0, ed.page.contentHeight - ed.page.height), was + d));
            if (ed.page.contentY !== was) ed.move(Qt.point(ed.at.x, ed.at.y + ed.page.contentY - was));
        }
    }

    component Grip: MouseArea {
        id: gr
        property var what: []
        property bool whole: false
        signal tapped()
        property point from
        property bool go: false
        anchors.fill: parent
        preventStealing: true
        hoverEnabled: true
        cursorShape: go ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        onPressed: m => { from = Qt.point(m.x, m.y); go = false; }
        onPositionChanged: m => {
            if (!pressed) return;
            if (!go && Math.hypot(m.x - from.x, m.y - from.y) < 6) return;
            if (!go) { go = true; ed.group = whole; ed.items = what; }
            if (ed.busy) ed.move(mapToItem(ed, m.x, m.y));
        }
        onReleased: { if (go && ed.busy) ed.drop(); else if (!go) tapped(); go = false; }
        onCanceled: { go = false; ed.stop(); }
    }
    component Piece: Rectangle {
        id: pc
        property string k
        property bool used: true
        width: Math.min(tx.implicitWidth + 24, ed.width - 40); height: 34
        radius: Mat.raw ? height / 2 : Mat.on ? 11 : used ? 17 : 9
        Relief { on: pc.used; h: 2 }
        color: used ? Col.sc : "transparent"
        border.width: used ? 0 : 1; border.color: Col.line
        opacity: ed.items.includes(k) ? 0.3 : 1
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: tx.text
        Component.onCompleted: if (ed.keep === k) { ed.keep = ""; forceActiveFocus(); if (!Mo.off) pop.start(); }
        AFast { id: pop; target: pc; property: "scale"; from: 0.8; to: 1 }
        Keys.onPressed: e => {
            const d = ({ [Qt.Key_Left]: "left", [Qt.Key_Right]: "right", [Qt.Key_Up]: "up", [Qt.Key_Down]: "down", [Qt.Key_Delete]: "del", [Qt.Key_Backspace]: "del" })[e.key];
            if (d) { ed.set(Mods.step(k, d), k); e.accepted = true; }
            else if (e.key === Qt.Key_Escape && ed.busy) { ed.stop(); e.accepted = true; }
            else if (!used && [Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(e.key)) { add(); e.accepted = true; }
        }
        function add() { ed.set(Mods.put([k], { z: "r", g: Mods.lay.r.length }), k); }
        Rectangle { anchors.fill: parent; radius: parent.radius; color: Col.on; opacity: gp.containsMouse ? 0.08 : 0 }
        Rectangle { anchors.fill: parent; radius: parent.radius; color: "transparent"; border.width: 3; border.color: Col.t; visible: pc.activeFocus }
        Tx { id: tx; anchors.centerIn: parent; width: Math.min(implicitWidth, pc.width - 16); text: Mods.name(pc.k); size: 14; w: 500; color: pc.used ? Col.inkSc : Col.on }
        Grip { id: gp; what: [pc.k]; onTapped: { pc.forceActiveFocus(); if (!pc.used) pc.add(); } }
    }

    Repeater {
        id: zs
        model: Mods.zones
        Rectangle {
            id: zn
            required property string modelData
            required property int index
            readonly property bool off: modelData === "off"
            readonly property bool hot: ed.to?.zone === modelData
            readonly property alias area: fl
            function groups() { const o = []; for (let i = 0; i < gs.count; i++) o.push(gs.itemAt(i)); return o; }
            function chips() { const o = []; for (let i = 0; i < loose.count; i++) o.push(loose.itemAt(i)); return o; }
            width: ed.width
            height: ed.tight ? fl.height + 52 : Math.max(64, fl.height + 20)
            radius: Mat.on ? 18 : hot ? 30 : 20
            Dent {}
            color: hot ? Col.top : Col.high
            Behavior on radius { AFast {} }
            Behavior on color { ATint {} }
            Tx { x: 16; y: ed.tight ? 10 : 0; height: ed.tight ? implicitHeight : parent.height; width: 88; text: ed.labels[zn.modelData]; w: 700; color: Col.pi }
            Flow {
                id: fl
                x: ed.tight ? 12 : 112; y: ed.tight ? 40 : (parent.height - height) / 2
                width: parent.width - x - 14
                spacing: 8
                Repeater {
                    id: gs
                    model: zn.off ? [] : ed.lay[zn.modelData]
                    Rectangle {
                        id: g
                        required property var modelData
                        required property int index
                        readonly property bool many: modelData.length > 1
                        readonly property bool next: index < gs.count - 1
                        function chips() { const o = []; for (let i = 0; i < ch.count; i++) o.push(ch.itemAt(i)); return o; }
                        property real natural: 0
                        function measure() { let w = 0; for (const c of chips()) w += (c?.width ?? 0) + 3; natural = w - 3 + (many ? 66 : next ? 33 : 0); }
                        width: Math.min(fl.width, natural + 8)
                        height: gf.height + 8
                        radius: Mat.on ? 15 : 21
                        color: ed.to?.hot === zn.modelData + index ? Col.pc : Mat.on ? Col.mid : Col.low
                        border.width: many ? 2 : 0; border.color: Mat.on ? Col.thin : Col.p
                        Behavior on color { ATint {} }
                        Flow {
                            id: gf
                            x: 4; y: 4; width: parent.width - 8; spacing: 3
                            Tool { visible: g.many; icon: "drag_indicator"; tip: Tr.t("Mover el grupo"); Grip { what: g.modelData; whole: true } }
                            Repeater { id: ch; model: g.modelData; onItemAdded: (i, o) => { o.widthChanged.connect(g.measure); g.measure(); } Piece { required property string modelData; k: modelData } }
                            Tool { visible: g.many; icon: "link_off"; tip: Tr.t("Separar el grupo"); press: true; onClicked: ed.set(Mods.split(zn.modelData, g.index), g.modelData[0]) }
                            Tool { visible: !g.many && g.next; icon: "add_link"; tip: Tr.t("Unir con el siguiente"); press: true; onClicked: ed.set(Mods.join(zn.modelData, g.index), g.modelData[0]) }
                        }
                    }
                }
                Repeater { id: loose; model: zn.off ? ed.lay.off[0] : []; Piece { required property string modelData; k: modelData; used: false } }
                Tx { visible: (zn.off ? loose.count : gs.count) === 0; height: 42; text: zn.off ? Tr.t("Todos los módulos están en la barra") : Tr.t("Suelta aquí un módulo"); color: Col.line; size: 14 }
            }
        }
    }
    component Tool: Rectangle {
        id: tl
        property string icon
        property string tip
        property bool press: false
        signal clicked()
        width: 30; height: 34; radius: 12
        color: ta.containsMouse ? Col.top : "transparent"
        activeFocusOnTab: press
        Accessible.role: Accessible.Button
        Accessible.name: tip
        Keys.onReturnPressed: if (press) clicked()
        Keys.onSpacePressed: if (press) clicked()
        Rectangle { anchors.fill: parent; radius: parent.radius; color: "transparent"; border.width: 3; border.color: Col.t; visible: tl.activeFocus }
        Ic { anchors.centerIn: parent; name: tl.icon; size: 18; color: Col.soft }
        MouseArea { id: ta; anchors.fill: parent; enabled: tl.press; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tl.clicked() }
    }

    // la marca de dónde cae y lo que se lleva en la mano
    Item {
        width: 1; height: 1; z: 80      // con tamaño cero, la columna no lo dibuja
        Rectangle { visible: ed.busy && ed.to !== null; readonly property rect r: ed.to?.mark ?? Qt.rect(0, 0, 0, 0); x: r.x; y: r.y - parent.y; width: 4; height: r.height; radius: 2; color: ed.to?.fresh ? Col.p : Col.t }
        Rectangle {
            visible: ed.busy
            width: gt.width + 28; height: 38; radius: Mat.on ? 12 : 19
            Relief {}
            // algo por debajo del puntero, para no tapar la marca
            x: Math.max(0, Math.min(ed.width - width, ed.at.x - width / 2)); y: ed.at.y + 14 - parent.y
            color: Col.p
            scale: 1.06
            Tx { id: gt; anchors.centerIn: parent; width: Math.min(implicitWidth, 420); text: ed.items.map(Mods.name).join("  ·  "); size: 14; w: 600; color: Col.inkP }
        }
    }
}
