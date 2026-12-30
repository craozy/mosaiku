import QtQuick
import Quickshell
import qs.core
import qs.ui
import qs.services

// lo que se ve bloqueado, igual en todas las pantallas; el estado es uno solo (auth)
Item {
    id: v
    required property var auth
    required property var kbd
    property string wall
    signal hidden_()                       // tapado por el mosaico: ya se puede abrir
    property bool in_: false
    Component.onCompleted: { in_ = true; pass.grab(); }
    function leave() { tiles.cover(); }
    Keys.onPressed: e => pass.take(e)

    SystemClock { id: clock; precision: SystemClock.Minutes }
    Wall { id: wallp; anchors.fill: parent; source: v.wall }
    readonly property color ink: wallp.has ? "white" : Col.on
    // en pantallas muy altas (4K sin escalar) crece; en las bajas encoge el reloj
    readonly property real k: Math.max(1, Math.min(2, height / 1200))
    readonly property real face: Math.max(170, Math.min(330, height / k - (card.visible ? 430 : 350)))

    Column {
        id: col
        anchors.centerIn: parent
        // en brutal, a un lado: en el centro va el personaje del fondo
        anchors.horizontalCenterOffset: Mat.raw && v.width > v.height * 1.5 ? -v.width * 0.25 : 0
        spacing: Mat.on ? 26 : 18
        scale: v.k
        opacity: v.in_ ? 1 : 0
        transform: Translate { y: v.in_ ? 0 : 28; Behavior on y { ASlow {} } }
        Behavior on opacity { AFade {} }

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: v.face; height: v.face
            Rectangle { visible: Mat.on; anchors.fill: parent; radius: 40; color: Col.mid; Relief { h: 12 } }
            MShape { visible: !Mat.on; anchors.fill: parent; shape: "c12"; color: Col.pc; turn: clock.minutes * 30; Behavior on turn { enabled: clock.minutes > 0; ASlow {} } }
            Column {
                anchors.centerIn: parent
                Repeater {
                    model: ["HH", "mm"]
                    Tx {
                        required property string modelData
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Tr.date(clock.date, modelData)
                        size: v.face * 0.315; w: 800
                        height: size * 0.86
                        color: Mat.on ? Col.pi : Col.inkPc
                        font.letterSpacing: -size * 0.05
                        font.features: ({ "tnum": 1 })
                    }
                }
            }
        }
        Tx { id: day; Rectangle { visible: Mat.raw; z: -1; anchors.fill: parent; anchors.margins: -10; anchors.leftMargin: -22; anchors.rightMargin: -22; radius: height / 2; color: Col.mid; Relief { h: Mat.pod } }
            anchors.horizontalCenter: parent.horizontalCenter; text: Tr.cap(Tr.date(clock.date, Tr.lang === "es" ? "dddd, d 'de' MMMM" : "dddd, MMMM d")); size: 22; w: 600; color: Mat.raw ? Col.on : v.ink }
        Pass {
            id: pass
            anchors.horizontalCenter: parent.horizontalCenter
            text: v.auth.pw
            echo: v.auth.echo
            busy: v.auth.busy
            hint: v.auth.free ? Tr.t("Pulsa Intro") : v.auth.prompt || Tr.t("Escribe tu contraseña")
            onEdited: t => v.auth.type(t)
            onAccepted: v.auth.send()
            onPressed: key => { if (key === Qt.Key_CapsLock || !v.auth.pw) v.kbd.check(); }
            Connections { target: v.auth; function onFailed() { pass.shake(); } }
        }
        Note {
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property bool caps: v.kbd.caps && v.auth.kind !== "bad"
            text: caps ? Tr.t("Las mayúsculas están activadas") : v.auth.note
            icon: caps ? "keyboard_capslock" : v.auth.icon
            kind: caps ? "warn" : v.auth.kind
        }
        Btn {
            anchors.horizontalCenter: parent.horizontalCenter
            kind: "filled"; implicitHeight: 48
            icon: "lock_open"; text: Tr.t("Desbloquear")
            enabled: !v.auth.busy
            onClicked: { v.auth.send(); pass.grab(); }
        }
        Rectangle {
            id: card
            visible: Cfg.d.lock.media && Media.there
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(440, info.implicitWidth + 32); height: 64
            radius: Mat.on ? 20 : 28
            color: Col.mid
            Relief { h: Mat.pod }
            Row {
                id: info
                anchors.centerIn: parent
                spacing: 12
                ShapeImage { width: 44; height: 44; source: Media.art; shape: Mat.on ? "square" : "c9"; anchors.verticalCenter: parent.verticalCenter }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(300, Math.max(120, t1.implicitWidth, t2.implicitWidth))
                    Tx { id: t1; text: Media.title; w: 700; width: parent.width }
                    Tx { id: t2; visible: text !== ""; text: Media.artist; size: 13; color: Col.soft; width: parent.width }
                }
                IcBtn { anchors.verticalCenter: parent.verticalCenter; tonal: true; icon: Media.playing ? "pause" : "play_arrow"; tip: Media.playing ? Tr.t("Pausa") : Tr.t("Seguir"); onClicked: Media.toggle() }
            }
        }
    }
    Tiles { id: tiles; anchors.fill: parent; onCovered: v.hidden_() }
}
