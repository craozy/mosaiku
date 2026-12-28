import QtQuick
import qs.core

// el texto de siempre: plano (nada de HTML de fuera), recortado y con la letra elegida
Text {
    property real size: 15
    property int w: 400
    font.family: Cfg.d.font || "Google Sans Flex"
    font.pixelSize: size
    font.weight: w
    color: Col.on
    textFormat: Text.PlainText
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
}
