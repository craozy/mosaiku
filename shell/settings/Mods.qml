pragma Singleton
import QtQuick
import Quickshell
import qs.core

// los 18 módulos de la barra: nombres, diseños y cómo se mueven. Un módulo nunca se pierde ni se repite: todo pasa por tidy()
Singleton {
    id: m
    readonly property var all: ["launcher", "workspaces", "media", "date", "clock", "privacy", "updates", "tray", "battery", "notifs", "quick", "cpu", "ram", "temp", "disk", "uptime", "lock", "mood"]
    readonly property var zones: ["l", "c", "r", "off"]
    readonly property var names: ({
        launcher: Tr.t("Lanzador"), workspaces: Tr.t("Espacios"), media: Tr.t("Música"), date: Tr.t("Fecha"), clock: Tr.t("Hora"), privacy: Tr.t("Privacidad"), updates: Tr.t("Actualizaciones"),
        tray: Tr.t("Bandeja"), battery: Tr.t("Batería"), notifs: Tr.t("Notificaciones"), quick: Tr.t("Red y sonido"), cpu: Tr.t("CPU"), ram: Tr.t("RAM"), temp: Tr.t("Temperatura"), disk: Tr.t("Disco"),
        uptime: Tr.t("Tiempo activo"), lock: Tr.t("Bloquear"), mood: Tr.t("Ánimo")
    })
    readonly property var gauge: [Tr.t("Número"), Tr.t("Barra"), Tr.t("Gráfica"), Tr.t("Anillo")]
    // 0 y 1 son estáticos; 2 y 3, animados
    readonly property var designs: ({
        launcher: [Tr.t("Cuadrícula"), Tr.t("Etiqueta"), Tr.t("Figura viva"), Tr.t("Mosaico")], workspaces: [Tr.t("Números"), Tr.t("Teselas"), Tr.t("Figura viajera"), Tr.t("Apps")],
        media: [Tr.t("Título"), Tr.t("Controles"), Tr.t("Ecualizador"), Tr.t("Disco y onda")], date: [Tr.t("Corta"), Tr.t("Hoja"), Tr.t("Vuelta"), Tr.t("Figura")],
        clock: [Tr.t("Digital"), Tr.t("Dos tonos"), Tr.t("Agujas"), Tr.t("Pulso")], privacy: [Tr.t("Icono"), Tr.t("Etiqueta"), Tr.t("Latido"), Tr.t("Voz")],
        updates: [Tr.t("Número"), Tr.t("Etiqueta"), Tr.t("Giro"), Tr.t("Descarga")], tray: [Tr.t("Flecha"), Tr.t("A la vista"), Tr.t("Rebote"), Tr.t("Desfile")],
        battery: [Tr.t("Número"), Tr.t("Píldora"), Tr.t("Líquido"), Tr.t("Anillo")], notifs: [Tr.t("Contador"), Tr.t("Punto"), Tr.t("Campana"), Tr.t("Último aviso")],
        quick: [Tr.t("Juntos"), Tr.t("Separados"), Tr.t("Señal"), Tr.t("Nivel")], cpu: gauge, ram: gauge, temp: gauge, disk: gauge,
        uptime: [Tr.t("Número"), Tr.t("Etiqueta"), Tr.t("Reloj de arena"), Tr.t("Órbita")], lock: [Tr.t("Icono"), Tr.t("Etiqueta"), Tr.t("Figura viva"), Tr.t("Candado")],
        mood: [Tr.t("Cara"), Tr.t("Etiqueta"), Tr.t("Saltarín"), Tr.t("Cambiante")]
    })
    function name(k) { return names[k] ?? k; }
    function des(k) { return Math.max(0, Math.min(3, Cfg.d.bar.mods[k] ?? 0)); }

    readonly property var lay: tidy(Cfg.d.bar.layout)
    function save(l) { Cfg.set("bar.layout", tidy(l)); }

    // { l, c, r: [[módulo…]…], off: [[…]] } con cada módulo una sola vez; lo que falte, a «sin usar»
    function tidy(l) {
        const seen = {}, out = {};
        for (const z of zones) out[z] = (Array.isArray(l?.[z]) ? l[z] : []).map(g => (Array.isArray(g) ? g : []).filter(k => all.includes(k) && !seen[k] && (seen[k] = 1))).filter(g => g.length);
        out.off = [[...[].concat(...out.off), ...all.filter(k => !seen[k])]];
        return out;
    }
    function find(k, l) { l = l ?? lay; for (const z of zones) for (let g = 0; g < l[z].length; g++) { const i = l[z][g].indexOf(k); if (i >= 0) return { z: z, g: g, i: i, n: l[z][g].length }; } return null; }
    // lleva unos módulos a su destino: { z, g, i, join } — join: dentro del grupo g en el sitio i; si no, grupo nuevo en g
    function put(items, to, from) {
        const l = JSON.parse(JSON.stringify(from ?? lay)), mark = "•";
        if (to.z === "off") l.off[0].splice(to.i ?? 0, 0, mark);
        else if (to.join) l[to.z][to.g].splice(to.i, 0, mark);
        else l[to.z].splice(to.g, 0, [mark]);
        for (const z of zones) l[z] = l[z].map(g => [].concat(...g.filter(k => !items.includes(k)).map(k => k === mark ? items : [k])));
        return tidy(l);
    }
    function split(z, g) { const l = JSON.parse(JSON.stringify(lay)); l[z].splice(g, 1, ...l[z][g].map(k => [k])); return tidy(l); }
    function join(z, g) { const l = JSON.parse(JSON.stringify(lay)); l[z].splice(g, 2, [...l[z][g], ...l[z][g + 1]]); return tidy(l); }
    // flechas y Supr sobre un módulo; null si no hay adónde ir
    function step(k, dir, from) {
        const l = from ?? lay, f = find(k, l), n = zones.indexOf(f.z), off = f.z === "off", to = t => put([k], t, l);
        const swap = d => { const c = JSON.parse(JSON.stringify(l)), g = c[f.z][f.g]; [g[f.i], g[f.i + d]] = [g[f.i + d], g[f.i]]; return tidy(c); };
        switch (dir) {
        case "del": return off ? null : to({ z: "off", i: l.off[0].length });
        case "down": return n < 3 ? to(zones[n + 1] === "off" ? { z: "off", i: 0 } : { z: zones[n + 1], g: 0 }) : null;
        case "up": return n > 0 ? to({ z: zones[n - 1], g: l[zones[n - 1]].length }) : null;
        case "right":
            if (f.i < f.n - 1) return swap(1);
            if (off) return null;
            if (f.n > 1) return to({ z: f.z, g: f.g + 1 });
            if (l[f.z][f.g + 1]) return to({ z: f.z, g: f.g + 1, i: 0, join: true });
            return n < 2 ? to({ z: zones[n + 1], g: 0 }) : null;
        case "left":
            if (f.i > 0) return swap(-1);
            if (off) return null;
            if (f.n > 1) return to({ z: f.z, g: f.g });
            if (f.g > 0) return to({ z: f.z, g: f.g - 1, i: l[f.z][f.g - 1].length, join: true });
            return n > 0 ? to({ z: zones[n - 1], g: l[zones[n - 1]].length }) : null;
        }
        return null;
    }
}
