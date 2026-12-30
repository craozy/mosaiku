import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.ui
import qs.desk
import qs.services

// la pestaña «Crear» del selector: sortea fondos y los enseña montándose. keep() saca la imagen quieta, a la medida de la pantalla
Item {
    id: k
    property bool light: false
    property string style: Cfg.d.wall_make.style
    property string pal: Cfg.d.wall_make.pal
    property int seed: Cfg.d.wall_make.seed
    property real size: Cfg.d.wall_make.size
    property bool live: Cfg.d.wall_make.live
    property var past: []
    // lo guardado puede ser de otro material
    Component.onCompleted: { Walls.scanScenes(); if (!styles.some(s => s.v === style)) { style = styles[0].v; live = false; } if (!pals.some(p => p.v === pal)) pal = pals[1].v; show(); }
    readonly property string mat: Cfg.d.material
    // recién hecha: se enseña montándose
    function show() { const n = Walls.sceneNew; if (n && Walls.scenes.some(e => e.id === n)) { Walls.sceneNew = ""; put({ style: n, live: true }); } }
    Connections { target: Walls; function onSceneNewChanged() { k.show(); } }
    readonly property var styles: [...(mat === "relief" ? [{ v: "losas", t: Tr.t("Losas") }, { v: "lomas", t: Tr.t("Lomas") }, { v: "rieles", t: Tr.t("Rieles") }]
        : mat === "brutal" ? [{ v: "azulejos", t: Tr.t("Azulejos") }, { v: "rayos", t: Tr.t("Rayos") }, { v: "ondas", t: Tr.t("Ondas") }]
        : [{ v: "teselas", t: Tr.t("Teselas") }, { v: "dunas", t: Tr.t("Dunas") }, { v: "cintas", t: Tr.t("Cintas") }, { v: "ciudad", t: Tr.t("Ciudad"), s: true }, { v: "aurora", t: Tr.t("Aurora"), s: true }, { v: "mar", t: Tr.t("Mar"), s: true }, { v: "bosque", t: Tr.t("Bosque"), s: true }]),
        ...Walls.scenes.filter(e => (e.material ?? "flat") === mat).map(e => ({ v: e.id, t: Tr.cap(e.text), s: true, shader: e.shader }))]
    readonly property var kind: styles.find(s => s.v === style) ?? styles[0]
    // fondo, hondo, medio, principal, acento y luz
    // en relieve: arcilla, sus dos sombras, acento, coral y grafito. En brutal: cinco colores planos y la tinta. Los de día, en `d`
    function clay(id, t, p, q) { return { v: id, t: t, c: ["#2b2b2c", "#3d3d3e", "#5a5856", mix(p, "#000000", 0.28), mix(q, "#000000", 0.14), "#e8dccd"], d: ["#f4e8dc", "#e2d2c0", "#b9a58e", p, q, "#4b4b4c"] }; }
    function ink(id, t, d, c) { return { v: id, t: t, c: [...c, "#151217"], d: [...d, "#151217"] }; }
    readonly property var pals: mat === "relief" ? [clay("tema", Tr.t("Tu tema"), hex(Col.p), hex(Col.t)), clay("menta", Tr.t("Menta"), "#5cc07e", "#e2604f"), clay("mar", Tr.t("Mar"), "#56b8bb", "#e2604f"), clay("cielo", Tr.t("Cielo"), "#7ba7ea", "#eab23f"), clay("ambar", Tr.t("Ámbar"), "#eab23f", "#e2604f"), clay("lavanda", Tr.t("Lavanda"), "#a48be0", "#ef9a7a"), clay("arcilla", Tr.t("Arcilla"), "#d98a63", "#6d9a8a")]
        : mat === "brutal" ? [ink("tema", Tr.t("Tu tema"), [hex(Col.p), "#fffdf6", ...[0, 1, 2].map(i => String(Col.j["paint_" + i] ?? "#ffd93d"))], ["#1d1824", hex(Col.p), ...[0, 1, 2].map(i => String(Col.j["paint_" + i] ?? "#7d2a6c"))]),
            ink("fiesta", Tr.t("Fiesta"), ["#a78bf5", "#ffd93d", "#ff9fe0", "#7fd0fa", "#ff6b57"], ["#33246b", "#ffd93d", "#7d2a6c", "#14567c", "#ff6b57"]), ink("citrico", Tr.t("Cítrico"), ["#c3ee5f", "#ffd93d", "#ffb454", "#fffdf6", "#6fdc8c"], ["#2f420c", "#ffd93d", "#7a4306", "#144a28", "#c3ee5f"]),
            ink("chicle", Tr.t("Chicle"), ["#ff9fe0", "#ffd93d", "#a78bf5", "#fffdf6", "#ff6b57"], ["#5a1c4e", "#ffd93d", "#33246b", "#a78bf5", "#ff9fe0"]), ink("pileta", Tr.t("Pileta"), ["#7fd0fa", "#ffd93d", "#6fdc8c", "#fffdf6", "#ff8674"], ["#123e57", "#ffd93d", "#144a28", "#7fd0fa", "#ff8674"]),
            ink("diario", Tr.t("Diario"), ["#fffdf6", "#ff6b57", "#d9d3de", "#ffd93d", "#b9b0c1"], ["#241f2c", "#ff6b57", "#4a4256", "#ffd93d", "#6a6376"])] : [
        { v: "tema", t: Tr.t("Tu tema"), c: [Col.bg, Col.sc, Col.pc, Col.p, Col.t, Col.on].map(hex) },
        { v: "violeta", t: Tr.t("Amanecer"), c: ["#15132b", "#2f2b66", "#6d5bb0", "#ef8a74", "#ffc58a", "#fff1d6"] },
        { v: "bosque", t: Tr.t("Bosque"), c: ["#0c1a16", "#17382f", "#2f7360", "#7fc7a4", "#f0b65a", "#f3f0d8"] },
        { v: "coral", t: Tr.t("Coral"), c: ["#231014", "#5a1f2b", "#b3404a", "#ff8f78", "#5fb8b0", "#ffe9dc"] },
        { v: "oceano", t: Tr.t("Océano"), c: ["#071826", "#0f3a57", "#1f6f9c", "#6cc3e8", "#ff9f6b", "#eaf6fb"] },
        { v: "ciruela", t: Tr.t("Ciruela"), c: ["#1d0f22", "#46205a", "#8a4aa3", "#e39ad8", "#f5d06a", "#fdeef8"] },
        { v: "ceniza", t: Tr.t("Ceniza"), c: ["#121314", "#2a2c2f", "#5a5e63", "#a5a9ae", "#d8dade", "#f7f7f8"] }
    ]
    readonly property real dpr: Screen.devicePixelRatio || 1
    readonly property int pw: Math.round((Screen.width || 1920) * dpr)
    readonly property int ph: Math.round((Screen.height || 1080) * dpr)
    readonly property var recipe: ({ style: kind.v, shader: kind.shader, pal: pal, seed: seed, size: Math.round(size), light: light, live: live, material: mat, colors: colors, w: pw, h: ph })
    readonly property string code: [kind.v, pal, seed, Math.round(size), light ? "claro" : "oscuro"].join("-")
    readonly property string name: kind.t + (kind.shader ? "" : " " + seed)
    readonly property alias keeping: shot.active
    readonly property var colors: {
        const own = pals.find(p => p.v === pal) ?? pals[1], c = own.c;
        if (own.d) return light ? own.d : c;
        // los de «Tu tema» salen de un tema que ya puede ser claro
        if (pal === "tema" && Col.light) return light ? c : [Col.on, mix(Col.on, Col.p, 0.35), mix(Col.on, Col.p, 0.75), Col.pc, Col.tc, Col.bg].map(v => hex(Qt.color(v)));
        if (!light) return c;
        const w = mix(c[5], "#ffffff", 0.35);
        return [w, mix(c[3], w, 0.72), mix(c[3], w, 0.36), c[3], mix(c[2], c[4], 0.25), mix(c[2], c[1], 0.55)];
    }
    function hex(c) { return "#" + [c.r, c.g, c.b].map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join(""); }
    function mix(a, b, t) { const x = Qt.color(a), y = Qt.color(b); return hex({ r: x.r + (y.r - x.r) * t, g: x.g + (y.g - x.g) * t, b: x.b + (y.b - x.b) * t }); }
    function put(o) { past = [...past.slice(-30), { style: style, pal: pal, seed: seed, size: size }]; Object.assign(k, o); play.restart(); }
    function other() { put({ seed: 1000 + Math.floor(Math.random() * 8999) }); }
    function back() { if (!past.length) return; const o = past[past.length - 1]; past = past.slice(0, -1); Object.assign(k, o); play.restart(); }
    // la imagen quieta va a un archivo de paso, en memoria; done(receta, archivo)
    signal kept(var recipe, string file)
    signal lost()
    function keep() { Cfg.set("wall_make", { style: style, pal: pal, seed: seed, size: Math.round(size), live: live }); shot.active = true; }
    Item {
        width: 1; height: 1; clip: true
        Loader {
            id: shot
            active: false
            sourceComponent: Made { width: k.pw / k.dpr; height: k.ph / k.dpr; pixels: Qt.size(k.pw, k.ph); recipe: k.recipe }
            onLoaded: Qt.callLater(() => {
                const r = k.recipe, f = (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/mosaiku-made.bmp";
                const ok = shot.item?.grabToImage(g => { const saved = g.saveToFile(f); shot.active = false; if (saved) k.kept(r, f); else k.lost(); }, Qt.size(k.pw, k.ph));
                if (!ok) { shot.active = false; k.lost(); }
            })
        }
    }

    ClippingRectangle {
        id: pic
        height: parent.height; width: Math.min(parent.width * 0.48, height * k.pw / k.ph)
        radius: 28; color: Col.high
        Made {
            id: art
            anchors.fill: parent
            recipe: k.recipe
            NumberAnimation on t { id: play; from: 0; to: art.end; duration: Mo.off ? 0 : art.end * 1000 }
        }
        Timer { running: k.live && !play.running && !Mo.off; repeat: true; interval: 33; onTriggered: art.drift += 0.033; onRunningChanged: if (!running) art.drift = 0 }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: play.restart() }
        Accessible.role: Accessible.Graphic
        Accessible.name: k.name
    }
    Column {
        anchors { left: pic.right; leftMargin: 16; right: parent.right; verticalCenter: parent.verticalCenter }
        spacing: 8
        Row {
            spacing: 8
            Btn { height: 40; kind: "filled"; icon: "casino"; text: Tr.t("Otra"); onClicked: k.other() }
            IcBtn { icon: "undo"; tip: Tr.t("La anterior"); enabled: k.past.length > 0; opacity: enabled ? 1 : 0.4; onClicked: k.back() }
            Chip { anchors.verticalCenter: parent.verticalCenter; icon: "motion_play"; text: Tr.t("Sigue moviéndose"); on: k.live; onClicked: k.live = !k.live }
        }
        // en una fila que se desliza: las de la persona pueden ser muchas
        Item {
            width: parent.width; height: 34
            ListView {
                id: row
                anchors { fill: parent; rightMargin: bin.visible ? 40 : 0 }
                orientation: ListView.Horizontal
                spacing: 6
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: k.styles
                currentIndex: k.styles.findIndex(s => s.v === k.kind.v)
                highlightFollowsCurrentItem: false
                function aim() { if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain); }
                onCurrentIndexChanged: Qt.callLater(aim)
                onCountChanged: Qt.callLater(aim)
                onWidthChanged: Qt.callLater(aim)
                WheelHandler { acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; onWheel: e => row.contentX = Math.max(0, Math.min(row.contentWidth - row.width, row.contentX - e.angleDelta.y - e.angleDelta.x)) }
                // las escenas se piden para verlas vivas: se encienden moviéndose
                delegate: Chip {
                    required property var modelData
                    text: modelData.t.length > 24 ? modelData.t.slice(0, 23).trim() + "…" : modelData.t
                    icon: modelData.shader ? "auto_awesome" : ""; on: k.kind.v === modelData.v
                    onClicked: k.put(modelData.s ? { style: modelData.v, live: true } : { style: modelData.v })
                }
            }
            IcBtn { id: bin; anchors.right: parent.right; visible: !!k.kind.shader; size: 34; icon: "delete"; tip: Tr.t("Borrar esta escena"); onClicked: { const id = k.kind.v; k.put({ style: k.styles[0].v }); Walls.dropScene(id); } }
        }
        Flow {
            width: parent.width
            spacing: 6
            Repeater { model: k.pals; Chip { required property var modelData; text: modelData.t; dot: modelData.d ? (k.mat === "brutal" ? modelData.d[0] : modelData.d[3]) : modelData.c[3]; on: k.pal === modelData.v; onClicked: k.put({ pal: modelData.v }) } }
        }
        Row {
            width: parent.width
            spacing: 14
            Tx { text: Tr.t("Tamaño"); w: 600; anchors.verticalCenter: parent.verticalCenter }
            Slid { width: 150; anchors.verticalCenter: parent.verticalCenter; showValue: false; tip: Tr.t("Tamaño del dibujo"); value: k.size / 100; onMoved: v => k.size = Math.round(v * 100) }
        }
    }
}
