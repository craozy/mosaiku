import QtQuick
import Quickshell
import Quickshell.Networking
import qs.core
import qs.ui
import qs.services

// redes wifi: unirse con contraseña, soltar y olvidar. Busca mientras se ve
Column {
    id: s
    spacing: 14
    property string open: ""            // la red desplegada
    readonly property bool scanning: Net.hasWifi && Net.wifi
    onScanningChanged: Net.scan(scanning)
    Component.onCompleted: { Net.failed = ""; Net.scan(scanning); }
    Component.onDestruction: Net.scan(false)
    Connections { target: Net; function onFailedChanged() { if (Net.failed) s.open = Net.failed; } }

    function psk(w) { return [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(w.security); }
    function press(w) {
        if (w.stateChanging) return;
        if (w.connected || psk(w) && !w.known) open = open === w.name ? "" : w.name;
        else if (w.known || Net.open(w)) { open = ""; Net.join(w, ""); }
    }

    LGroup {
        width: parent.width
        LItem { icon: Net.wifi && Net.hasWifi ? "wifi" : "wifi_off"; title: Tr.t("Wifi"); sub: !Net.hasWifi ? Tr.t("Este equipo no tiene wifi") : !Net.wifi ? Tr.t("Apagado") : Net.current ? Tr.t("Conectado a %1", Net.current.name) : Tr.t("Sin conectar"); Sw { tip: Tr.t("Wifi"); enabled: Net.hasWifi; on: Net.hasWifi && Net.wifi; onToggled: Net.toggle() } }
        LItem { visible: !!Net.wired; icon: "lan"; title: Tr.t("Por cable"); sub: Tr.t("Conectado") }
    }
    Head { visible: s.scanning && Net.nets.length > 0; text: Tr.t("Redes") }
    LGroup {
        visible: s.scanning
        width: parent.width
        Repeater {
            model: ScriptModel { values: s.scanning ? Net.nets : [] }
            LItem {
                id: r
                required property var modelData
                readonly property var w: modelData
                readonly property bool wide: s.open === w.name
                readonly property bool bad: Net.failed === w.name
                readonly property bool ask: wide && !w.connected && s.psk(w) && (!w.known || bad)
                press: true
                on: w.connected
                icon: Net.bars(w.signalStrength)
                title: w.name
                sub: w.stateChanging ? (w.connected ? Tr.t("Desconectando…") : Tr.t("Conectando…")) : w.connected ? Tr.t("Conectada") : bad ? Tr.t("No se pudo entrar: revisa la clave") : w.known ? Tr.t("Guardada") : Net.open(w) ? Tr.t("Abierta") : s.psk(w) ? Tr.t("Protegida") : Tr.t("De empresa: no se puede entrar desde aquí")
                onClicked: m => { if (m?.button === Qt.RightButton && w.known) s.open = wide ? "" : w.name; else s.press(w); }
                onWChanged: if (w.connected && ask) s.open = ""
                Load { visible: r.w.stateChanging; implicitWidth: 26; implicitHeight: 26; anchors.verticalCenter: parent.verticalCenter }
                Ic { visible: r.w.connected && !r.w.stateChanging; name: "check"; color: Col.inkSc; anchors.verticalCenter: parent.verticalCenter }
                Ic { visible: !r.w.connected && !r.w.known && !Net.open(r.w) && !r.w.stateChanging; name: "lock"; size: 18; color: Col.soft; anchors.verticalCenter: parent.verticalCenter }
                IcBtn { visible: !r.w.connected && r.w.known && !r.w.stateChanging; size: 34; icon: "more_vert"; tip: Tr.t("Más opciones"); onClicked: s.open = r.wide ? "" : r.w.name }
                body: Loader {
                    width: parent.width
                    active: r.wide && !r.w.stateChanging && (r.w.connected || r.w.known || r.ask)
                    height: item ? item.implicitHeight + 8 : 0
                    visible: active
                    sourceComponent: r.ask ? key : acts
                }
                Component {
                    id: key
                    Item {
                        implicitHeight: 46
                        Field {
                            id: f
                            y: 8
                            width: parent.width; height: 46
                            secret: true; hint: Tr.t("Escribe la clave")
                            color: Col.top
                            Component.onCompleted: grab()
                            readonly property bool ok: text.length >= 8 && text.length <= 64
                            onAccepted: if (ok) { const p = text; text = ""; Net.join(r.w, p); }
                            Keys.onEscapePressed: s.open = ""
                            IcBtn { id: eye; property bool see: false; size: 34; icon: see ? "visibility_off" : "visibility"; tip: see ? Tr.t("Ocultar la clave") : Tr.t("Ver la clave"); onClicked: { see = !see; f.secret = !see; f.grab(); } }
                            Btn { implicitHeight: 34; kind: "filled"; pad: 14; size: 14; enabled: f.ok; text: Tr.t("Unir"); onClicked: f.accepted() }
                        }
                    }
                }
                Component {
                    id: acts
                    Row {
                        topPadding: 8; spacing: 6
                        Btn { implicitHeight: 36; size: 14; kind: "filled"; text: r.w.connected ? Tr.t("Desconectar") : Tr.t("Conectar"); onClicked: { s.open = ""; if (r.w.connected) r.w.disconnect(); else Net.join(r.w, ""); } }
                        Btn { implicitHeight: 36; size: 14; kind: "text"; text: Tr.t("Olvidar"); onClicked: { s.open = ""; r.w.forget(); } }
                    }
                }
            }
        }
    }
    Row { visible: s.scanning; spacing: 12; leftPadding: 4; Load {} Tx { text: Tr.t("Buscando redes…"); color: Col.soft; anchors.verticalCenter: parent.verticalCenter } }
}
