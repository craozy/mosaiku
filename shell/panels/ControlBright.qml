import QtQuick
import qs.core
import qs.ui
import qs.services

// brillo de una pantalla, o de todas si no se dice cuál
Slid {
    property string which: ""
    value: ((which ? Extra.screens.find(s => s.id === which) : Extra.screens[0])?.value ?? 0) / 100
    tip: Tr.t("Brillo")
    onMoved: v => Extra.setBright(which, Math.max(0.01, v))
}
