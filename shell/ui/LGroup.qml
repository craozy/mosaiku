import QtQuick

// lista agrupada: la primera y la última fila redondean las esquinas de fuera (por su sitio: un Repeater las cría desordenadas)
Column {
    readonly property var rows: Array.from(visibleChildren).filter(c => c.isRow === true).sort((a, b) => a.y - b.y)
    spacing: 3
}
