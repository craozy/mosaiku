pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower
import qs.core

Singleton {
    id: b
    readonly property var main: UPower.displayDevice?.isLaptopBattery ? UPower.displayDevice : null
    readonly property var list: {
        const o = [];
        for (const d of UPower.devices?.values ?? []) {
            if (!d.ready || d.type === UPowerDeviceType.LinePower || !d.isPresent && d.isLaptopBattery) continue;
            if (d.percentage <= 0 && d.state === UPowerDeviceState.Unknown) continue;
            o.push({ name: d.isLaptopBattery ? Tr.t("Portátil") : d.model || Tr.t("Dispositivo"), icon: glyph(d), value: d.percentage, charging: d.state === UPowerDeviceState.Charging || d.state === UPowerDeviceState.PendingCharge, laptop: d.isLaptopBattery });
        }
        for (const d of Bt.linked) if (d.batteryAvailable && !o.some(x => x.name === d.name)) o.push({ name: d.name, icon: Bt.kind(d), value: d.battery, charging: false, laptop: false });
        return o.sort((x, y) => y.laptop - x.laptop);
    }
    readonly property bool there: list.length > 0
    readonly property var first: list[0] ?? null
    readonly property real value: first?.value ?? 0
    readonly property bool charging: first?.charging ?? false
    readonly property string icon: charging ? "battery_charging_full" : value > 0.9 ? "battery_full" : value > 0.6 ? "battery_5_bar" : value > 0.35 ? "battery_3_bar" : value > 0.15 ? "battery_2_bar" : "battery_alert"
    function glyph(d) {
        switch (d.type) {
        case UPowerDeviceType.Battery: return "laptop_windows";
        case UPowerDeviceType.Mouse: return "mouse";
        case UPowerDeviceType.Keyboard: return "keyboard";
        case UPowerDeviceType.GamingInput: return "stadia_controller";
        case UPowerDeviceType.Headset: case UPowerDeviceType.Headphones: return "headphones";
        case UPowerDeviceType.Phone: return "smartphone";
        default: return "battery_5_bar";
        }
    }
}
