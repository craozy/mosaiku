import QtQuick
import Quickshell
import qs.core
import qs.ui

// lo que se ve en la pantalla de acceso, igual en todos los monitores; el estado es uno solo (g)
Item {
    id: v
    required property var g
    required property var kbd
    property bool in_: false
    Component.onCompleted: { in_ = true; pass.grab(); }
    Keys.onPressed: e => { if (!menu.open) pass.take(e); }
    Keys.onEscapePressed: { if (menu.open) menu.hide(); else if (g.naming || g.prompt) g.pick(g.user || g.users[0]?.id || ""); else if (g.fake) Qt.quit(); }
    readonly property real k: height > 1200 ? Math.min(2, height / 1200) : Math.min(1, width / 780, height / 600)

    Wall { id: wall; anchors.fill: parent; source: Col.rev > 0 ? "file://" + Env.greeter + "/theme/wall.jpg" : "" }
    readonly property color ink: wall.has ? "white" : Col.on

    Column {
        id: col
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: Mat.raw && v.width > v.height * 1.5 ? -v.width * 0.25 : 0
        spacing: Mat.on ? 24 : 18
        scale: v.k
        opacity: v.in_ ? 1 : 0
        transform: Translate { y: v.in_ ? 0 : 28; Behavior on y { ASlow {} } }
        Behavior on opacity { AFade {} }

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 150; height: 150
            Dial { visible: Mat.on; anchors.fill: parent; Rectangle { anchors.fill: parent; radius: width / 2; color: Col.p } }
            MShape { anchors.fill: parent; shape: v.g.naming ? "c12" : "c9"; color: Col.tc; visible: !face.visible && !Mat.on }
            Tx { anchors.centerIn: parent; visible: !face.visible && !v.g.naming; text: (v.g.who.name[0] ?? "").toUpperCase(); size: 64; w: 700; color: Mat.on ? Col.inkP : Col.inkTc }
            Ic { anchors.centerIn: parent; visible: v.g.naming; name: "person_add"; size: 64; color: Mat.on ? Col.inkP : Col.inkTc }
            ShapeImage { id: face; anchors.fill: parent; anchors.margins: Mat.on ? 16 : 0; shape: Mat.on ? "circle" : "c9"; visible: v.g.who.face !== "" && !v.g.naming; source: v.g.who.face; icon: "person" }
        }
        Item {
            id: name
            anchors.horizontalCenter: parent.horizontalCenter
            width: nameRow.width; height: 44
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: Tr.t("Cambiar de usuario")
            Rectangle { visible: Mat.raw; anchors.fill: parent; anchors.leftMargin: -20; anchors.rightMargin: -14; anchors.topMargin: -4; anchors.bottomMargin: -4; radius: height / 2; color: Col.mid; Relief { h: Mat.pod } }
            function open() { menu.value = v.g.user; menu.rows = [...v.g.users.map(u => ({ v: u.id, t: u.name, s: u.name === u.id ? "" : u.id, i: "person" })), { v: null, t: Tr.t("Otro usuario"), i: "person_add" }]; menu.act = x => x === null ? v.g.other() : v.g.pick(x); menu.show(name); }
            Keys.onReturnPressed: open()
            Keys.onSpacePressed: open()
            Rectangle { anchors.fill: parent; anchors.leftMargin: -14; anchors.rightMargin: -8; radius: 22; color: v.ink; opacity: nameArea.containsMouse ? 0.12 : 0; Behavior on opacity { AFade {} } }
            Rectangle { anchors.fill: parent; anchors.leftMargin: -14; anchors.rightMargin: -8; radius: 22; color: "transparent"; border.width: 3; border.color: Col.t; visible: name.activeFocus }
            Row {
                id: nameRow
                spacing: 4
                anchors.verticalCenter: parent.verticalCenter
                Tx { text: v.g.naming ? Tr.t("Otro usuario") : v.g.who.name; size: 30; w: 700; color: Mat.raw ? Col.on : v.ink; width: Math.min(implicitWidth, 460) }
                Ic { name: "expand_more"; size: 28; color: Mat.raw ? Col.on : v.ink; anchors.verticalCenter: parent.verticalCenter }
            }
            MouseArea { id: nameArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: name.open() }
        }
        Pass {
            id: pass
            anchors.horizontalCenter: parent.horizontalCenter
            text: v.g.pw
            echo: v.g.echo
            busy: v.g.busy
            hint: v.g.prompt || Tr.t("Escribe tu contraseña")
            onEdited: t => v.g.type(t)
            onAccepted: v.g.send()
            onPressed: key => { if (key === Qt.Key_CapsLock || !v.g.pw) v.kbd.check(); }
            Connections { target: v.g; function onFailed() { pass.shake(); } function onBusyChanged() { if (!v.g.busy) pass.grab(); } function onUserChanged() { pass.grab(); } function onNamingChanged() { pass.grab(); } }
        }
        Note {
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property bool caps: v.kbd.caps && v.g.kind !== "bad"
            text: caps ? Tr.t("Las mayúsculas están activadas") : v.g.note
            icon: caps ? "keyboard_capslock" : v.g.icon
            kind: caps ? "warn" : v.g.kind
        }
        Btn {
            anchors.horizontalCenter: parent.horizontalCenter
            kind: "filled"; implicitHeight: 48; pad: 26
            text: v.g.naming ? Tr.t("Seguir") : Tr.t("Entrar")
            enabled: !v.g.busy
            onClicked: { v.g.send(); pass.grab(); }
        }
        Item { width: 1; height: 2 }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10
            Seg {
                visible: v.g.sessions.length <= 4
                value: v.g.chosen?.id
                options: v.g.sessions.map(s => ({ v: s.id, t: s.name }))
                onPick: x => { v.g.session = x; pass.grab(); }
            }
            Btn {
                id: ses
                visible: v.g.sessions.length > 4
                icon: "desktop_windows"; text: v.g.chosen?.name ?? ""
                onClicked: { menu.value = v.g.chosen?.id; menu.rows = v.g.sessions.map(s => ({ v: s.id, t: s.name, i: s.exec ? "desktop_windows" : "terminal" })); menu.act = x => v.g.session = x; menu.show(ses); }
            }
            Btn { visible: v.kbd.layouts.length > 1; icon: "keyboard"; text: v.kbd.layout; pad: 14; Accessible.name: Tr.t("Distribución del teclado: %1", v.kbd.layout); onClicked: { v.kbd.next(); pass.grab(); } }
            Btn { icon: "translate"; text: Tr.lang.toUpperCase(); pad: 14; Accessible.name: Tr.t("Idioma"); onClicked: { v.g.setLang(Tr.lang === "es" ? "en" : "es"); pass.grab(); } }
            IcBtn { tonal: true; icon: "bedtime"; tip: Tr.t("Suspender"); onClicked: v.power("suspend") }
            IcBtn { tonal: true; icon: "restart_alt"; tip: Tr.t("Reiniciar"); onClicked: v.power("reboot") }
            IcBtn { tonal: true; icon: "power_settings_new"; tip: Tr.t("Apagar"); onClicked: v.power("poweroff") }
        }
    }
    function power(what) { if (!g.fake) Quickshell.execDetached(["systemctl", what]); }

    Pick { id: menu; property var act: null; onPick: x => { act(x); pass.grab(); } onOpenChanged: if (!open) pass.grab() }
    Tiles { id: tiles; anchors.fill: parent; z: 9; melt: true; onCovered: v.g.launch() }
    Connections { target: v.g; function onReadyChanged() { if (v.g.ready) tiles.cover(); else tiles.clear(); } }
}
