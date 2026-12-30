import QtQuick
import qs.core

// lista agrupada: la primera y la última fila redondean las esquinas de fuera (por su sitio: un Repeater las cría desordenadas)
Column {
    readonly property var rows: Array.from(visibleChildren).filter(c => c.isRow === true).sort((a, b) => a.y - b.y)
    // apagado se aclara de una vez: por partes se verían las capas de cada pieza
    layer.enabled: Mat.on && opacity < 1
    spacing: Mat.on ? 0 : 3
}
