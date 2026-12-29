import QtQuick
import qs.core
import qs.ui

Page {
    LGroup {
        width: parent.width
        OptSeg { key: "lock.after"; title: Tr.t("Bloquear tras"); sub: Tr.t("Sin tocar el ratón ni el teclado"); options: [{ v: 5, t: "5 min" }, { v: 15, t: "15 min" }, { v: 30, t: "30 min" }, { v: 0, t: Tr.t("Nunca") }] }
        OptSeg { key: "lock.off"; title: Tr.t("Apagar las pantallas tras"); options: [{ v: 10, t: "10 min" }, { v: 20, t: "20 min" }, { v: 45, t: "45 min" }, { v: 0, t: Tr.t("Nunca") }] }
        OptSw { key: "lock.media"; title: Tr.t("Música en el bloqueo"); sub: Tr.t("Ver qué suena y pausarlo sin desbloquear") }
        Opt {
            title: Tr.t("Sesión lista al encender")
            sub: Tr.t("El escritorio carga detrás del bloqueo y aparece sin pantalla en negro. Tus programas arrancan antes de la contraseña")
            Btn { text: Cfg.d.lock.boot ? Tr.t("Desactivar") : Tr.t("Activar"); icon: "bolt"; onClicked: Env.run("term", "greeter", "direct", Cfg.d.lock.boot ? "off" : "on") }
        }
        Opt { title: Tr.t("Ver la pantalla de bloqueo"); sub: Tr.t("De prueba: se cierra sin contraseña"); Btn { text: Tr.t("Ver"); icon: "visibility"; onClicked: Env.run("lock", "preview") } Btn { kind: "filled"; text: Tr.t("Bloquear"); icon: "lock"; onClicked: Env.run("lock") } }
    }
}
