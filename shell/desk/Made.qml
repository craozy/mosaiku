import QtQuick

// un fondo hecho por Mosaiku, a partir de su receta: { style, seed, size, colors (6), light, w, h, live }, y `shader` si la escena es de la persona. `t` va de 0 a `end`; `drift` lo mueve después
ShaderEffect {
    id: m
    property var recipe: ({})
    property real t: end
    property real drift: 0
    property size pixels: Qt.size(width * (Window.window?.devicePixelRatio ?? 1), height * (Window.window?.devicePixelRatio ?? 1))
    readonly property real end: 4.6
    readonly property var cs: recipe.colors ?? []
    readonly property real uT: t
    readonly property real uL: drift
    readonly property real uS: ((recipe.seed ?? 0) % 997) / 9.97
    readonly property real uZ: (recipe.size ?? 0) / 100
    readonly property int uK: Math.max(0, ["teselas", "dunas", "cintas"].indexOf(recipe.style))
    readonly property size uR: pixels
    readonly property real uM: recipe.light ? 0 : 1
    readonly property color c0: cs[0] ?? "black"
    readonly property color c1: cs[1] ?? "black"
    readonly property color c2: cs[2] ?? "black"
    readonly property color c3: cs[3] ?? "black"
    readonly property color c4: cs[4] ?? "black"
    readonly property color c5: cs[5] ?? "black"
    fragmentShader: recipe.shader ? "file://" + recipe.shader : Qt.resolvedUrl(["ciudad", "aurora", "mar", "bosque"].includes(recipe.style) ? "scenes/" + recipe.style + ".qsb" : "made.frag.qsb")
}
