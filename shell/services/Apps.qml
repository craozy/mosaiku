pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

Singleton {
    id: a
    property var uses: ({})             // id -> cuántas veces se abrió
    // la lista entera de una vez: Quickshell avisa por cada app que encuentra, y rehacerla 300 veces tarda segundos
    property var all: []
    Connections { target: DesktopEntries; function onApplicationsChanged() { a.load(); } }
    function load() {
        const seen = {}, o = [];
        for (const e of DesktopEntries.applications.values) {
            if (e.noDisplay || !e.name || seen[e.name + e.execString]) continue;
            seen[e.name + e.execString] = 1;
            o.push(e);
        }
        all = o.sort((x, y) => x.name.localeCompare(y.name));
    }
    function byId(id) { return DesktopEntries.byId(id) ?? DesktopEntries.heuristicLookup(id); }
    function icon(e) { const i = e?.icon ?? ""; return i.startsWith("/") ? "file://" + i : i ? Quickshell.iconPath(i, true) : ""; }
    function iconFor(cls) { const e = byId(cls); return icon(e) || Quickshell.iconPath(cls, true) || Quickshell.iconPath(cls.toLowerCase(), true) || ""; }
    function open(e) {
        uses = Object.assign({}, uses, { [e.id]: (uses[e.id] ?? 0) + 1 });
        store.setText(JSON.stringify(uses));
        const cmd = e.execString.replace(/\s*%[a-zA-Z]/g, "");
        if (e.runInTerminal) inTerm("exec " + cmd); else Env.launch(cmd);
    }
    // una orden de sh en la terminal elegida o, sin elegir, en la primera que haya
    function inTerm(cmd) {
        const t = Cfg.d.apps.terminal, mine = t.endsWith(".desktop") ? byId(t.slice(0, -8))?.execString.replace(/\s*%[a-zA-Z]/g, "") ?? "" : t, quote = s => "'" + s.replace(/'/g, "'\\''") + "'";
        Env.launch("for t in " + quote(mine) + " kitty foot alacritty ghostty wezterm konsole gnome-terminal xterm; do [ -n \"$t\" ] && command -v ${t%% *} >/dev/null && break; done; e=-e; [ \"${t%% *}\" = gnome-terminal ] && e=--; exec $t $e sh -c " + quote(cmd));
    }
    // ventanas de una app: por la clase, sin fijarse en mayúsculas ni en el dominio del id
    function same(id, cls) {
        const x = (id ?? "").toLowerCase().replace(/\.desktop$/, ""), y = (cls ?? "").toLowerCase();
        if (!x || !y) return false;
        const e = byId(id);
        return x === y || x.split(".").pop() === y.split(".").pop() || (e?.startupClass ?? "").toLowerCase() === y;
    }
    function windows(id) { return Hypr.windows.filter(w => same(id, w.class)); }
    function focus(id) { const w = windows(id)[0]; if (w) Hypr.focusWin(w.address); }

    // orden de los resultados: empieza por > palabra empieza por > contiene > letras sueltas; y a igualdad, lo más usado
    function score(e, q) {
        const n = fold(e.name), g = fold((e.genericName ?? "") + " " + (e.keywords ?? []).join(" ") + " " + (e.comment ?? ""));
        let s = n === q ? 100 : n.startsWith(q) ? 80 : n.split(/[\s-]+/).some(w => w.startsWith(q)) ? 60 : n.includes(q) ? 45 : g.split(/[\s;,]+/).some(w => w.startsWith(q)) ? 30 : 0;
        if (!s && q.length > 1) { let i = 0; for (const c of n) if (c === q[i]) i++; if (i === q.length) s = 12; }
        return s ? s + Math.min(15, Math.log2(1 + (uses[e.id] ?? 0)) * 4) : 0;
    }
    function fold(s) { return s.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, ""); }
    function find(q) {
        const k = fold(q.trim());
        if (!k) return [...all].sort((x, y) => (Cfg.d.launcher.recent ? (uses[y.id] ?? 0) - (uses[x.id] ?? 0) : 0) || x.name.localeCompare(y.name));
        return all.map(e => [score(e, k), e]).filter(x => x[0] > 0).sort((x, y) => y[0] - x[0] || x[1].name.localeCompare(y[1].name)).map(x => x[1]);
    }
    FileView { id: store; path: Env.state + "/launcher.json"; blockLoading: true; printErrors: false; }
    Component.onCompleted: { load(); try { uses = JSON.parse(store.text()) ?? {}; } catch (e) {} }
}
