import QtQuick
import qs.core
import qs.ui

// de dónde sale un paquete, o que ya está puesto
Rectangle {
    property string src
    property bool got: false
    readonly property bool aur: src === "aur"
    implicitWidth: t.implicitWidth + 20; implicitHeight: 24
    radius: Mat.on ? 8 : 12
    color: got ? Col.sc : aur ? Col.tc : Col.thin
    Rim {}
    Tx { id: t; anchors.centerIn: parent; size: 13; w: 600; text: parent.got ? Tr.t("Instalado") : parent.aur ? "AUR" : parent.src; color: parent.got ? Col.inkSc : parent.aur ? Col.inkTc : Col.on }
}
