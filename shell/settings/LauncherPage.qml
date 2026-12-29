import QtQuick
import qs.core
import qs.services
import qs.ui

Page {
    SpotCard {
        title: Tr.t("Dónde se abre")
        value: Cfg.d.launcher.pos
        note: Tr.t("Toca un punto de la pantalla y pruébalo.")
        onPick: v => Cfg.set("launcher.pos", v)
        Btn { kind: "filled"; text: Tr.t("Abrir el lanzador"); onClicked: Ui.show("launcher", Hypr.screen) }
    }
    LGroup {
        width: parent.width
        OptSeg { key: "launcher.icons"; title: Tr.t("Iconos de las apps"); options: [{ v: "tint", t: Tr.t("A juego") }, { v: "original", t: Tr.t("Originales") }, { v: "letters", t: Tr.t("Iniciales") }] }
        OptSw { key: "launcher.recent"; title: Tr.t("Primero lo que más usas") }
    }
    Head { text: Tr.t("Apartados") }
    LGroup {
        width: parent.width
        Opt { icon: "apps"; title: Tr.t("Apps"); sub: Tr.t("Abrir programas"); Tx { text: Tr.t("Siempre"); color: Col.soft; height: 32; verticalAlignment: Text.AlignVCenter } }
        Part { part: "pkg"; key: "+"; icon: "deployed_code"; title: Tr.t("Paquetes"); sub: Tr.t("Buscar e instalar programas") }
        OptSw { visible: !Cfg.d.launcher.off.includes("pkg"); key: "launcher.aur"; icon: "groups"; title: Tr.t("Incluir AUR"); sub: Tr.t("Paquetes de la comunidad, después de los oficiales") }
        Part { part: "calc"; key: "="; icon: "calculate"; title: Tr.t("Cuenta"); sub: Tr.t("Hacer una cuenta") }
        Part { part: "cmd"; key: ">"; icon: "terminal"; title: Tr.t("Comando"); sub: Tr.t("Ejecutar un comando") }
        Part { part: "clip"; key: "/"; icon: "content_paste"; title: Tr.t("Portapapeles"); sub: Tr.t("Su atajo de teclado sigue funcionando") }
        Part { part: "emoji"; key: "!"; icon: "mood"; title: Tr.t("Emoji"); sub: Tr.t("Buscar y copiar") }
        Part { part: "color"; key: "#"; icon: "palette"; title: Tr.t("Color"); sub: Tr.t("Ver y convertir colores") }
        Part { part: "music"; key: "@"; icon: "music_note"; title: Tr.t("Música"); sub: Tr.t("Controlar lo que suena") }
    }
    // un apartado: el signo con el que se abre y su interruptor
    component Part: Opt {
        id: o
        property string part
        property string key
        readonly property bool on: !Cfg.d.launcher.off.includes(part)
        KeyCap { text: o.key; anchors.verticalCenter: parent.verticalCenter }
        Sw { on: o.on; tip: o.title; anchors.verticalCenter: parent.verticalCenter; onToggled: Cfg.set("launcher.off", o.on ? [...Cfg.d.launcher.off, o.part] : Cfg.d.launcher.off.filter(x => x !== o.part)) }
    }
}
