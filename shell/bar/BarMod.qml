import QtQuick
import QtQuick.Shapes
import qs.core
import qs.ui
import qs.services

// un módulo de la barra con uno de sus cuatro diseños (0 y 1 estáticos, 2 y 3 animados)
Item {
    id: m
    required property string k
    property string screen: ""
    property bool inert: false
    property int des: Cfg.d.bar.mods[k] ?? 0
    readonly property bool run: visible && !Game.rest
    readonly property int tight: parent?.tight ?? 0
    // lo primero que se va cuando no cabe todo
    readonly property bool shed: !inert && tight > 2 && ["uptime", "mood", "disk", "temp", "ram", "cpu", "lock", "updates", "date", "media"].slice(0, (tight - 2) * 2).includes(k)
    width: shed ? 0 : ld.item?.width ?? 0
    clip: shed
    height: 40
    visible: width > 0

    function open(name, extra) { const p = m.mapToGlobal(m.width / 2, 0); Ui.at = Qt.point(p.x, p.y); Ui.toggle(name, m.screen, extra); }
    // los datos caros solo se leen si el módulo está puesto
    readonly property bool sys: ["cpu", "ram", "temp", "disk", "uptime", "mood"].includes(k)
    Component.onCompleted: { if (sys) Sys.watchers++; if (k === "updates") Extra.updWatch++; if (k === "privacy") Extra.camWatch++; if (k === "media") Media.watchers++; }
    Component.onDestruction: { if (sys) Sys.watchers--; if (k === "updates") Extra.updWatch--; if (k === "privacy") Extra.camWatch--; if (k === "media") Media.watchers--; }

    Loader { id: ld; sourceComponent: m.comps[m.k]?.[Math.max(0, Math.min(3, m.des))] ?? null }
    readonly property var comps: ({
        launcher: [launch0, launch1, launch2, launch3], workspaces: [ws0, ws1, ws2, ws3], media: [med0, med1, med2, med3], date: [date0, date1, date2, date3], clock: [clk0, clk1, clk2, clk3],
        privacy: [prv0, prv1, prv2, prv3], updates: [upd0, upd1, upd2, upd3], tray: [try0, try1, try2, try3], battery: [bat0, bat1, bat2, bat3], notifs: [ntf0, ntf1, ntf2, ntf3], quick: [qck0, qck1, qck2, qck3],
        cpu: [met0, met1, met2, met3], ram: [met0, met1, met2, met3], temp: [met0, met1, met2, met3], disk: [met0, met1, met2, met3],
        uptime: [upt0, upt1, upt2, upt3], lock: [lck0, lck1, lck2, lck3], mood: [mod0, mod1, mod2, mod3]
    })

    component L: Tx { size: 14; w: 600; anchors.verticalCenter: parent?.verticalCenter; font.features: ({ "tnum": 1 }) }
    component G: Ic { size: 20; anchors.verticalCenter: parent?.verticalCenter }
    component B: Pod { inert: m.inert }
    component Spin: NumberAnimation { from: 0; to: 360; duration: 9000; loops: Animation.Infinite }

    // ---------------- lanzador
    component LaunchB: B { tip: Tr.t("Lanzador"); on: false; onClicked: e => e.button === Qt.RightButton ? m.open("barmenu") : m.open("launcher") }
    Component { id: launch0; LaunchB { color: Col.p; radius: 14; width: 40; G { name: "apps"; color: Col.inkP } } }
    Component { id: launch1; LaunchB { color: Col.pc; G { name: "search"; color: Col.inkPc } L { text: Tr.t("Apps"); color: Col.inkPc } } }
    Component { id: launch2; LaunchB { pad: 1; Item { width: 38; height: 40; MShape { id: ls; property int at: 0; anchors.centerIn: parent; width: 30; height: 30; color: Col.p; shape: Sh.order[at % 8]; NumberAnimation on turn { running: m.run; from: 0; to: 360; duration: 14000; loops: Animation.Infinite } Timer { interval: 1800; repeat: true; running: m.run; onTriggered: ls.at++ } } G { anchors.centerIn: parent; anchors.verticalCenter: undefined; name: "apps"; color: Col.inkP; size: 17 } } } }
    Component {
        id: launch3
        LaunchB {
            pad: 8          // aire a los lados: las piezas no deben rozar al módulo vecino
            Grid {
                anchors.verticalCenter: parent.verticalCenter
                columns: 2; spacing: 3
                Repeater {
                    model: [Col.p, Col.t, Col.s, Col.p]
                    Rectangle {
                        id: q
                        required property color modelData
                        required property int index
                        width: 11; height: 11; radius: 3; color: modelData
                        SequentialAnimation { running: m.run; loops: Animation.Infinite; PauseAnimation { duration: 400 + q.index * 420 } ParallelAnimation { AFast { target: q; property: "radius"; to: 5.5 } AFast { target: q; property: "scale"; to: 0.72 } AFast { target: q; property: "rotation"; from: 0; to: 90 } } PauseAnimation { duration: 500 } ParallelAnimation { AFast { target: q; property: "radius"; to: 3 } AFast { target: q; property: "scale"; to: 1 } } PauseAnimation { duration: 2200 - q.index * 420 } }
                    }
                }
            }
        }
    }

    // ---------------- espacios
    readonly property int cur: Hypr.index(screen)
    readonly property int shown: { if (inert) return 3; let n = 5; for (let i = 6; i <= 10; i++) if (Hypr.used(screen, i) || cur === i) n = i; return n; }
    function go(i) { Hypr.go(screen, i); }
    component Spaces: Row { id: sp; property Component cell; height: 40; spacing: 3; Repeater { model: m.shown; Loader { required property int index; property int n: index + 1; property bool here: m.inert ? n === 1 : m.cur === n; property bool busy: m.inert ? n === 2 : Hypr.used(m.screen, n); property bool hot: Hypr.urgent(m.screen, n); sourceComponent: sp.cell } } WheelHandler { enabled: !m.inert; onWheel: e => m.go(Math.max(1, Math.min(10, m.cur + (e.angleDelta.y > 0 ? -1 : 1)))) } }
    Component {
        id: ws0
        Spaces { cell: Rectangle { width: here ? 58 : 36; height: 40; radius: here ? 20 : 12; color: here ? Col.p : hot ? Col.ec : "transparent"; Behavior on width { AFast {} } Behavior on radius { AFast {} } Behavior on color { ATint {} } L { anchors.centerIn: parent; anchors.verticalCenter: undefined; text: n; color: here ? Col.inkP : hot ? Col.inkEc : busy ? Col.on : Col.line } MouseArea { anchors.fill: parent; enabled: !m.inert; cursorShape: Qt.PointingHandCursor; onClicked: m.go(n) } } }
    }
    component Dot: Item { property bool beat: false; width: here ? 46 : 24; height: 40; Behavior on width { AFast {} } Rectangle { id: dd; anchors.centerIn: parent; width: here ? 34 : 10; height: 10; radius: 5; color: here ? Col.p : hot ? Col.e : busy ? Col.soft : Col.thin; Behavior on width { enabled: !lat.running; AFast {} } Behavior on color { ATint {} } SequentialAnimation { id: lat; running: beat && here && m.run; loops: Animation.Infinite; NumberAnimation { target: dd; property: "width"; to: 16; duration: 900; easing.type: Easing.InOutSine } NumberAnimation { target: dd; property: "width"; to: 34; duration: 900; easing.type: Easing.InOutSine } } } MouseArea { anchors.fill: parent; enabled: !m.inert; cursorShape: Qt.PointingHandCursor; onClicked: m.go(n) } }
    Component { id: ws1; Spaces { cell: Dot {} } }
    Component { id: ws2; Spaces { cell: Item { width: 37; height: 40; MShape { anchors.centerIn: parent; width: 34; height: 34; shape: ["c6", "clover", "sun", "c4", "tri", "c9", "gem", "c12", "c7", "circle"][n - 1]; color: here ? Col.p : hot ? Col.ec : busy ? Col.sc : Col.top; Behavior on color { ATint {} } NumberAnimation on turn { running: here && m.run; from: 0; to: 360; duration: 9000; loops: Animation.Infinite } } L { anchors.centerIn: parent; anchors.verticalCenter: undefined; text: n; w: 700; size: 13; color: here ? Col.inkP : Col.soft } MouseArea { anchors.fill: parent; enabled: !m.inert; cursorShape: Qt.PointingHandCursor; onClicked: m.go(n) } } } }
    Component { id: ws3; Spaces { cell: Dot { beat: true } } }

    // ---------------- música
    readonly property bool song: inert || Media.there
    readonly property string songText: inert && !Media.there ? "Clair de lune" : Media.title
    component MedB: B { visible: m.song; width: m.song ? Math.max(40, implicitW) : 0; property real implicitW: 40; tip: Tr.t("Música"); onClicked: e => e.button === Qt.MiddleButton ? Media.toggle() : m.open("media"); onWheel: d => d > 0 ? Media.prev() : Media.next() }
    component Song: L { text: m.songText; width: Math.min(implicitWidth, m.tight > 1 ? 60 : m.tight ? 100 : 170) }
    Component { id: med0; MedB { implicitW: 22 + 27 + s0.width; G { name: "music_note" } Song { id: s0 } } }
    Component { id: med1; Row { visible: m.song; width: m.song ? implicitWidth : 0; spacing: 3; B { width: 40; tip: Tr.t("Anterior"); onClicked: Media.prev(); G { name: "skip_previous" } } B { width: 48; on: true; tip: Tr.t("Pausar o seguir"); onClicked: Media.toggle(); G { name: Media.playing ? "pause" : "play_arrow"; color: Col.inkPc } } B { width: 40; tip: Tr.t("Siguiente"); onClicked: Media.next(); G { name: "skip_next" } } } }
    Component { id: med2; MedB { implicitW: 22 + 30 + s2.width; Bars { n: 5; run: m.run } Song { id: s2 } } }
    Component { id: med3; MedB { implicitW: 22 + 37 + w3.width; ShapeImage { anchors.verticalCenter: parent.verticalCenter; width: 30; height: 30; source: Media.art; shape: "c12"; NumberAnimation on turn { running: m.run && Media.playing; from: 0; to: 360; duration: 12000; loops: Animation.Infinite } } Wave { id: w3; anchors.verticalCenter: parent.verticalCenter; width: m.tight ? 46 : 84; value: m.inert && !Media.there ? 0.46 : Media.part; live: (Media.playing || m.inert) && m.run } } }

    // ---------------- fecha y hora
    readonly property var d: Agenda.date
    readonly property string hh: Tr.date(d, "HH")
    readonly property string mm: Tr.date(d, "mm")
    readonly property string time: Cfg.d.bar.seconds ? Tr.date(d, "HH:mm:ss") : Tr.date(d, "HH:mm")
    readonly property string month: Tr.date(d, "MMM").replace(".", "")
    component DateB: B { tip: Tr.date(m.d, "dddd, d MMMM"); onClicked: m.open("calendar") }
    Component { id: date0; DateB { L { text: Tr.date(m.d, "ddd").replace(".", "") + " " + m.d.getDate() + " " + m.month } } }
    Component { id: date1; DateB { Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 30; height: 32; radius: 9; color: Col.top; clip: true; Rectangle { width: 30; height: 12; topLeftRadius: 9; topRightRadius: 9; color: Col.p; Tx { anchors.centerIn: parent; text: m.month.toUpperCase().slice(0, 3); size: 9; w: 800; color: Col.inkP } } Tx { y: 12; width: 30; height: 20; horizontalAlignment: Text.AlignHCenter; text: m.d.getDate(); size: 15; w: 800 } } L { text: Tr.date(m.d, "dddd") } } }
    Component { id: date2; DateB { Roll { run: m.run; model: [Tr.date(m.d, "dddd"), m.d.getDate() + " " + m.month, Tr.t("semana %1", m.week(m.d))]; delegate: Component { Tx { text: modelData; size: 14; w: 600 } } } } }
    Component { id: date3; DateB { Item { width: 36; height: 40; MShape { anchors.centerIn: parent; width: 36; height: 36; shape: "c12"; color: Col.tc; NumberAnimation on turn { running: m.run; from: 0; to: 360; duration: 16000; loops: Animation.Infinite } } L { anchors.centerIn: parent; anchors.verticalCenter: undefined; text: m.d.getDate(); w: 800; color: Col.inkTc } } L { text: m.month } } }
    function week(d) { const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate())), n = (t.getUTCDay() + 6) % 7; t.setUTCDate(t.getUTCDate() - n + 3); const f = new Date(Date.UTC(t.getUTCFullYear(), 0, 4)); return 1 + Math.round(((t - f) / 86400000 - 3 + (f.getUTCDay() + 6) % 7) / 7); }
    component ClockB: B { tip: m.time; onClicked: m.open("timer") }
    Component { id: clk0; ClockB { on: true; L { text: m.time; color: Col.inkPc } } }
    Component { id: clk1; ClockB { gap: 4; L { text: m.hh; size: 18; w: 800; color: Col.p } L { text: m.mm; size: 18; w: 800; color: Col.t } } }
    Component {
        id: clk2
        ClockB {
            Item {
                width: 34; height: 40
                MShape { anchors.centerIn: parent; width: 34; height: 34; shape: "c12"; color: Col.pc }
                Item { anchors.centerIn: parent; width: 1; height: 1; rotation: (m.d.getHours() % 12 + m.d.getMinutes() / 60) * 30; Rectangle { x: -1.5; y: -8; width: 3; height: 9; radius: 1.5; color: Col.inkPc } }
                Item { anchors.centerIn: parent; width: 1; height: 1; rotation: m.d.getMinutes() * 6; Rectangle { x: -1; y: -12; width: 2; height: 13; radius: 1; color: Col.inkPc } }
                Item { anchors.centerIn: parent; width: 1; height: 1; NumberAnimation on rotation { running: m.run; from: 0; to: 360; duration: 60000; loops: Animation.Infinite } Rectangle { x: -1; y: -13; width: 2; height: 14; radius: 1; color: Col.t } }
            }
            L { text: m.time }
        }
    }
    Component { id: clk3; ClockB { on: true; gap: 1; L { text: m.hh; size: 16; color: Col.inkPc } L { id: cc; text: ":"; size: 16; color: Col.inkPc; SequentialAnimation on opacity { running: m.run; loops: Animation.Infinite; NumberAnimation { to: 0.15; duration: 500; easing.type: Easing.InOutQuad } NumberAnimation { to: 1; duration: 500; easing.type: Easing.InOutQuad } onStopped: cc.opacity = 1 } } L { text: m.mm; size: 16; color: Col.inkPc } } }

    // ---------------- privacidad: solo aparece si algo usa micrófono o cámara
    readonly property bool mic: inert || Audio.listeners.length > 0
    readonly property bool cam: Extra.camOn
    readonly property bool spy: mic || cam
    component PrvB: B { id: pb; property real w_: 0; visible: m.spy; width: m.spy ? Math.max(40, w_) : 0; tip: Tr.t("Privacidad"); onClicked: m.open("privacy") }
    Component { id: prv0; PrvB { w_: 22 + (m.mic ? 20 : 0) + (m.cam ? 27 : 0); G { visible: m.mic; name: "mic" } G { visible: m.cam; name: "videocam" } } }
    Component { id: prv1; PrvB { w_: 22 + 27 + pt1.width; G { name: m.mic ? "mic" : "videocam" } L { id: pt1; text: Tr.t("En uso") } } }
    Component { id: prv2; PrvB { w_: 22 + 37; Item { width: 10; height: 40; Rectangle { id: hb; anchors.centerIn: parent; width: 10; height: 10; radius: 5; color: Col.t; SequentialAnimation { running: m.run && m.spy; loops: Animation.Infinite; ParallelAnimation { NumberAnimation { target: hb; property: "scale"; from: 1; to: 2.6; duration: 1400; easing.type: Easing.OutCubic } NumberAnimation { target: hb; property: "opacity"; from: 0.8; to: 0; duration: 1400 } } } } Rectangle { anchors.centerIn: parent; width: 10; height: 10; radius: 5; color: Col.t } } G { name: m.mic ? "mic" : "videocam" } } }
    Component { id: prv3; PrvB { w_: 22 + 27 + 18; G { name: m.mic ? "mic" : "videocam" } Bars { n: 4; mic: true; run: m.run && m.spy } } }

    // ---------------- actualizaciones: con cero, no ocupa sitio
    readonly property int upn: inert && !Extra.updates.length ? 3 : Extra.updates.length
    component UpdB: B { property real w_: 0; visible: m.upn > 0; width: m.upn > 0 ? Math.max(40, w_) : 0; tip: Tr.t("Actualizaciones"); onClicked: m.open("updates") }
    Component { id: upd0; UpdB { w_: 49 + un0.width; G { name: "deployed_code_update" } L { id: un0; text: m.upn } } }
    Component { id: upd1; UpdB { on: true; w_: 22 + un1.width; L { id: un1; text: m.upn === 1 ? Tr.t("1 nueva") : Tr.t("%1 nuevas", m.upn); color: Col.inkPc } } }
    Component { id: upd2; UpdB { w_: 49 + un2.width; G { name: "sync"; NumberAnimation on rotation { running: m.run; from: 0; to: 360; duration: 6000; loops: Animation.Infinite } } L { id: un2; text: m.upn } } }
    Component { id: upd3; UpdB { w_: 22 + 27 + 46; G { name: "download" } Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 46; height: 10; radius: 5; color: Col.top; Rectangle { id: ug; height: 10; radius: 5; color: Col.p; width: 46; SequentialAnimation on width { running: m.run; loops: Animation.Infinite; NumberAnimation { from: 10; to: 46; duration: 1900; easing.type: Easing.InOutCubic } PauseAnimation { duration: 600 } onStopped: ug.width = 46 } } } } }

    // ---------------- bandeja: sin iconos, no ocupa sitio
    readonly property var tray: Tray.items
    component TrIc: Item { required property var modelData; width: 20; height: 40; Image { id: ti; anchors.centerIn: parent; width: 20; height: 20; source: Tray.icon(parent.modelData); sourceSize: Qt.size(40, 40); asynchronous: true } G { anchors.centerIn: parent; anchors.verticalCenter: undefined; visible: ti.status !== Image.Ready; name: "widgets" } }
    readonly property bool hasTray: inert || tray.length > 0
    component TryB: B { property real w_: 40; visible: m.hasTray; width: m.hasTray ? Math.max(40, w_) : 0; tip: Tr.t("Bandeja"); onClicked: m.open("tray") }
    Component { id: try0; TryB { G { name: "expand_more" } } }
    Component {
        id: try1
        Row {
            visible: m.hasTray; width: m.hasTray ? implicitWidth : 0; height: 40
            Repeater { model: m.inert && !m.tray.length ? [] : m.tray; B { id: tb; required property var modelData; width: 34; pad: 6; tip: modelData.title || modelData.id; onClicked: e => e.button === Qt.LeftButton && !modelData.onlyMenu ? modelData.activate() : e.button === Qt.MiddleButton ? modelData.secondaryActivate() : m.open("tray", modelData); TrIc { modelData: tb.modelData } } }
            Repeater { model: m.inert && !m.tray.length ? ["cloud_sync", "chat", "folder"] : []; B { required property string modelData; width: 34; G { name: modelData } } }
        }
    }
    Component { id: try2; TryB { G { id: bo; name: "expand_more"; transform: Translate { id: bt } SequentialAnimation { running: m.run; loops: Animation.Infinite; NumberAnimation { target: bt; property: "y"; to: 3; duration: 620; easing.type: Easing.InOutSine } NumberAnimation { target: bt; property: "y"; to: -3; duration: 620; easing.type: Easing.InOutSine } } } } }
    Component { id: try3; TryB { Roll { run: m.run; model: m.tray.length ? m.tray : ["cloud_sync", "chat", "folder"]; delegate: Component { Item { implicitWidth: 20; width: 20; height: 24; Image { anchors.centerIn: parent; width: 20; height: 20; source: typeof modelData === "string" ? "" : Tray.icon(modelData); sourceSize: Qt.size(40, 40) } G { visible: typeof modelData === "string" || !Tray.icon(modelData); anchors.centerIn: parent; anchors.verticalCenter: undefined; name: typeof modelData === "string" ? modelData : "widgets" } } } } } }

    // ---------------- batería: en un equipo sin ninguna, no ocupa sitio
    readonly property bool hasBat: inert || Batt.there
    readonly property real bat: inert && !Batt.there ? 0.72 : Batt.value
    readonly property string batIc: inert && !Batt.there ? "battery_5_bar" : Batt.icon
    readonly property color batInk: bat < 0.16 && !Batt.charging ? Col.e : Col.on
    component BatB: B { property real w_: 40; visible: m.hasBat; width: m.hasBat ? Math.max(40, w_) : 0; tip: Tr.t("Batería al %1 %", Math.round(m.bat * 100)); onClicked: m.open("battery") }
    Component { id: bat0; BatB { w_: 49 + bl0.width; G { name: m.batIc; color: m.batInk } L { id: bl0; text: Math.round(m.bat * 100) + "%"; color: m.batInk } } }
    component Pill: Rectangle { anchors.verticalCenter: parent?.verticalCenter; width: 54; height: 26; radius: 13; color: Col.top; clip: true }
    Component { id: bat1; BatB { w_: 76; Pill { Rectangle { height: 26; width: Math.max(13, 54 * m.bat); radius: 13; color: m.bat < 0.16 ? Col.ec : Col.pc; Behavior on width { AMed {} } } L { anchors.centerIn: parent; anchors.verticalCenter: undefined; text: Math.round(m.bat * 100); size: 13; w: 700 } } } }
    Component {
        id: bat2
        BatB {
            w_: 76
            Item {
                anchors.verticalCenter: parent.verticalCenter; width: 54; height: 26
                Rectangle { anchors.fill: parent; radius: 13; color: Col.top }
                Shape {
                    id: lq
                    property real ph: 0
                    anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                    NumberAnimation on ph { running: m.run; from: 0; to: 2 * Math.PI; duration: 2400; loops: Animation.Infinite }
                    ShapePath {
                        fillColor: m.bat < 0.16 ? Col.ec : Col.a(Col.p, 0.55); strokeWidth: -1
                        // el líquido dentro de la píldora: por arriba una onda, por los lados el contorno
                        PathPolyline { path: { const o = [], h = 26, w = 54, r = 13, lv = h * (1 - m.bat), inR = x => x < r ? r - Math.sqrt(r * r - (r - x) * (r - x)) : x > w - r ? r - Math.sqrt(Math.max(0, r * r - (x - w + r) * (x - w + r))) : 0; for (let x = 0; x <= w; x += 1.5) o.push(Qt.point(x, Math.min(h - inR(x), Math.max(inR(x), lv + 2.2 * Math.sin(x / 9 + lq.ph))))); for (let x = w; x >= 0; x -= 1.5) o.push(Qt.point(x, h - inR(x))); return o; } }
                    }
                }
                L { anchors.centerIn: parent; anchors.verticalCenter: undefined; text: Math.round(m.bat * 100); size: 13; w: 700 }
            }
        }
    }
    Component { id: bat3; BatB { w_: 22 + 39 + bl3.width; Ring { id: br; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; icon: "bolt"; value: m.bat; ink: m.bat < 0.16 ? Col.e : Col.p; SequentialAnimation on scale { running: m.run && (Batt.charging || m.inert); loops: Animation.Infinite; NumberAnimation { to: 0.88; duration: 900; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine } onStopped: br.scale = 1 } } L { id: bl3; text: Math.round(m.bat * 100) + "%" } } }

    // ---------------- notificaciones
    readonly property int nn: inert && !Notifs.count ? 3 : Notifs.count
    component NtfB: B { tip: Tr.t("Notificaciones"); onClicked: e => e.button === Qt.RightButton ? Cfg.set("notifs.dnd", !Cfg.d.notifs.dnd) : m.open("notifs") }
    component Badge: Rectangle { visible: m.nn > 0 && !Notifs.dnd; anchors.verticalCenter: parent?.verticalCenter; width: Math.max(19, bt.implicitWidth + 10); height: 19; radius: 9.5; color: Col.e; Tx { id: bt; anchors.centerIn: parent; text: m.nn > 99 ? "99+" : m.nn; size: 12; w: 700; color: Col.inkE } }
    readonly property string bell: Notifs.dnd ? "notifications_off" : "notifications"
    Component { id: ntf0; NtfB { G { name: m.bell } Badge {} } }
    Component { id: ntf1; NtfB { G { name: m.bell } Rectangle { visible: m.nn > 0 && !Notifs.dnd; anchors.verticalCenter: parent.verticalCenter; width: 9; height: 9; radius: 5; color: Col.t } } }
    Component { id: ntf2; NtfB { G { id: be; name: m.bell; transformOrigin: Item.Top; SequentialAnimation { running: m.run && m.nn > 0 && !Notifs.dnd; loops: Animation.Infinite; onStopped: be.rotation = 0; NumberAnimation { target: be; property: "rotation"; to: 16; duration: 130 } NumberAnimation { target: be; property: "rotation"; to: -16; duration: 220 } NumberAnimation { target: be; property: "rotation"; to: 12; duration: 200 } NumberAnimation { target: be; property: "rotation"; to: -8; duration: 180 } NumberAnimation { target: be; property: "rotation"; to: 0; duration: 160 } PauseAnimation { duration: 2600 } } } Badge {} } }
    Component { id: ntf3; NtfB { G { name: Notifs.dnd ? "notifications_off" : "chat" } Item { id: mq; readonly property var e: Notifs.list[0] ?? null; readonly property bool some: m.nn > 0; anchors.verticalCenter: parent.verticalCenter; height: 24; clip: true; width: some ? (m.tight > 1 ? 50 : m.tight || m.inert ? 84 : 130) : mt.implicitWidth; L { id: mt; text: mq.e ? mq.e.title + (mq.e.body ? " · " + mq.e.body.replace(/\n/g, " ").slice(0, 80) : "") : mq.some ? "Marta · ¿Quedamos a las cinco?" : Tr.t("Al día"); elide: Text.ElideNone; NumberAnimation on x { running: m.run && mq.some; from: mq.width; to: -mt.implicitWidth; duration: Math.max(3000, (mq.width + mt.implicitWidth) * 22); loops: Animation.Infinite; onStopped: mt.x = 0 } } } } }

    // ---------------- red y sonido
    component QckB: B { on: Ui.open === "panel" && !m.inert && Ui.screen === m.screen; tip: Tr.t("Panel de control"); onClicked: e => e.button === Qt.MiddleButton ? Audio.flip(Audio.sink) : m.open("panel"); onWheel: d => { Audio.set(Audio.sink, Audio.vol + d * 0.05); Osd.show("vol", m.screen); } }
    readonly property string volText: Math.round(Audio.vol * 100) + "%"
    Component { id: qck0; QckB { id: q0; gap: 10; G { name: Net.icon; color: q0.ink } G { visible: Bt.there; name: Bt.icon; color: q0.ink } G { name: Audio.icon; color: q0.ink } L { text: m.volText; color: q0.ink } } }
    Component { id: qck1; QckB { pad: 4; gap: 4; Repeater { model: Bt.there ? [Net.icon, Bt.icon, Audio.icon] : [Net.icon, Audio.icon]; Rectangle { required property string modelData; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; radius: 16; color: Col.sc; G { anchors.centerIn: parent; anchors.verticalCenter: undefined; name: modelData; color: Col.inkSc } } } } }
    Component { id: qck2; QckB { gap: 10; Row { anchors.verticalCenter: parent.verticalCenter; spacing: 2; height: 18; Repeater { model: 4; Rectangle { id: sg; required property int index; anchors.bottom: parent.bottom; width: 4; height: 18 * (index + 1) / 4; radius: 2; color: Net.online ? Col.p : Col.thin; SequentialAnimation on opacity { running: m.run && Net.online; loops: Animation.Infinite; onStopped: sg.opacity = 1; PauseAnimation { duration: sg.index * 200 } NumberAnimation { to: 0.3; duration: 300 } NumberAnimation { to: 1; duration: 300 } PauseAnimation { duration: 1600 - sg.index * 200 } } } } } G { visible: Bt.there; name: Bt.icon } Bars { n: 4; run: m.run } } }
    Component { id: qck3; QckB { G { name: Net.icon } G { name: Audio.icon } Wave { anchors.verticalCenter: parent.verticalCenter; width: m.tight > 1 ? 34 : m.tight || m.inert ? 60 : 84; value: Audio.vol; live: m.run && !Audio.muted } } }

    // ---------------- medidas del equipo
    readonly property var metric: ({ cpu: ["memory", Sys.cpu, Math.round(Sys.cpu * 100) + "%", Sys.cpuLog], ram: ["memory_alt", Sys.ram, Math.round(Sys.ram * 100) + "%", Sys.ramLog], temp: ["thermostat", Sys.temp / 100, Math.round(Sys.temp) + "°", []], disk: ["hard_drive", Sys.disk, Math.round(Sys.disk * 100) + "%", []] })[k] ?? ["memory", 0, "", []]
    readonly property color hot: k !== "disk" && metric[1] > 0.88 || k === "disk" && metric[1] > 0.94 ? Col.e : Col.p
    component MetB: B { tip: m.k; onClicked: m.open("activity", "run") }
    Component { id: met0; MetB { G { name: m.metric[0]; color: m.hot === Col.e ? Col.e : Col.on } L { text: m.metric[2] } } }
    Component { id: met1; MetB { G { name: m.metric[0] } Rectangle { anchors.verticalCenter: parent.verticalCenter; width: m.tight > 1 ? 30 : 46; height: 10; radius: 5; color: Col.top; Rectangle { height: 10; radius: 5; color: m.hot; width: Math.max(10, parent.width * Math.min(1, m.metric[1])); Behavior on width { AMed {} } } } } }
    Component { id: met2; MetB { Shape { anchors.verticalCenter: parent.verticalCenter; width: 44; height: 22; preferredRendererType: Shape.CurveRenderer; ShapePath { strokeColor: m.hot; strokeWidth: 2.4; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap; PathPolyline { path: { const l = (m.metric[3].length > 2 ? m.metric[3] : Array.from({ length: 16 }, (_, i) => m.metric[1] * (0.9 + 0.1 * Math.sin(i)))).slice(-16), hi = Math.max(0.25, ...l), o = l.map((v, i) => Qt.point(2 + i * 40 / Math.max(1, l.length - 1), 20 - 18 * v / hi)); return o; } } } } L { text: m.metric[2] } } }
    Component { id: met3; MetB { pad: 4; Ring { anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; icon: m.metric[0]; value: m.metric[1]; ink: m.hot } } }

    Component { id: upt0; B { tip: Tr.t("Tiempo activo"); onClicked: m.open("activity", "use"); G { name: "timer" } L { text: Sys.upText } } }
    Component { id: upt1; B { tip: Tr.t("Tiempo activo"); onClicked: m.open("activity", "use"); L { text: Tr.t("Activo %1", Sys.upText) } } }
    Component { id: upt2; B { tip: Tr.t("Tiempo activo"); onClicked: m.open("activity", "use"); G { id: hg; name: "hourglass_bottom"; SequentialAnimation { running: m.run; loops: Animation.Infinite; PauseAnimation { duration: 2200 } AMed { target: hg; property: "rotation"; from: 0; to: 180 } PropertyAction { target: hg; property: "rotation"; value: 0 } } } L { text: Sys.upText } } }
    Component { id: upt3; B { tip: Tr.t("Tiempo activo"); onClicked: m.open("activity", "use"); Item { width: 24; height: 40; Rectangle { anchors.centerIn: parent; width: 24; height: 24; radius: 12; color: "transparent"; border.width: 2; border.color: Col.thin; NumberAnimation on rotation { running: m.run; from: 0; to: 360; duration: 2800; loops: Animation.Infinite } Rectangle { x: 8; y: -3; width: 8; height: 8; radius: 4; color: Col.t } } } L { text: Sys.upText } } }

    component LckB: B { tip: Tr.t("Bloquear"); onClicked: Env.run("lock") }
    Component { id: lck0; LckB { G { name: "lock" } } }
    Component { id: lck1; LckB { G { name: "lock" } L { text: Tr.t("Bloquear") } } }
    Component { id: lck2; LckB { pad: 2; Item { width: 36; height: 40; MShape { id: lk; property int at: 0; anchors.centerIn: parent; width: 36; height: 36; color: Col.pc; shape: Sh.order[at % 8]; Timer { interval: 1700; repeat: true; running: m.run; onTriggered: lk.at++ } } G { anchors.centerIn: parent; anchors.verticalCenter: undefined; name: "lock"; size: 18; color: Col.inkPc } } } }
    Component { id: lck3; LckB { Roll { run: m.run; model: ["lock_open", "lock"]; delegate: Component { Ic { name: modelData; size: 20 } } } } }

    // ---------------- ánimo: según lo cargado que va el equipo
    readonly property int stress: Sys.cpu > 0.85 || Sys.temp > 88 ? 2 : Sys.cpu > 0.5 || Sys.ram > 0.85 ? 1 : 0
    readonly property string face: ["mood", "sentiment_neutral", "sentiment_stressed"][stress]
    readonly property string faceText: [Tr.t("Tranquilo"), Tr.t("Ocupado"), Tr.t("Agobiado")][stress]
    Component { id: mod0; B { tip: m.faceText; G { name: m.face } } }
    Component { id: mod1; B { G { name: m.face } L { text: m.faceText } } }
    Component { id: mod2; B { tip: m.faceText; G { name: m.face; transform: Translate { id: jt } SequentialAnimation { running: m.run; loops: Animation.Infinite; NumberAnimation { target: jt; property: "y"; to: -4; duration: 260 / (1 + m.stress); easing.type: Easing.OutQuad } NumberAnimation { target: jt; property: "y"; to: 3; duration: 260 / (1 + m.stress); easing.type: Easing.InQuad } PauseAnimation { duration: 700 / (1 + m.stress * 2) } } } } }
    Component { id: mod3; B { tip: m.faceText; Roll { run: m.run; model: m.stress ? [m.face, "coffee"] : ["mood", "sentiment_calm", "sentiment_very_satisfied"]; delegate: Component { Ic { name: modelData; size: 20 } } } } }
}
