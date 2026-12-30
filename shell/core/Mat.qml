pragma Singleton
import QtQuick
import Quickshell

// de qué está hecho todo: plano, como siempre, o en relieve. En relieve hay tres alturas: losa (lo que contiene), tecla (lo que se pulsa)
// y surco (lo que guarda algo dentro). La luz viene de arriba. Lo dice el tema, para que cambie a la vez que los colores
Singleton {
    id: m
    readonly property bool on: Col.j.material === "relief"
    readonly property string font: Cfg.d.font || (on ? "Rubik" : "Google Sans Flex")
    readonly property real slab: 8          // lo que sobresale cada pieza
    readonly property real pod: 5
    readonly property real key: 3
    // la base fuerte: el dock, los aros y las perillas
    readonly property color ink: Col.light ? "#4b4b4c" : "#232324"
    readonly property color face: "#f3e7da"
    readonly property color faceInk: "#2f2d2c"
    readonly property color deep: tone(Col.p, 1.2, 0.25)      // el acento, para escribir sobre la cara clara
    readonly property color rail: on ? (Col.light ? "#d9c7b4" : "#5a5856") : Col.sc        // lo que falta por llenar de un anillo o una onda
    readonly property color cast: Col.light ? Qt.rgba(0.35, 0.26, 0.17, 0.26) : Qt.rgba(0, 0, 0, 0.5)

    function tone(c, s, l) { return Qt.hsla(Math.max(0, c.hslHue), Math.min(1, c.hslSaturation * s), Math.max(0, Math.min(1, l)), 1); }
    // el canto de una pieza de ese color, su filo con luz y el fondo de un surco
    function edge(c) { const l = c.hslLightness; return l > 0.8 ? tone(c, 0.5, l * 0.79) : l < 0.4 ? tone(c, 1, l * 0.46) : Qt.darker(c, 1.5); }
    function shine(c) { const l = c.hslLightness; return l > 0.8 ? tone(c, 1.2, l + (1 - l) * 0.72) : l < 0.4 ? tone(c, 1, l + 0.12) : tone(c, 1.1, l + 0.2); }
    function shade(c) { const l = c.hslLightness; return l > 0.8 ? tone(c, 0.45, l * 0.84) : l < 0.4 ? tone(c, 1, l * 0.5) : Qt.darker(c, 1.28); }
    function mix(a, b, k) { return Qt.rgba(a.r + (b.r - a.r) * k, a.g + (b.g - a.g) * k, a.b + (b.b - a.b) * k, 1); }
    // la esquina de una tecla de esa altura
    function round(h) { return Math.min(16, h * 0.33); }
}
