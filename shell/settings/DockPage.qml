import QtQuick
import Quickshell
import qs.core
import qs.ui

Page {
    LGroup {
        width: parent.width
        OptSw { key: "dock.on"; title: Tr.t("Mostrar el dock") }
    }
    LGroup {
        width: parent.width
        visible: Cfg.d.dock.on
        OptSeg { key: "dock.pos"; title: Tr.t("Posición del dock"); options: [{ v: "left", t: Tr.t("Izquierda") }, { v: "bottom", t: Tr.t("Abajo") }, { v: "right", t: Tr.t("Derecha") }] }
        OptSeg { visible: Quickshell.screens.length > 1; key: "dock.screens"; title: Tr.t("En qué pantallas"); options: [{ v: "all", t: Tr.t("En todas") }, ...Quickshell.screens.map(s => ({ v: s.name, t: s.name }))] }
        OptSeg { key: "dock.size"; title: Tr.t("Tamaño"); options: [{ v: 44, t: Tr.t("Pequeño") }, { v: 56, t: Tr.t("Mediano") }, { v: 68, t: Tr.t("Grande") }] }
        OptSeg { key: "dock.hide"; title: Tr.t("Esconderse"); options: [{ v: "never", t: Tr.t("Nunca") }, { v: "smart", t: Tr.t("Si estorba") }, { v: "always", t: Tr.t("Siempre") }] }
        OptSw { key: "dock.magnify"; title: Tr.t("Ampliar al pasar") }
        OptSw { key: "dock.previews"; title: Tr.t("Vista previa de ventanas") }
        OptSw { key: "dock.badges"; title: Tr.t("Avisos sobre los iconos") }
    }
}
