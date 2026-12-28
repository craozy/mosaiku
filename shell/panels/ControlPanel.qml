import QtQuick
import Quickshell
import qs.core
import qs.ui
import qs.services

// panel de control. Ui.tab: quick, sound, screen, wifi, bt o tools
Layer {
    name: "panel"
    place: Cfg.d.bar.pos === "bottom" ? "br" : "tr"
    pad: 20
    content: Component {
        Item {
            id: p
            readonly property var tabs: ["quick", "sound", "screen", "wifi", "bt", "tools"]
            readonly property string tab: tabs.includes(Ui.tab) ? Ui.tab : "quick"
            property string sure: ""        // apagar, reiniciar y cerrar sesión se confirman
            property int was: 0
            property bool ready: false
            readonly property var ends: ({ logout: [Tr.t("¿Cerrar la sesión?"), Tr.t("Salir")], reboot: [Tr.t("¿Reiniciar?"), Tr.t("Reiniciar")], off: [Tr.t("¿Apagar?"), Tr.t("Apagar")] })
            implicitWidth: 380
            implicitHeight: flick.y + page.implicitHeight
            Behavior on implicitHeight { enabled: p.ready; AMed {} }
            focus: true
            Component.onCompleted: { was = tabs.indexOf(tab); forceActiveFocus(); Extra.loadBright(false); warm.start(); }
            Timer { id: warm; interval: 100; onTriggered: p.ready = true }
            onTabChanged: { const i = tabs.indexOf(tab); slide.from = i > was ? 40 : -40; was = i; sure = ""; flick.contentY = 0; forceActiveFocus(); if (ready) { slide.restart(); fade.restart(); } }
            onSureChanged: if (sure) no.forceActiveFocus(); else forceActiveFocus()
            function step(d) { Ui.tab = tabs[(tabs.indexOf(tab) + d + tabs.length) % tabs.length]; }
            Keys.onLeftPressed: step(-1)
            Keys.onRightPressed: step(1)
            Keys.onEscapePressed: e => { if (sure) sure = ""; else e.accepted = false; }

            Row {
                visible: !p.sure
                spacing: 8
                IcBtn { tonal: true; icon: "lock"; tip: Tr.t("Bloquear"); onClicked: { Ui.close(); Env.run("lock"); } }
                IcBtn { tonal: true; icon: "logout"; tip: Tr.t("Cerrar sesión"); onClicked: p.sure = "logout" }
                IcBtn { tonal: true; icon: "restart_alt"; tip: Tr.t("Reiniciar"); onClicked: p.sure = "reboot" }
                IcBtn { tonal: true; icon: "power_settings_new"; tip: Tr.t("Apagar"); onClicked: p.sure = "off" }
            }
            Row {
                visible: !p.sure
                anchors.right: parent.right
                spacing: 8
                IcBtn { icon: "settings"; tip: Tr.t("Ajustes"); onClicked: Ui.goSettings("") }
                IcBtn { icon: "close"; tip: Tr.t("Cerrar"); onClicked: Ui.close() }
            }
            Item {
                visible: p.sure !== ""
                width: parent.width; height: 40
                Tx { anchors { left: parent.left; leftMargin: 4; right: opts.left; rightMargin: 8; verticalCenter: parent.verticalCenter } text: p.ends[p.sure]?.[0] ?? ""; size: 17; w: 700 }
                Row {
                    id: opts
                    anchors.right: parent.right
                    spacing: 6
                    Btn { id: no; kind: "text"; text: Tr.t("Cancelar"); onClicked: p.sure = "" }
                    Btn { kind: "danger"; text: p.ends[p.sure]?.[1] ?? ""; onClicked: { const w = p.sure; Ui.close(); Env.run("power", w); } }
                }
            }
            Seg {
                y: 54
                width: parent.width
                h: 34; fill: true
                value: p.tab
                options: [{ v: "quick", i: "tune", tip: Tr.t("Rápido") }, { v: "sound", i: "volume_up", tip: Tr.t("Sonido") }, { v: "screen", i: "desktop_windows", tip: Tr.t("Pantalla") }, { v: "wifi", i: "wifi", tip: Tr.t("Wifi") }, { v: "bt", i: "bluetooth", tip: Tr.t("Bluetooth") }, { v: "tools", i: "construction", tip: Tr.t("Herramientas") }]
                onPick: v => Ui.tab = v
            }
            Flickable {
                id: flick
                // 4 px de más a los lados para que el borde del foco no se corte
                x: -4; y: 102
                width: parent.width + 8
                height: parent.height - y
                contentWidth: width
                contentHeight: page.implicitHeight
                interactive: contentHeight > height + 1
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                Loader {
                    id: page
                    x: 4
                    width: p.width
                    sourceComponent: [quick, sound, screen, wifi, bt, tools][p.tabs.indexOf(p.tab)]
                    onLoaded: if ("long" in item) item.long = Qt.binding(() => flick.interactive)
                    transform: Translate { id: shift }
                    NumberAnimation { id: slide; target: shift; property: "x"; to: 0; duration: Mo.off ? 0 : Mo.med.d; easing.type: Easing.OutCubic }
                    AFade { id: fade; target: page; property: "opacity"; from: 0; to: 1 }
                }
            }
            Component { id: quick; ControlQuick {} }
            Component { id: sound; ControlSound {} }
            Component { id: screen; ControlScreen {} }
            Component { id: wifi; ControlWifi {} }
            Component { id: bt; ControlBt {} }
            Component { id: tools; ControlTools {} }
        }
    }
}
