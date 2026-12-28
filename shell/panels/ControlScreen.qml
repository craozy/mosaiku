import QtQuick
import qs.core
import qs.ui
import qs.services

// brillo de cada pantalla, luz nocturna y mantenerla encendida
Column {
    id: s
    spacing: 14
    property bool long: false           // no cabe: la rueda desplaza en vez de mover los deslizadores
    readonly property bool link: Cfg.d.bright_link !== false && Extra.screens.length > 1
    Head { text: Tr.t("Brillo") }
    LGroup {
        width: parent.width
        LItem { visible: !Extra.screens.length; icon: "brightness_6"; title: Tr.t("Sin control de brillo"); sub: Tr.t("En algunos monitores hay que activar DDC/CI en su menú"); lines: 3; Btn { kind: "text"; pad: 10; text: Tr.t("Buscar"); onClicked: Extra.loadBright(true) } }
        Repeater {
            model: Extra.screens.map(x => x.id)
            LItem {
                id: r
                required property string modelData
                readonly property var it: Extra.screens.find(x => x.id === modelData) ?? null
                icon: modelData.startsWith("bl:") ? "laptop_windows" : "desktop_windows"
                title: it?.name ?? ""
                body: ControlBright { wheel: !s.long; width: parent.width; which: s.link ? "" : r.modelData; value: (r.it?.value ?? 0) / 100 }
            }
        }
    }
    Head { text: Tr.t("Pantalla") }
    LGroup {
        width: parent.width
        LItem { visible: Extra.screens.length > 1; icon: "link"; title: Extra.screens.length === 2 ? Tr.t("Mover los dos a la vez") : Tr.t("Mover todos a la vez"); Sw { tip: Tr.t("Mover todos a la vez"); on: s.link; onToggled: Cfg.set("bright_link", !on) } }
        LItem { icon: "nightlight"; title: Tr.t("Luz nocturna"); Sw { tip: Tr.t("Luz nocturna"); on: Cfg.d.night.on; onToggled: Env.run("night", on ? "off" : "on") } }
        LItem {
            icon: "thermostat"; title: Tr.t("Calidez") + " · " + heat.kelvin(heat.shown) + " K"
            // a la derecha, más cálida: de 6500 a 1500 K
            body: Slid { wheel: !s.long;
                id: heat
                property real to: -1
                width: parent.width
                tip: Tr.t("Calidez")
                dim: !Cfg.d.night.on
                step: 0.02
                value: to >= 0 ? to : (6500 - Cfg.d.night.temp) / 5000
                showValue: false
                function kelvin(v) { return Math.round((6500 - v * 5000) / 100) * 100; }
                onMoved: v => to = v
                onDone: v => { if (Cfg.d.night.on) send.restart(); else Cfg.set("night.temp", kelvin(v)); }
                Timer { id: send; interval: 200; onTriggered: Env.run("night", heat.kelvin(heat.to)) }
            }
        }
        LItem { icon: "coffee"; title: Tr.t("Mantener encendida"); Sw { tip: Tr.t("Mantener encendida"); on: Extra.awake; onToggled: Extra.awake = !Extra.awake } }
    }
}
