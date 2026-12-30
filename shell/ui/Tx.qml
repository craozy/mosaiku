import QtQuick
import qs.core

// el texto de siempre: plano (nada de HTML de fuera), recortado y con la letra elegida
Text {
    property real size: 15
    property int w: 400
    // en brutal, lo grande y grueso va en letra ancha: ocupa más, así que se dibuja algo menor
    readonly property bool loud: Mat.wide && w >= 700 && size >= 18
    font.family: loud ? "Krona One" : Mat.font
    font.pixelSize: loud ? Math.round(size * 0.78) : size
    font.weight: loud ? 400 : Mat.wide && w > 600 ? 600 : w
    font.variableAxes: Mat.wide && !loud && w > 600 ? ({ "wght": w }) : ({})         // su negrita, la de verdad: pedida por el peso saldría repintada
    color: Col.on
    textFormat: Text.PlainText
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
}
