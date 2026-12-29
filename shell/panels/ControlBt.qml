import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.core
import qs.ui
import qs.services

// dispositivos Bluetooth: conectar, emparejar y olvidar
Column {
    id: s
    spacing: 14
    property string open: ""
    property string want: ""            // el que se está emparejando: al acabar cambia de lista, y allí se conecta solo
    readonly property var mine: Bt.on ? Bt.devs.filter(d => d.paired || d.connected) : []
    readonly property var near: Bt.on ? Bt.devs.filter(d => !d.paired && !d.connected) : []
    readonly property bool scanning: Bt.ad?.discovering ?? false
    Component.onDestruction: Bt.scan(false)

    component Dev: LItem {
        id: r
        required property var modelData
        readonly property var d: modelData
        property bool trying: false     // lo pidió la persona: si no sale, se dice
        property bool bad: false
        readonly property bool busy: d.pairing || d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting
        readonly property bool paired: d.paired
        readonly property bool wide: s.open === d.address
        function link() { if (!paired || s.want !== d.address) return; s.want = ""; d.trusted = true; if (!d.connected) { trying = true; d.connect(); } }
        onPairedChanged: link()
        Component.onCompleted: link()
        onBusyChanged: if (!busy && trying) late.restart()
        Timer { id: late; interval: 900; onTriggered: if (!r.busy) { r.trying = false; r.bad = !r.d.connected; if (s.want === r.d.address) s.want = ""; } }
        press: true
        on: d.connected
        icon: Bt.kind(d)
        title: d.name || d.deviceName
        sub: bad && !busy && !d.connected ? (d.paired ? Tr.t("No responde. Enciéndelo y acércalo") : Tr.t("No se pudo emparejar. Ponlo en modo de emparejamiento")) : d.pairing ? Tr.t("Emparejando…") : d.state === BluetoothDeviceState.Connecting ? Tr.t("Conectando…") : d.state === BluetoothDeviceState.Disconnecting ? Tr.t("Desconectando…") : d.connected ? Tr.t("Conectado") + (d.batteryAvailable ? " · " + Math.round(d.battery * 100) + " %" : "") : d.paired ? Tr.t("Sin conectar") : Tr.t("Pulsa para emparejarlo")
        onClicked: m => {
            bad = false;
            if (m?.button === Qt.RightButton && d.paired) s.open = wide ? "" : d.address;
            else if (busy) { trying = false; s.want = ""; if (d.pairing) d.cancelPair(); }
            else if (d.connected) d.disconnect();
            else if (d.paired) { trying = true; d.connect(); }
            else { trying = true; s.want = d.address; d.pair(); }
        }
        Load { visible: r.busy; implicitWidth: 26; implicitHeight: 26; anchors.verticalCenter: parent.verticalCenter }
        Ic { visible: r.on && !r.busy; name: "check"; color: Col.inkSc; anchors.verticalCenter: parent.verticalCenter }
        IcBtn { visible: r.d.paired; size: 34; icon: "more_vert"; ink: r.on ? Col.inkSc : Col.soft; tip: Tr.t("Más opciones"); onClicked: s.open = r.wide ? "" : r.d.address }
        body: Row { visible: r.wide; height: visible ? implicitHeight : 0; topPadding: 8; spacing: 6; Btn { implicitHeight: 36; size: 14; kind: "danger"; text: Tr.t("Olvidar"); onClicked: { s.open = ""; r.d.forget(); } } }
    }

    LGroup {
        width: parent.width
        LItem { icon: Bt.on ? "bluetooth" : "bluetooth_disabled"; title: Tr.t("Bluetooth"); sub: Bt.idle ? Tr.t("El servicio está apagado: enciéndelo aquí") : !Bt.there ? Tr.t("Este equipo no tiene Bluetooth") : !Bt.on ? Tr.t("Apagado") : Bt.ad.discoverable ? Tr.t("Visible como «%1»", Bt.ad.name) : Tr.t("Este equipo se llama «%1»", Bt.ad.name); Sw { tip: Tr.t("Bluetooth"); enabled: Bt.there || Bt.idle; on: Bt.on; onToggled: Bt.toggle() } }
    }
    Head { visible: Bt.on; text: Tr.t("Tus dispositivos") }
    LGroup {
        visible: Bt.on
        width: parent.width
        LItem { visible: !s.mine.length; icon: "bluetooth_searching"; title: Tr.t("Aún no hay ninguno") }
        Repeater { model: ScriptModel { values: s.mine } Dev {} }
    }
    Head { visible: s.near.length > 0; text: Tr.t("Cerca") }
    LGroup {
        visible: s.near.length > 0
        width: parent.width
        Repeater { model: ScriptModel { values: s.near } Dev {} }
    }
    Row {
        visible: Bt.on
        spacing: 12
        Btn { icon: s.scanning ? "close" : "search"; text: s.scanning ? Tr.t("Dejar de buscar") : Tr.t("Buscar otros"); onClicked: Bt.scan(!s.scanning) }
        Load { visible: s.scanning }
    }
}
