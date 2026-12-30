pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.services

// perfiles: { id, name, icon, at ("HH:MM" o ""), set: { ruta del ajuste: valor } }. Se ponen a mano o a su hora, y solo cambian lo que llevan
Singleton {
    id: s
    readonly property var list: Cfg.d.profiles
    // lo que puede llevar cada uno, por partes
    readonly property var parts: [
        { v: "look", i: "palette", t: Tr.t("Fondo y colores"), keys: ["wall", "light", "palette", "scheme", "tone", "material"] },
        { v: "sounds", i: "music_note", t: Tr.t("Sonidos"), keys: ["sounds.on", "sounds.pack", "sounds.vol"] },
        { v: "dnd", i: "do_not_disturb_on", t: Tr.t("No molestar"), keys: ["notifs.dnd"] },
        { v: "night", i: "nightlight", t: Tr.t("Luz nocturna"), keys: ["night.on", "night.temp"] }
    ]
    readonly property var icons: ["work", "nightlight", "light_mode", "home", "sports_esports", "movie", "school", "self_improvement", "palette", "bolt", "coffee", "tune"]
    function has(p, part) { return parts.find(x => x.v === part).keys.some(k => k in p.set); }
    function now(part) { const o = {}; for (const k of parts.find(x => x.v === part).keys) o[k] = Cfg.get(k); return o; }
    // puesto: todo lo que lleva está así ahora mismo
    function on(p) { const ks = Object.keys(p.set); return ks.length > 0 && ks.every(k => Cfg.get(k) === p.set[k]); }
    readonly property var current: list.find(p => on(p)) ?? null

    function write(l) { Cfg.set("profiles", l); }
    function change(id, o) { write(list.map(p => p.id === id ? Object.assign({}, p, o) : p)); if ("at" in o) skip(); }
    function drop(id) { write(list.filter(p => p.id !== id)); }
    // uno nuevo sale con lo que hay puesto
    function add(name) {
        const set = Object.assign({}, now("look"), now("sounds"), now("dnd"), now("night"));
        write([...list, { id: Date.now().toString(36), name: name, icon: icons[list.length % icons.length], at: "", set: set }]);
    }
    function part(p, v, yes) {
        const set = Object.assign({}, p.set), keys = parts.find(x => x.v === v).keys;
        for (const k of keys) delete set[k];
        change(p.id, { set: yes ? Object.assign(set, now(v)) : set });
    }
    function renew(p) { let set = {}; for (const x of parts) if (has(p, x.v)) set = Object.assign(set, now(x.v)); change(p.id, { set: set }); }

    function find(name) { const n = Apps.fold(name.trim()); return list.find(p => p.id === name) ?? list.find(p => Apps.fold(p.name) === n) ?? null; }
    function apply(p) {
        const v = p.set, was = {};
        for (const k in v) was[k] = Cfg.get(k);
        for (const k of ["sounds.on", "sounds.pack", "sounds.vol", "notifs.dnd"]) if (k in v && v[k] !== was[k]) Cfg.set(k, v[k]);
        if ("night.on" in v && (v["night.on"] !== was["night.on"] || v["night.on"] && v["night.temp"] !== was["night.temp"])) Env.run("night", v["night.on"] ? String(v["night.temp"] ?? was["night.temp"]) : "off");
        const look = ["wall", "light", "palette", "scheme", "tone", "material"].filter(k => k in v && v[k] !== was[k]);
        if (look.length) {
            const o = {};
            for (const k of ["light", "palette", "scheme", "tone", "material"]) if (k in v) o[k] = v[k];
            // si su fondo ya no está, o es de otro material, se quedan los colores con el que toque
            const m = o.material ?? Cfg.d.material, ok = p => { const x = Walls.matOf(p); return !x || x === m ? p : ""; };
            probe.go(ok(v.wall || Cfg.d.wall), ok(Cfg.d.wall), o);
        }
    }
    Process {
        id: probe
        property string path
        property string back
        property var o
        function go(p, b, x) { running = false; path = p; back = b; o = x; exec(["test", "-f", p]); }
        onExited: code => { const p = code === 0 ? path : back; Walls.apply(p, o); }
    }

    // ---- a su hora. Cada hora cumplida se pone una vez: lo que se cambie a mano después se respeta hasta la siguiente
    property string ran: ""
    function due(t) {
        const n = new Date(t), day = d => d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0");
        const hm = String(n.getHours()).padStart(2, "0") + ":" + String(n.getMinutes()).padStart(2, "0"), l = list.filter(p => p.at).sort((a, b) => a.at < b.at ? -1 : 1);
        if (!l.length) return null;
        const past = l.filter(p => p.at <= hm);
        // antes de la primera del día sigue valiendo la última de ayer
        const p = past.length ? past[past.length - 1] : l[l.length - 1], d = past.length ? n : new Date(n.getFullYear(), n.getMonth(), n.getDate() - 1);
        return { p: p, key: day(d) + " " + p.at + " " + p.id };
    }
    function mark(key) { if (ran === key) return; ran = key; file.setText(key); }
    // al poner o cambiar una hora no salta la que ya pasó
    function skip() { const d = due(Date.now()); mark(d ? d.key : ""); }
    function tick() {
        const d = due(Agenda.now);
        if (!d || d.key === ran || Game.rest) return;
        mark(d.key);
        if (on(d.p)) return;
        apply(d.p);
        Quickshell.execDetached(["notify-send", "-a", "Mosaiku", "-i", "preferences-system-time", "-t", "4000", Tr.t("Perfil: %1", d.p.name), Tr.t("Es su hora, las %1", d.p.at)]);
    }
    Connections { target: Agenda; function onNowChanged() { s.tick(); } }
    FileView { id: file; path: Env.state + "/profile"; blockLoading: true; printErrors: false; atomicWrites: true }
    Component.onCompleted: { ran = file.text().trim(); Qt.callLater(tick); }
}
