pragma Singleton
import QtQuick
import Quickshell

// los sonidos de la interfaz: Snd.play("aviso"). Cuatro materiales con los mismos sonidos, y varias versiones de cada uno
// para que no se repitan. Suenan con pw-play: arranca en unos milisegundos y no deja nada abierto
Singleton {
    id: s
    readonly property var packs: [
        { v: "ceramica", t: Tr.t("Cerámica"), sub: Tr.t("Piezas que encajan"), i: "grid_view", shape: "square" },
        { v: "madera", t: Tr.t("Madera"), sub: Tr.t("Cálida y seca"), i: "forest", shape: "c6" },
        { v: "papel", t: Tr.t("Papel"), sub: Tr.t("Hojas y yemas de los dedos"), i: "note_stack", shape: "c4" },
        { v: "agua", t: Tr.t("Agua"), sub: Tr.t("Gotas pequeñas"), i: "water_drop", shape: "c9" }
    ]
    readonly property string pack: packs.some(p => p.v === Cfg.d.sounds.pack) ? Cfg.d.sounds.pack : packs[0].v
    // a qué grupo de Ajustes pertenece cada uno; el resto son de «touch»
    readonly property var kind: ({ aviso: "alerts", urgente: "alerts", descarta: "alerts", tiempo: "alerts", cargador: "alerts", bateria: "alerts",
        espacio: "windows", ventana: "windows", quita: "windows", abre: "windows", cierra: "windows", fondo: "windows",
        inicio: "session", bloquea: "session", desbloquea: "session", error: "session" })
    readonly property var many: ({ tecla: 5, barra: 2, paso: 4 })     // cuántas versiones hay; de los demás, 3
    property bool hush: false           // jugando: solo los avisos
    property var last: ({})

    // `which`: una versión concreta (de 0 a 1), para lo que sube y baja. Devuelve si va a sonar
    function play(id, which) {
        const k = kind[id] ?? "touch";
        if (Env.isGreeter || !Cfg.d.sounds.on || !Cfg.d.sounds[k] || hush && k !== "alerts") return false;
        const was = last[id], now = Date.now();
        // cerrar diez ventanas o dejar una tecla pulsada no son diez golpes a la vez
        if (was && now - was.t < 70) return true;
        const n = many[id] ?? 3;
        const i = which !== undefined ? Math.round(Math.max(0, Math.min(1, which)) * (n - 1)) : was ? (was.i + 1 + Math.floor(Math.random() * (n - 1))) % n : Math.floor(Math.random() * n);
        last[id] = { t: now, i: i };
        send(id, i);
        return true;
    }
    function send(id, i) {
        const v = Math.pow(Math.max(0, Math.min(100, Cfg.d.sounds.vol)) / 100, 1.5);
        Quickshell.execDetached(["pw-play", "--volume", v.toFixed(3), "--latency", "20ms", "--media-role", "Notification", "-P", "{ node.name = mosaiku-sonidos state.restore-props = false }", Quickshell.shellPath("../assets/sounds/" + pack + "/" + id + "-" + (i + 1) + ".opus")]);
    }
    // una muestra del material elegido, aunque algún grupo esté apagado
    function demo() { taste.at = 0; taste.restart(); }
    Timer {
        id: taste
        readonly property var list: [["ventana", 330], ["enciende", 380], ["tecla", 130], ["tecla", 170], ["barra", 420], ["aviso", 0]]
        property int at: 0
        interval: 1
        onTriggered: { const [id, wait] = list[at++]; s.send(id, at % 2); if (at < list.length) { interval = wait; restart(); } else interval = 1; }
    }
    // escribir: una tecla por letra; el texto no se mira
    function key(now, before) { if (now.length !== before) play(now.length > before && now.endsWith(" ") ? "barra" : "tecla"); }
}
