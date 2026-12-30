import QtQuick
import qs.core
import qs.ui
import qs.services
import qs.desk

// lo de todos los días: ocho botones, volumen, brillo y lo que suena
Column {
    id: q
    spacing: 14
    component T: ControlTile { width: (q.width - (Mat.on ? 10 : 6)) / 2 }
    Grid {
        columns: 2; columnSpacing: Mat.on ? 10 : 6; rowSpacing: columnSpacing
        T {
            readonly property bool cable: !Net.hasWifi && Net.online
            enabled: Net.hasWifi
            on: Net.hasWifi && Net.wifi
            icon: cable ? "lan" : Net.wifi ? "wifi" : "wifi_off"
            title: cable ? Tr.t("Red") : Tr.t("Wifi")
            sub: cable ? Net.name : !Net.hasWifi ? Tr.t("Sin adaptador") : !Net.wifi ? Tr.t("Apagado") : Net.current ? Net.current.name : Tr.t("Sin conectar")
            onClicked: Net.toggle()
            onMore: Ui.tab = "wifi"; deep: true
        }
        T {
            enabled: Bt.there || Bt.idle
            on: Bt.on
            icon: Bt.on ? "bluetooth" : "bluetooth_disabled"
            title: Tr.t("Bluetooth")
            sub: Bt.idle ? Tr.t("Servicio apagado") : !Bt.there ? Tr.t("Sin adaptador") : !Bt.on ? Tr.t("Apagado") : Bt.linked.length > 1 ? Tr.t("%1 conectados", Bt.linked.length) : Bt.linked.length ? Bt.linked[0].name : Tr.t("Sin conectar")
            onClicked: Bt.toggle()
            onMore: Ui.tab = "bt"; deep: true; fig: "clover"
        }
        T { deep: true; fig: "c12"; on: Cfg.d.noise.on; icon: on ? "noise_control_on" : "noise_control_off"; title: Tr.t("Micro sin ruido"); sub: on ? Tr.t("Activo") : Tr.t("Apagado"); onClicked: Env.run("noise", on ? "off" : "on"); onMore: Ui.tab = "sound" }
        T { fig: "c6"; on: Cfg.d.camera.on; icon: on ? "blur_on" : "videocam"; title: Tr.t("Cámara"); sub: !on ? Tr.t("Sin efectos") : Cfg.d.camera.effect === "image" ? Tr.t("Con otro fondo") : Tr.t("Fondo desenfocado"); onClicked: Env.run("camera", on ? "off" : "on") }
        T { fig: "gem"; on: Notifs.dnd; icon: on ? "do_not_disturb_on" : "notifications"; title: Tr.t("No molestar"); sub: on ? Tr.t("Activo") : Tr.t("Apagado"); onClicked: Cfg.set("notifs.dnd", !on) }
        T { deep: true; fig: "sun"; on: Cfg.d.night.on; icon: on ? "nightlight" : "light_mode"; title: Tr.t("Luz nocturna"); sub: on ? Cfg.d.night.temp + " K" : Tr.t("Apagada"); onClicked: Env.run("night", on ? "off" : "on"); onMore: Ui.tab = "screen" }
        T { on: Extra.awake; icon: on ? "coffee" : "bedtime"; title: Tr.t("Sin reposo"); sub: on ? Tr.t("Activo") : Tr.t("Apagado"); onClicked: Extra.awake = !Extra.awake }
        T { on: Game.on; icon: on ? "sports_esports" : "stadia_controller"; title: Tr.t("Modo juego"); sub: on ? Tr.t("Activo") : Tr.t("Apagado"); onClicked: Game.toggle() }
    }
    // los perfiles, si hay
    Flow {
        width: parent.width
        spacing: 6
        visible: Profiles.list.length > 0
        Repeater { model: Profiles.list; Chip { required property var modelData; icon: modelData.icon; text: modelData.name; on: Profiles.on(modelData); onClicked: if (!on) Profiles.apply(modelData) } }
    }
    Column {
        width: parent.width
        spacing: 10
        ControlVolume { width: parent.width }
        ControlBright { width: parent.width; icon: "brightness_6"; visible: Extra.screens.length > 0 }
    }
    PlayerCard { width: parent.width; visible: Media.there; flat: true }
}
