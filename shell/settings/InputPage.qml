import QtQuick
import Quickshell.Io
import qs.core
import qs.ui

// teclado, ratón y panel táctil. Lo que no se ha tocado enseña lo que usa Hyprland ahora
Page {
    id: pg
    property var now: ({})
    property var known: ({ layouts: [], variants: {} })
    property bool pad: false
    Ask { args: ["input"]; onGot: j => pg.now = j }
    Ask { args: ["layouts"]; onGot: j => pg.known = j }
    Process { running: true; command: ["hyprctl", "-j", "devices"]; stdout: StdioCollector { onStreamFinished: { try { pg.pad = JSON.parse(text).mice.some(m => /touchpad|trackpad/i.test(m.name)); } catch (e) {} } } }

    function cur(k, dflt) { return Cfg.d.input[k] ?? now[k] ?? dflt; }
    function put(o) { Cfg.set("input", Object.assign({}, Cfg.d.input, o)); Act.hypr(); }
    // pares distribución + variante: xkb las quiere en dos listas del mismo largo
    readonly property var kbs: { const v = String(cur("variant", "")).split(","); return String(cur("layout", "us")).split(",").filter(l => l).map((l, i) => [l, v[i] ?? ""]); }
    function putKbs(a) { put({ layout: a.map(x => x[0]).join(","), variant: a.some(x => x[1]) ? a.map(x => x[1]).join(",") : "" }); }
    function kbName(l) { return known.layouts.find(x => x[0] === l)?.[1] ?? l; }
    readonly property var opts: String(cur("options", "")).split(",").filter(o => o)
    function opt(prefix) { return opts.find(o => o.startsWith(prefix)) ?? ""; }
    function putOpt(prefix, v) { put({ options: [...opts.filter(o => !o.startsWith(prefix)), ...(v ? [v] : [])].join(",") }); }

    function signed(n) { return (n > 0 ? "+" : n < 0 ? "−" : "") + Math.abs(n); }
    component SwI: OptSw { property string k; property bool dflt: false; on: pg.cur(k, dflt); onFlipped: v => pg.put({ [k]: v }) }
    component SlI: Opt { id: si; property real value; property string shown; property real step: 0.05; signal done(real v); property alias pos: sli.shown; Slid { id: sli; width: si.roomy ? 300 : si.inner; wheel: false; tip: si.title; value: si.value; valueText: si.shown; step: si.step; onDone: v => si.done(v) } }

    Note { visible: !Act.ours; text: Tr.t("Hyprland usa tu propia configuración: esto se guarda, pero no se aplica hasta que uses la de Mosaiku.") }
    Head { text: Tr.t("Teclado") }
    LGroup {
        width: parent.width
        Repeater {
            model: pg.kbs
            Opt {
                id: kb
                required property var modelData
                required property int index
                readonly property var vars: (pg.known.variants[modelData[0]] ?? []).map(v => ({ v: v[0], t: v[1] }))
                title: pg.kbName(modelData[0])
                sub: index ? Tr.t("Otra distribución") : pg.kbs.length > 1 ? Tr.t("La primera, al empezar") : Tr.t("Distribución")
                IcBtn { visible: kb.index > 0; icon: "arrow_upward"; tip: Tr.t("Ponerla antes"); onClicked: { const a = [...pg.kbs]; [a[kb.index - 1], a[kb.index]] = [a[kb.index], a[kb.index - 1]]; pg.putKbs(a); } }
                Pick { visible: kb.vars.length > 0; tip: Tr.t("Variante"); max: 200; options: [{ v: "", t: Tr.t("Normal") }, ...kb.vars]; value: kb.modelData[1]; onPick: v => pg.putKbs(pg.kbs.map((x, i) => i === kb.index ? [x[0], v] : x)) }
                IcBtn { visible: pg.kbs.length > 1; icon: "close"; tip: Tr.t("Quitar"); onClicked: pg.putKbs(pg.kbs.filter((x, i) => i !== kb.index)) }
            }
        }
        Opt {
            title: pg.kbs.length > 1 ? Tr.t("Añadir otra") : Tr.t("Cambiar o añadir")
            Pick { visible: pg.kbs.length === 1; tip: Tr.t("Cambiar la distribución"); text: Tr.t("Cambiar"); options: pg.known.layouts.map(l => ({ v: l[0], t: l[1] })); value: pg.kbs[0]?.[0]; onPick: v => pg.putKbs([[v, ""]]) }
            Pick { visible: pg.kbs.length < 4; tip: Tr.t("Añadir una distribución"); text: Tr.t("Añadir"); icon: "add"; options: pg.known.layouts.filter(l => !pg.kbs.some(k => k[0] === l[0])).map(l => ({ v: l[0], t: l[1] })); onPick: v => pg.putKbs([...pg.kbs, [v, ""]]) }
        }
        Opt {
            visible: pg.kbs.length > 1
            title: Tr.t("Cambiar de una a otra con")
            Pick { tip: Tr.t("Teclas"); value: pg.opt("grp:"); options: [{ v: "", t: Tr.t("Nada") }, { v: "grp:alt_shift_toggle", t: Tr.t("Alt + Mayús") }, { v: "grp:ctrl_shift_toggle", t: Tr.t("Ctrl + Mayús") }, { v: "grp:caps_toggle", t: Tr.t("Bloq Mayús") }, { v: "grp:rctrl_toggle", t: Tr.t("Ctrl derecha") }]; onPick: v => pg.putOpt("grp:", v) }
        }
        Opt {
            title: Tr.t("La tecla Bloq Mayús")
            Pick { tip: Tr.t("La tecla Bloq Mayús"); value: pg.opt("caps:") || pg.opt("ctrl:"); options: [{ v: "", t: Tr.t("Bloquea mayúsculas") }, { v: "caps:escape", t: Tr.t("Hace de Escape") }, { v: "ctrl:nocaps", t: Tr.t("Hace de Ctrl") }, { v: "caps:none", t: Tr.t("No hace nada") }]; onPick: v => pg.put({ options: [...pg.opts.filter(o => !/^(caps|ctrl):/.test(o)), ...(v ? [v] : [])].join(",") }) }
        }
        SlI { title: Tr.t("Espera antes de repetir"); value: (pg.cur("repeat_delay", 600) - 200) / 800; step: 0.125; shown: Number((2 + Math.round(pos * 8)) / 10).toLocaleString(Tr.loc, "f", 1) + " s"; onDone: v => pg.put({ repeat_delay: 200 + Math.round(v * 8) * 100 }) }
        SlI { title: Tr.t("Velocidad al repetir"); value: (pg.cur("repeat_rate", 25) - 5) / 75; shown: Math.round(5 + pos * 75) + "/s"; onDone: v => pg.put({ repeat_rate: Math.round(5 + v * 75) }) }
    }
    Head { text: Tr.t("Ratón") }
    LGroup {
        width: parent.width
        SlI { title: Tr.t("Velocidad del puntero"); value: (pg.cur("sensitivity", 0) + 1) / 2; step: 0.025; shown: pg.signed(Math.round(pos * 40 - 20) * 5); onDone: v => pg.put({ sensitivity: Math.round(v * 40 - 20) / 20 }) }
        Opt { title: Tr.t("Aceleración"); sub: Tr.t("Más rápido cuanto más rápido lo mueves"); Seg { h: 34; options: [{ v: "flat", t: Tr.t("Sin ella") }, { v: "adaptive", t: Tr.t("Con ella") }]; value: pg.cur("accel", "") || "adaptive"; onPick: v => pg.put({ accel: v }) } }
        SwI { k: "natural"; title: Tr.t("Desplazamiento natural"); sub: Tr.t("La página sigue a la rueda, como en el móvil") }
        SwI { k: "left"; title: Tr.t("Para zurdos"); sub: Tr.t("Cambia el botón izquierdo por el derecho") }
    }
    Head { text: Tr.t("Panel táctil") }
    LGroup {
        width: parent.width
        Opt { visible: !pg.pad; icon: "touchpad_mouse_off"; title: Tr.t("Este equipo no tiene panel táctil") }
        SwI { visible: pg.pad; k: "pad_tap"; dflt: true; title: Tr.t("Tocar para hacer clic") }
        SwI { visible: pg.pad; k: "pad_natural"; dflt: true; title: Tr.t("Desplazamiento natural del panel") }
        SwI { visible: pg.pad; k: "pad_typing"; dflt: true; title: Tr.t("Ignorarlo mientras escribes") }
    }
    Btn { anchors.right: parent.right; visible: Object.keys(Cfg.d.input).length > 0; icon: "restart_alt"; text: Tr.t("Restablecer"); onClicked: { Cfg.reset("input"); Act.hypr(); back.restart(); } }
    Ask { id: again; onGot: j => pg.now = j }
    Timer { id: back; interval: 1200; onTriggered: { again.args = []; again.args = ["input"]; } }
}
