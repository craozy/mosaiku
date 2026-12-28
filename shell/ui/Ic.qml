import QtQuick
import qs.core

Text {
    property string name
    property real size: 22
    property bool fill: Cfg.d.icon_fill !== false
    text: name
    font.family: "Material Symbols Rounded"
    font.pixelSize: size
    font.variableAxes: ({ "FILL": fill ? 1 : 0, "opsz": Math.max(20, Math.min(48, size)) })
    color: Col.on
    textFormat: Text.PlainText
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    renderType: Text.NativeRendering       // con el de Qt, los trazos que se pisan al rellenar (FILL) salen agujereados
}
