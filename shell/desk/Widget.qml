import QtQuick
import QtQuick.Effects
import Quickshell
import qs.core
import qs.ui
import qs.services

// un widget del escritorio, solo su cara: `k` es el tipo y `o` lo que se guardó de él
Rectangle {
    id: g
    required property string k
    property var o: ({})
    property string key: k              // con qué nombre guarda lo suyo
    property string screen: ""
    property bool still: false          // se está colocando: no corre nada
    property real grain: 1              // a cuánto se pinta (escala del escritorio x pantalla)
    signal typed(bool on)               // se empieza o se deja de escribir
    readonly property bool writes: k === "note" || k === "weather" && (Extra.city === "" || Extra.weather.error === "unknown")
    readonly property var kind: Kinds.by[k] ?? null
    // en relieve, la hora y la fecha van en su losa: la letra suelta no tiene canto
    readonly property bool bare: (kind?.bare ?? false) && !(Mat.on && (k === "clock" || k === "date") || Mat.raw && k === "text")
    readonly property bool run: visible && !still && !Game.rest
    readonly property real inner: kind?.w ? width - (bare ? 0 : 40) : 0
    implicitWidth: kind?.w || ld.implicitWidth + (bare ? 0 : 40)
    implicitHeight: ld.implicitHeight + (bare ? 0 : 36)
    radius: Mat.pick(32, 24, 28)
    RectangularShadow { visible: Mat.on && !g.bare; z: -2; anchors.fill: parent; radius: parent.radius; blur: 28; offset.x: 8; offset.y: 18; color: Mat.cast }
    Relief { h: Mat.slab }
    color: bare ? "transparent" : Mat.paint(k, Col.mid)
    Behavior on color { ATint {} }

    function open(name, extra) { const p = g.mapToGlobal(g.width / 2, 0); Ui.at = Qt.point(p.x, p.y); Ui.toggle(name, g.screen, extra); }

    Loader {
        id: ld
        x: g.bare ? 0 : 20; y: g.bare ? 0 : 18
        width: g.inner || implicitWidth
        sourceComponent: g.faces[g.k] ?? null
    }
    readonly property var faces: ({
        clock: clock, blobclock: blob, calendar: cal, weather: wx, media: media, stats: stats, cava: cava, batteries: bats, note: note, lyrics: lyr, disc: disc,
        photo: photo, discord: msgs, countdown: count, quote: quote, text: text, guestbook: guest, activity: act, pass: pass, avatar: avatar, date: date, hint: hint
    })
    readonly property var d: Agenda.date
    readonly property color pale: Col.light ? Col.pc : Col.p     // claro en los dos modos: va sobre la foto

    component Title: Tx { size: 14; w: 600; color: Col.soft; height: 28; verticalAlignment: Text.AlignTop }
    component Soft: Tx { color: Col.soft }
    // sombra para lo que va suelto sobre el fondo; se pinta a su tamaño real para que no salga borroso
    component Lift: Item {
        layer.enabled: g.bare
        layer.smooth: true
        layer.textureSize: Qt.size(Math.ceil((width + 80) * g.grain), Math.ceil((height + 80) * g.grain))
        layer.sourceRect: Qt.rect(-40, -40, width + 80, height + 80)
        layer.effect: MultiEffect { autoPaddingEnabled: false; shadowEnabled: true; shadowBlur: 0.55; shadowOpacity: 0.85; shadowVerticalOffset: 2; shadowColor: "black" }
    }
    component Empty: Row {
        property string icon
        property string text
        width: g.inner
        height: 52
        spacing: 14
        Item { width: 44; height: 44; anchors.verticalCenter: parent.verticalCenter; MShape { anchors.fill: parent; shape: "c9"; color: Mat.on ? Col.p : Col.sc; thick: 3 } Ic { anchors.centerIn: parent; name: parent.parent.icon; size: 22; color: Mat.on ? Col.inkP : Col.inkSc } }
        Soft { text: parent.text; width: parent.width - 58; anchors.verticalCenter: parent.verticalCenter; wrapMode: Text.WordWrap; maximumLineCount: 2 }
    }
    component Hand: Item { property real deg; property alias color: bar.color; property real len; property real thick; anchors.centerIn: parent; rotation: deg; Rectangle { id: bar; x: -width / 2; y: -parent.len; width: parent.thick; height: parent.len + width / 2; radius: width / 2 } }
    component Ln: Tx { width: g.inner; size: 19; w: 700; opacity: 0.4; lineHeight: 1.15; wrapMode: Text.WordWrap; maximumLineCount: 2 }
    component Tap: MouseArea { cursorShape: Qt.PointingHandCursor }

    // ---------------- hora y fecha
    Component {
        id: clock
        Lift {
            implicitHeight: 74 + 6 + 27
            Tx { id: hour; width: parent.width; height: 74; text: Tr.date(g.d, Cfg.d.bar.seconds ? "HH:mm:ss" : "HH:mm"); size: 78; w: 800; color: g.bare ? g.pale : Col.pi; font.letterSpacing: -3.1; font.features: ({ "tnum": Cfg.d.bar.seconds ? 1 : 0 }); fontSizeMode: Text.HorizontalFit; Tap { anchors.fill: parent; onClicked: g.open("timer") } }
            Tx { y: 80; width: parent.width; height: 27; text: Tr.cap(Tr.date(g.d, Tr.lang === "es" ? "dddd, d 'de' MMMM" : "dddd, MMMM d")); size: 19; w: 600; color: g.bare ? "white" : Col.on; Tap { anchors.fill: parent; onClicked: g.open("calendar") } }
        }
    }
    Component {
        id: blob
        Item {
            id: bl
            implicitHeight: 190
            Loader { active: Mat.on; anchors.fill: parent; sourceComponent: Component { Dial { face: true; hour: g.d.getHours(); minute: g.d.getMinutes(); second: Cfg.d.bar.seconds ? g.d.getSeconds() : -1 } } }
            Item {
            anchors.fill: parent
            visible: !Mat.on
            MShape { anchors.fill: parent; shape: "c12"; color: Col.pc }
            Hand { deg: g.d.getMinutes() * 6; len: 60; thick: 9.5; color: Col.inkPc }
            Hand { deg: (g.d.getHours() % 12 + g.d.getMinutes() / 60) * 30; len: 40; thick: 15; color: Col.p }
            Rectangle { anchors.centerIn: parent; width: 19; height: 19; radius: 9.5; color: Col.t }
            Item { anchors.centerIn: parent; rotation: Cfg.d.bar.seconds ? g.d.getSeconds() * 6 : 50; Rectangle { x: -6.5; y: -71; width: 13; height: 13; radius: 6.5; color: Col.t } }
            }
            Accessible.role: Accessible.Button
            Accessible.name: Tr.date(g.d, "HH:mm")
            Tap { anchors.fill: parent; onClicked: g.open("timer") }
        }
    }
    Component { id: date; Lift { implicitWidth: dt.implicitWidth; implicitHeight: 34; Tx { id: dt; height: 34; text: Tr.cap(Tr.date(g.d, Tr.lang === "es" ? "dddd, d 'de' MMMM" : "dddd, MMMM d")); size: 24; w: 700; color: g.bare ? "white" : Col.on } Tap { anchors.fill: parent; onClicked: g.open("calendar") } } }
    Component { id: cal; Month { card: g } }
    Component {
        id: count
        Row {
            id: cd
            readonly property var to: { const m = /^(\d{4})-(\d{1,2})-(\d{1,2})$/.exec((g.o.day ?? "").trim()); return m ? new Date(+m[1], +m[2] - 1, +m[3]) : new Date(g.d.getFullYear() + 1, 0, 1); }
            readonly property int days: Math.round((to - new Date(g.d.getFullYear(), g.d.getMonth(), g.d.getDate())) / 86400000)
            readonly property string what: g.o.t || (g.o.day ? Tr.date(to, "d MMM yyyy") : Tr.t("Año Nuevo"))
            spacing: 14
            height: 76
            Tx { id: num; text: Math.abs(cd.days); size: 72; w: 800; color: Col.ti; height: 76; font.features: ({ "tnum": 1 }) }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: g.inner - num.width - 14
                Tx { width: parent.width; w: 700; text: Math.abs(cd.days) === 1 ? Tr.t("día") : Tr.t("días") }
                Soft { width: parent.width; text: cd.days < 0 ? Tr.t("desde %1", cd.what) : cd.days ? Tr.t("para %1", cd.what) : Tr.t("Hoy: %1", cd.what); wrapMode: Text.WordWrap; maximumLineCount: 2 }
            }
        }
    }

    // ---------------- tiempo
    Component {
        id: wx
        Column {
            id: wc
            readonly property var v: Extra.weather
            readonly property bool none: Extra.city === ""
            readonly property bool ok: !none && v.temp !== undefined
            spacing: 14
            Component.onCompleted: Extra.wxWatch++
            Component.onDestruction: Extra.wxWatch--
            Row {
                visible: wc.ok
                spacing: 16
                Item { width: 78; height: 78; MShape { anchors.fill: parent; shape: Mat.on ? "pill" : "sun"; color: Mat.on ? Col.p : Col.t; thick: 5 } Ic { anchors.centerIn: parent; name: wc.ok ? Extra.sky(wc.v.code, wc.v.day) : ""; size: 38; color: Mat.on ? Col.inkP : Col.inkT } }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: g.inner - 94
                    Tx { width: parent.width; height: 46; text: (wc.v.temp ?? "") + "°"; size: 44; w: 800 }
                    Soft { width: parent.width; text: wc.ok ? Extra.skyText(wc.v.code) : "" }
                    Soft { width: parent.width; text: wc.v.place ?? ""; size: 13 }
                }
            }
            Row {
                visible: wc.ok
                spacing: gap
                readonly property int gap: Mat.on ? 0 : 3
                Repeater {
                    id: days
                    model: wc.ok ? wc.v.days : []
                    Rectangle {
                        id: dy
                        required property var modelData
                        required property int index
                        readonly property bool last: index === days.count - 1
                        width: (g.inner - parent.gap * (days.count - 1)) / days.count; height: 82
                        color: Mat.on ? Col.high : Col.top
                        Dent {}
                        topLeftRadius: index ? (Mat.on ? 0 : 8) : Mat.on ? 14 : 20; bottomLeftRadius: topLeftRadius
                        topRightRadius: last ? (Mat.on ? 14 : 20) : Mat.on ? 0 : 8; bottomRightRadius: topRightRadius
                        Column {
                            anchors.centerIn: parent
                            spacing: 2
                            Tx { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.cap(Tr.date(new Date(dy.modelData.date + "T12:00"), "ddd").replace(".", "")); size: 14; w: 600 }
                            Ic { anchors.horizontalCenter: parent.horizontalCenter; name: Extra.sky(dy.modelData.code, true); size: 20 }
                            Tx { anchors.horizontalCenter: parent.horizontalCenter; text: dy.modelData.max + "°"; w: 700 }
                        }
                    }
                }
            }
            Empty { visible: wc.none || !wc.ok && wc.v.error !== "city"; icon: wc.none ? "location_on" : "cloud_off"; text: wc.none ? Tr.t("¿De qué ciudad quieres el tiempo?") : wc.v.error === "unknown" ? Tr.t("No se encuentra «%1»", Extra.city) : Tr.t("Sin conexión: se intentará luego") }
            Load { visible: !wc.none && !wc.ok && wc.v.error === "city" && g.run }
            Field { visible: wc.none || !wc.ok && wc.v.error === "unknown"; width: g.inner; hint: Tr.t("Ciudad"); icon: "search"; input.onActiveFocusChanged: g.typed(input.activeFocus); onAccepted: if (text.trim()) { Cfg.set("weather.city", text.trim()); g.typed(false); } }
        }
    }

    // ---------------- música
    component Song: Item { Component.onCompleted: Media.watchers++; Component.onDestruction: Media.watchers-- }
    Component {
        id: media
        Song {
            implicitHeight: 142
            Item { width: 84; height: 84; MShape { visible: Mat.on; anchors.fill: parent; shape: "square"; color: Mat.ink; thick: 5 } ShapeImage { id: cov; anchors.fill: parent; source: Media.art; shape: Mat.on ? "square" : "c9" } }
            Column {
                x: 98; width: g.inner - 98; height: 84
                Tx { width: parent.width; height: 25; text: Media.title || Tr.t("No suena nada"); size: 17; w: 700; Tap { anchors.fill: parent; enabled: Media.there; onClicked: g.open("media") } }
                Soft { width: parent.width; height: 22; text: Media.artist || (Media.there ? Media.p.identity : Tr.t("Pon algo y sale aquí")) }
                Item { width: 1; height: 12 }
                Wave { width: parent.width; value: Media.part; live: Media.playing && g.run; canSeek: Media.p?.canSeek ?? false; onSeek: v => Media.seek(v) }
            }
            Row {
                y: 94
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8
                IcBtn { icon: "skip_previous"; tonal: true; tip: Tr.t("Anterior"); enabled: Media.p?.canGoPrevious ?? false; anchors.verticalCenter: parent.verticalCenter; onClicked: Media.prev() }
                Rectangle {
                    width: 92; height: 48
                    radius: Mat.raw ? 24 : Mat.on ? 15 : Media.playing ? 16 : 24
                    color: Media.there ? Col.p : Mat.on ? Col.high : Col.top
                    scale: pa.pressed && !Mat.on ? 0.96 : 1
                    transform: Translate { x: Mat.raw ? y : 0; y: Mat.on && pa.pressed ? Mat.key : 0 }
                    Relief { down: pa.pressed; on: Media.there }
                    Dent { on: !Media.there }
                    Behavior on radius { AFast {} }
                    Behavior on scale { AFast {} }
                    Accessible.role: Accessible.Button
                    Accessible.name: Tr.t("Pausar o seguir")
                    Ic { anchors.centerIn: parent; name: Media.playing ? "pause" : "play_arrow"; size: 24; color: Media.there ? Col.inkP : Col.line }
                    Tap { id: pa; anchors.fill: parent; enabled: Media.there; onClicked: Media.toggle() }
                }
                IcBtn { icon: "skip_next"; tonal: true; tip: Tr.t("Siguiente"); enabled: Media.p?.canGoNext ?? false; anchors.verticalCenter: parent.verticalCenter; onClicked: Media.next() }
            }
        }
    }
    Component {
        id: disc
        Item {
            implicitHeight: 150
            Dial { visible: Mat.on; width: 150; height: 150; anchors.horizontalCenter: parent.horizontalCenter }
            ShapeImage { width: Mat.on ? 96 : 150; height: width; y: (150 - height) / 2; anchors.horizontalCenter: parent.horizontalCenter; source: Media.art; shape: Mat.on ? "circle" : "c12"; icon: "album"; rotation: gb.v; Beat { id: gb; running: g.run && Media.playing; duration: 14000 } }
            Tap { anchors.fill: parent; enabled: Media.there; onClicked: g.open("media") }
        }
    }
    Component {
        id: lyr
        Song {
            id: ly
            Component.onCompleted: Media.readers++
            Component.onDestruction: Media.readers--
            readonly property bool some: Media.there && Media.lines.length > 0
            implicitHeight: some ? words.implicitHeight : 52
            function at(i) { return Media.lines[i]?.[1] ?? ""; }
            Column {
                id: words
                visible: ly.some
                width: g.inner
                spacing: 2
                Ln { text: ly.at(Media.line - 1) || " " }
                Ln { text: ly.at(Media.line) || "♪"; size: 24; color: Col.pi; opacity: 1 }
                Ln { text: ly.at(Media.line + 1) || " " }
            }
            Empty { visible: !ly.some; icon: "lyrics"; text: Media.there ? Tr.t("Esta canción no tiene letra") : Tr.t("No suena nada") }
        }
    }
    Component {
        id: cava
        Item {
            implicitHeight: 96
            Component.onCompleted: Extra.eyes++
            Component.onDestruction: Extra.eyes--
            Repeater {
                model: 18
                Rectangle {
                    required property int index
                    readonly property real v: Extra.bars[Math.floor(index * 24 / 18)] ?? 0
                    width: (g.inner - 17 * 4) / 18; x: index * (width + 4)
                    height: 96 * Math.max(0.12, Math.min(1, v)); y: 96 - height
                    radius: 6
                    color: index % 3 === 2 ? Col.t : Col.p
                }
            }
        }
    }

    // ---------------- sistema
    Component {
        id: stats
        Row {
            id: sr
            Component.onCompleted: Sys.watchers++
            Component.onDestruction: Sys.watchers--
            readonly property var list: [["memory", Sys.cpu, "%", Tr.t("CPU")], ["memory_alt", Sys.ram, "%", Tr.t("RAM")], ["thermostat", Sys.temp / 100, "°", Tr.t("Temp.")], ["hard_drive", Sys.disk, "%", Tr.t("Disco")]].filter(v => v[0] !== "thermostat" || Sys.temp > 0)
            spacing: list.length > 1 ? (g.inner - 62 * list.length) / (list.length - 1) : 0
            Repeater {
                model: sr.list.length
                Column {
                    id: sc
                    required property int index
                    readonly property var v: sr.list[index] ?? sr.list[0]
                    width: 62
                    Ring { width: 62; height: 62; thick: 8; value: sc.v[1]; icon: sc.v[0] }
                    Tx { width: 62; height: 21; horizontalAlignment: Text.AlignHCenter; text: Math.round(sc.v[1] * 100) + sc.v[2]; size: 13; w: 700; font.features: ({ "tnum": 1 }) }
                    Tx { width: 62; height: 18; horizontalAlignment: Text.AlignHCenter; text: sc.v[3]; size: 13 }
                }
            }
        }
    }
    Component {
        id: bats
        Column {
            spacing: 5
            Repeater {
                model: Batt.list
                Item {
                    id: bt
                    required property var modelData
                    width: g.inner; height: 44
                    Rectangle { anchors.fill: parent; radius: 14; color: Mat.on ? Col.high : Col.sc; Dent {} }
                    Item { width: Math.max(8, parent.width * bt.modelData.value); height: 44; clip: true; Rectangle { width: bt.width; height: 44; radius: 14; color: bt.modelData.value <= 0.15 && !bt.modelData.charging ? Col.ec : Col.pc } }
                    Ic { x: 14; name: bt.modelData.icon; anchors.verticalCenter: parent.verticalCenter }
                    Tx { x: 44; width: parent.width - 44 - pc.width - 22; text: bt.modelData.name; w: 600; anchors.verticalCenter: parent.verticalCenter }
                    Tx { id: pc; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: (bt.modelData.charging ? "⚡ " : "") + Math.round(bt.modelData.value * 100) + "%"; w: 600 }
                }
            }
            Empty { visible: !Batt.there; icon: "power"; text: Tr.t("Ningún aparato con batería") }
        }
    }
    Component { id: act; Year { card: g } }

    // ---------------- notas, mensajes, dibujos
    Component { id: note; Note { card: g } }
    Component { id: guest; Guestbook { card: g } }
    Component {
        id: msgs
        LGroup {
            id: mc
            // los avisos de apps de mensajes, juntos por quien escribe
            readonly property var who: {
                const by = {};
                for (const e of Notifs.list) {
                    if (!/discord|vesktop|telegram|whats|signal|element|slack|teams|zapzap|fractal|dino|messag|mensaj|chat|thunderbird|matrix/i.test(e.app + " " + e.entry)) continue;
                    const n = e.title || e.app;
                    if (by[n]) by[n].count++; else by[n] = { name: n, last: e.body, id: e.id, count: 1 };
                }
                return Object.values(by).slice(0, 4);
            }
            Repeater {
                id: mr
                model: mc.who
                LItem {
                    id: mi
                    required property var modelData
                    required property int index
                    width: g.inner
                    press: true
                    title: modelData.name
                    sub: modelData.count > 1 ? Tr.t("%1 mensajes", modelData.count) : modelData.last || Tr.t("1 mensaje")
                    lines: 1
                    lead: Component { Item { implicitWidth: 40; width: 40; height: 40; MShape { anchors.fill: parent; shape: ["c6", "c4", "c9", "clover"][mi.index]; color: Col.tc } Tx { anchors.centerIn: parent; text: mi.modelData.name.charAt(0).toUpperCase(); w: 700; size: 17; color: Col.inkTc } } }
                    onClicked: Notifs.use(modelData.id)
                }
            }
            Empty { visible: !mc.who.length; icon: "mark_chat_read"; text: Tr.t("Ningún mensaje nuevo") }
        }
    }
    Component { id: photo; Photo { card: g } }

    // ---------------- textos
    Component {
        id: quote
        Column {
            spacing: 6
            Tx { width: g.inner; text: g.o.t || Tr.t("Aquí va una frase tuya."); size: 20; w: 700; lineHeight: 1.12; wrapMode: Text.WordWrap; maximumLineCount: 8 }
            Soft { width: g.inner; text: g.o.t ? g.o.who ?? "" : Tr.t("Escríbela en «Editar widgets»"); visible: text !== ""; wrapMode: Text.WordWrap; maximumLineCount: 2 }
        }
    }
    Component {
        id: text
        Lift {
            readonly property int h: g.d.getHours()
            implicitWidth: Math.min(700, tt.implicitWidth); implicitHeight: tt.height
            Tx { id: tt; width: parent.width; height: implicitHeight; text: g.o.t || (parent.h >= 6 && parent.h < 13 ? Tr.t("Buenos días") : parent.h >= 13 && parent.h < 21 ? Tr.t("Buenas tardes") : Tr.t("Buenas noches")); size: 34; w: 800; color: g.pale; wrapMode: Text.WordWrap; maximumLineCount: 6 }
        }
    }

    // ---------------- los del bloqueo: aquí, bloquean
    Component {
        id: pass
        Rectangle {
            implicitWidth: 230; implicitHeight: 64
            radius: Mat.on ? 20 : 32
            Relief { h: Mat.pod }
            color: Col.mid
            Accessible.role: Accessible.Button
            Accessible.name: Tr.t("Bloquear")
            Row {
                anchors.centerIn: parent
                spacing: 7
                Repeater { model: ["c6", "clover", "tri", "sun", "c4"]; MShape { required property string modelData; required property int index; thick: 2; width: 22; height: 22; shape: modelData; color: index === 2 ? Col.t : Col.p; scale: pt.containsMouse && !Mo.off ? 1.18 : 1; Behavior on scale { AFast {} } } }
            }
            Tap { id: pt; anchors.fill: parent; hoverEnabled: true; onClicked: Env.run("lock") }
        }
    }
    Component { id: avatar; Avatar { card: g } }
    Component {
        id: hint
        Rectangle {
            implicitWidth: hr.implicitWidth + 28; implicitHeight: 36
            radius: Mat.on ? 13 : 18
            color: Col.sc
            Relief {}
            Row { id: hr; anchors.centerIn: parent; spacing: 8; Ic { name: g.o.t ? "info" : "lock"; size: 18; color: Col.inkSc; anchors.verticalCenter: parent.verticalCenter } Tx { text: g.o.t || Tr.t("Pulsa para bloquear"); size: 14; w: 500; width: Math.min(implicitWidth, 560); color: Col.inkSc; anchors.verticalCenter: parent.verticalCenter } }
            Tap { anchors.fill: parent; enabled: !g.o.t; onClicked: Env.run("lock") }
        }
    }
}
