pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.core

Singleton {
    readonly property var ad: Bluetooth.defaultAdapter
    readonly property bool there: !!ad
    readonly property bool on: ad?.enabled ?? false
    readonly property var devs: Array.from(ad?.devices?.values ?? []).filter(d => d.name || d.deviceName).sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired))
    readonly property var linked: devs.filter(d => d.connected)
    readonly property string icon: !on ? "bluetooth_disabled" : linked.length ? "bluetooth_connected" : "bluetooth"
    function toggle() { if (ad) ad.enabled = !ad.enabled; }
    function scan(v) { if (ad && ad.enabled) ad.discovering = v; }
    function kind(d) {
        const i = d.icon ?? "";
        return i.includes("head") || i.includes("audio") ? "headphones" : i.includes("mouse") ? "mouse" : i.includes("keyboard") ? "keyboard" : i.includes("gaming") ? "stadia_controller" : i.includes("phone") ? "smartphone" : "bluetooth";
    }
}
