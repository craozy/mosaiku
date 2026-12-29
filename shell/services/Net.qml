pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import qs.core

Singleton {
    id: n
    readonly property bool there: Networking.backend !== NetworkBackendType.None
    readonly property var devs: Networking.devices?.values ?? []
    readonly property var wifiDev: devs.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wired: devs.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    // sin NetworkManager la red puede llevarla otro: se mira por dónde sale, para no decir que no hay
    property string route: ""
    readonly property bool other: !there && route !== ""
    FileView { id: rt; path: n.there ? "" : "/proc/net/route"; printErrors: false; onLoaded: n.route = text().split("\n").map(l => l.split("\t")).find(c => c[1] === "00000000")?.[0] ?? "" }
    Timer { running: !n.there; repeat: true; interval: 10000; onTriggered: rt.reload() }
    readonly property bool wifi: Networking.wifiEnabled
    readonly property bool hasWifi: !!wifiDev
    readonly property var nets: {
        const by = {};
        for (const w of wifiDev?.networks?.values ?? []) if (w.name && (!by[w.name] || w.connected || w.signalStrength > by[w.name].signalStrength)) by[w.name] = w;
        return Object.values(by).sort((a, b) => (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength));
    }
    readonly property var current: nets.find(w => w.connected) ?? null
    readonly property string name: current?.name ?? (wired ? Tr.t("Por cable") : other ? Tr.t("Conectado") : "")
    readonly property bool online: !!current || !!wired || other
    readonly property string icon: other ? (route.startsWith("w") ? "wifi" : "lan") : wired && !current ? "lan" : !wifi && hasWifi ? "wifi_off" : current ? bars(current.signalStrength) : hasWifi ? "signal_wifi_0_bar" : "wifi_off"
    property string failed: ""

    function bars(s) { return s > 0.66 ? "wifi" : s > 0.33 ? "wifi_2_bar" : "wifi_1_bar"; }
    function open(w) { return w.security === WifiSecurityType.Open || w.security === WifiSecurityType.Owe; }
    function toggle() { if (hasWifi) Networking.wifiEnabled = !Networking.wifiEnabled; }
    function scan(on) { if (wifiDev) wifiDev.scannerEnabled = on; }
    function join(w, psk) {
        failed = "";
        if (psk) w.connectWithPsk(psk); else w.connect();
    }
    Instantiator {
        model: n.nets
        Connections { required property var modelData; target: modelData; function onConnectionFailed(reason) { n.failed = modelData.name; } }
    }
}
