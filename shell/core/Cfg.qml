pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// ajustes: defaults.json debajo, settings.json encima. Se leen con Cfg.d.bar.pos y se cambian con Cfg.set("bar.pos", "bottom")
Singleton {
    id: cfg
    // se leen al nacer, no cuando avisa el archivo: nadie debe ver un ajuste sin definir
    readonly property var base: JSON.parse(defs.text())
    property var mine: ({})
    readonly property var d: merge(base, mine)
    property bool broken: false

    function merge(a, b) {
        const out = Object.assign({}, a);
        for (const k in b) {
            const x = a[k], y = b[k];
            if (x !== null && typeof x === "object" && !Array.isArray(x) && Object.keys(x).length) {
                if (y !== null && typeof y === "object" && !Array.isArray(y)) out[k] = k === "layout" || k === "mods" ? Object.assign({}, x, y) : merge(x, y);
            } else if (x === undefined || (typeof x === typeof y && Array.isArray(x) === Array.isArray(y))) out[k] = y;
        }
        return out;
    }
    function get(path) { return path.split(".").reduce((o, k) => o?.[k], d); }
    // una copia de o con ese valor; sin definir, se quita
    function put(o, path, value) {
        const next = JSON.parse(JSON.stringify(o)), up = path.split("."), last = up.pop();
        let at = next;
        for (const u of up) { if (typeof at[u] !== "object" || at[u] === null) at[u] = {}; at = at[u]; }
        if (value === undefined) delete at[last]; else at[last] = value;
        return next;
    }
    property var todo: []               // cambios sin escribir: [ruta, valor]
    function set(path, value) {
        mine = put(mine, path, value);
        todo.push([path, value]);
        if (!Env.isGreeter) save.restart();
    }
    function reset(path) { set(path, undefined); }
    // varias seguidas (un deslizador) se guardan una vez, sobre lo que haya escrito «mosaiku» entretanto
    Timer { id: save; interval: 250; onTriggered: { file.reload(); cfg.take(); cfg.todo = []; file.setText(JSON.stringify(cfg.mine, null, 2) + "\n"); } }

    FileView {
        id: defs
        path: Quickshell.shellPath("defaults.json")
        blockLoading: true
    }
    FileView {
        id: file
        path: Env.isGreeter ? "" : Env.conf + "/settings.json"
        blockLoading: true
        atomicWrites: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: cfg.take()
    }
    Component.onCompleted: take()
    function take() {
        const s = file.text();
        if (!s) return;
        try {
            const j = JSON.parse(s);
            if (typeof j !== "object" || j === null || Array.isArray(j)) throw 0;
            mine = todo.reduce((o, [path, value]) => put(o, path, value), j);
            broken = false;
        } catch (e) {
            broken = true;      // a medio escribir o roto: se sigue con lo que hay
        }
    }
}
