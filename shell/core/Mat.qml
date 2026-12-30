pragma Singleton
import QtQuick
import Quickshell

// de qué está hecho todo: plano, como siempre, en relieve o brutal. Los dos últimos tienen tres alturas: losa (lo que contiene), tecla (lo que se pulsa)
// y surco (lo que guarda algo dentro). En relieve la luz viene de arriba; en brutal hay contorno y una sombra dura en diagonal.
// Lo dice el tema, para que cambie a la vez que los colores
Singleton {
    id: m
    readonly property bool raw: Col.brutal
    readonly property bool on: raw || Col.j.material === "relief"           // las piezas tienen canto
    readonly property string font: Cfg.d.font || (raw ? "Plus Jakarta Sans" : on ? "Rubik" : "Google Sans Flex")
    readonly property bool wide: raw && !Cfg.d.font     // los títulos, en letra ancha
    readonly property real slab: raw ? 7 : 8          // lo que sobresale cada pieza
    readonly property real pod: raw ? 4 : 5
    readonly property real key: 3
    // la base fuerte: el dock, los aros y las perillas
    readonly property color ink: raw ? "#151217" : Col.light ? "#4b4b4c" : "#232324"
    readonly property color paper: "#fffdf6"
    readonly property color knob: raw && Col.light ? paper : ink         // la perilla de un deslizador
    readonly property color red: raw ? "#ff6b57" : Col.t        // lo que apaga, borra o urge
    readonly property color inkRed: raw ? "#151217" : Col.inkT
    readonly property color rim: Col.j.edge ?? "#151217"         // el contorno de «brutal», y su grueso
    readonly property real bw: 2.5
    readonly property color face: "#f3e7da"
    readonly property color faceInk: "#2f2d2c"
    readonly property color deep: raw ? ink : tone(Col.p, 1.2, 0.25)      // el acento, para escribir sobre la cara clara
    readonly property color rail: raw ? Col.high : on ? (Col.light ? "#d9c7b4" : "#5a5856") : Col.sc        // lo que falta por llenar de un anillo o una onda
    readonly property color cast: raw ? "transparent" : Col.light ? Qt.rgba(0.35, 0.26, 0.17, 0.26) : Qt.rgba(0, 0, 0, 0.5)

    function tone(c, s, l) { return Qt.hsla(Math.max(0, c.hslHue), Math.min(1, c.hslSaturation * s), Math.max(0, Math.min(1, l)), 1); }
    // el canto de una pieza de ese color, su filo con luz y el fondo de un surco
    function edge(c) { if (raw) return rim; const l = c.hslLightness; return l > 0.8 ? tone(c, 0.5, l * 0.79) : l < 0.4 ? tone(c, 1, l * 0.46) : Qt.darker(c, 1.5); }
    function shine(c) { const l = c.hslLightness; return l > 0.8 ? tone(c, 1.2, l + (1 - l) * 0.72) : l < 0.4 ? tone(c, 1, l + 0.12) : tone(c, 1.1, l + 0.2); }
    function shade(c) { const l = c.hslLightness; return l > 0.8 ? tone(c, 0.45, l * 0.84) : l < 0.4 ? tone(c, 1, l * 0.5) : Qt.darker(c, 1.28); }
    function mix(a, b, k) { return Qt.rgba(a.r + (b.r - a.r) * k, a.g + (b.g - a.g) * k, a.b + (b.b - a.b) * k, 1); }
    // la esquina de una tecla de esa altura
    function round(h) { return raw ? h / 2 : Math.min(16, h * 0.33); }
    // la esquina: r en plano, k en relieve y b en brutal
    function pick(r, k, b) { return raw ? b : on ? k : r; }

    // en brutal cada panel tiene su color, siempre el mismo. A los conocidos se les da uno; el resto sale de su nombre
    readonly property var seats: ({ clock: 0, calendar: 1, weather: 2, media: 4, stats: 3, cava: 4, batteries: 0, note: 1, lyrics: 2, disc: 3, discord: 3, countdown: 1, quote: 4, text: 2, guestbook: 0, activity: 1, avatar: 2, date: 0,
        panel: 0, notifs: 2, timer: 3, launcher: 3, clip: 3, wall: 4, updates: 1, news: 2, battery: 4, privacy: 0, tray: 2, barmenu: 1, deskmenu: 1, capture: 4, bar: 4, set: 0, side: 1, osd: 4, dock: 4, tip: 4 })
    function seat(k) { if (k in seats) return seats[k]; let n = 0; for (let i = 0; i < k.length; i++) n += k.charCodeAt(i); return n % 5; }
    function paint(k, c) { return raw ? Col.j["paint_" + seat(k)] ?? c : c; }
    readonly property var brights: ["#ffd93d", "#7fd0fa", "#ff9fe0", "#6fdc8c", "#ffb454", "#c3ee5f"]
    function bright(k) { let n = 0; for (let i = 0; i < k.length; i++) n = (n * 31 + k.charCodeAt(i)) % 997; return brights[n % brights.length]; }
}
