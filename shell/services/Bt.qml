pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import qs.core

Singleton {
    id: bt
    readonly property var ad: Bluetooth.defaultAdapter
    readonly property bool there: !!ad
    property bool hw: false             // hay adaptador, lo maneje alguien o no
    readonly property bool idle: hw && !there       // el servicio (bluez) falta o está apagado
    Process { running: true; command: ["sh", "-c", "ls /sys/class/bluetooth 2>/dev/null"]; stdout: StdioCollector { onStreamFinished: bt.hw = text.trim() !== "" } }
    // systemd pide la contraseña con la ventana de siempre; la interfaz solo busca el servicio al nacer, así que se reinicia
    function wake() { Quickshell.execDetached(["sh", "-c", "systemctl enable --now bluetooth.service && exec \"$1\" restart", "sh", Env.bin]); }
    readonly property bool on: ad?.enabled ?? false
    readonly property var devs: Array.from(ad?.devices?.values ?? []).filter(d => d.name || d.deviceName).sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired))
    readonly property var linked: devs.filter(d => d.connected)
    readonly property string icon: !on ? "bluetooth_disabled" : linked.length ? "bluetooth_connected" : "bluetooth"
    function toggle() { if (ad) ad.enabled = !ad.enabled; else if (idle) wake(); }
    function scan(v) { if (ad && ad.enabled) ad.discovering = v; }
    function kind(d) {
        const i = d.icon ?? "";
        return i.includes("head") || i.includes("audio") ? "headphones" : i.includes("mouse") ? "mouse" : i.includes("keyboard") ? "keyboard" : i.includes("gaming") ? "stadia_controller" : i.includes("phone") ? "smartphone" : "bluetooth";
    }
}
