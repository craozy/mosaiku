pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import qs.core

// el servidor de notificaciones: historial, emergentes y no molestar
Singleton {
    id: n
    property var list: []               // el historial, la más nueva primero: { id, n, app, title, body, image, icon, time, urgent, acts, reply, life }
    property var pops: []               // ids de las emergentes a la vista
    readonly property bool dnd: Cfg.d.notifs.dnd
    readonly property int count: list.length
    property int waiting: 0             // las que llegaron jugando
    // dónde salen los emergentes: en su sitio o desde el notch
    readonly property bool notch: Cfg.d.bar.shape === "notch" && Cfg.d.bar.notch_notifs
    readonly property string place: notch ? (Cfg.d.bar.pos === "bottom" ? "bc" : "tc") : Cfg.d.notifs.pos
    readonly property bool low: place === "bc" && pops.length > 0      // ocupan el sitio del volumen y de los botones de editar

    NotificationServer {
        keepOnReload: true
        bodySupported: true; actionsSupported: true; imageSupported: true; persistenceSupported: true; inlineReplySupported: true
        onNotification: x => {
            // la pasajera que no se va a ver no se guarda
            if (x.transient && n.quiet(x)) { x.tracked = false; return; }
            x.tracked = true;
            n.add(x);
        }
    }
    function plain(s) { return (s ?? "").slice(0, 4000).replace(/<br\s*\/?>/gi, "\n").replace(/<\/?[a-z][a-z0-9]*(\s[^<>]*)?\/?>/gi, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, '"').replace(/&#39;|&apos;/g, "'").replace(/&amp;/g, "&").trim(); }
    function read(x) {
        const acts = Array.from(x.actions ?? []);
        return {
            id: x.id, n: x, app: x.appName || Tr.t("Sistema"), title: plain(x.summary), body: plain(x.body), image: x.image || "", icon: x.appIcon || "", entry: x.desktopEntry || "",
            time: Date.now(), urgent: x.urgency === NotificationUrgency.Critical, reply: x.hasInlineReply, hint: x.inlineReplyPlaceholder || "",
            acts: acts.filter(a => a.identifier !== "default" && a.text).slice(0, 3).map(a => ({ id: a.identifier, text: a.text })), main: acts.some(a => a.identifier === "default"),
            life: x.expireTimeout, brief: x.transient
        };
    }
    function quiet(x) { return x.urgency !== NotificationUrgency.Critical && (dnd || (Game.on && Cfg.d.notifs.game_wait)); }
    function pop(x) {
        if (Ui.open === "notifs") return;       // ya se ve en el centro
        if (!quiet(x)) pops = [x.id, ...pops.filter(i => i !== x.id)].slice(0, 4);
        else if (Game.on) waiting++;
    }
    function add(x) {
        const id = x.id;
        x.closed.connect(() => n.gone(id));
        // al actualizarse (descargas, volumen...) no llega otra: cambian sus datos
        for (const k of ["summary", "body", "image", "appIcon", "urgency", "actions", "expireTimeout"]) x[k + "Changed"].connect(() => { n.stale[id] = x; Qt.callLater(n.refresh); });
        const all = [read(x), ...list];
        list = all.slice(0, 100);
        for (const e of all.slice(100)) e.n.dismiss();
        if (x.lastGeneration) return;
        pop(x);
        // hay apps que ya suenan por su cuenta y lo dicen
        if (pops.includes(id) && !x.hints?.["suppress-sound"] && !x.hints?.["sound-file"] && !x.hints?.["sound-name"]) Snd.play(x.urgency === NotificationUrgency.Critical ? "urgente" : "aviso");
    }
    property var stale: ({})
    function refresh() {
        const s = stale;
        stale = {};
        list = list.map(e => s[e.id] ? read(s[e.id]) : e);
        for (const e of list) if (s[e.id]) pop(e.n);
    }
    function get(id) { return list.find(e => e.id === id) ?? null; }
    function hide(id) { pops = pops.filter(i => i !== id); if (get(id)?.brief) get(id).n.dismiss(); }     // el emergente se va; queda en el historial
    function gone(id) { delete stale[id]; pops = pops.filter(i => i !== id); list = list.filter(e => e.id !== id); }
    function close(id) { Snd.play("descarta"); get(id)?.n.dismiss(); }        // el aviso de cierre lo saca de la lista
    function clear() { Snd.play("descarta"); const all = list; list = []; pops = []; for (const e of all) e.n.dismiss(); }
    function use(id) {
        const e = get(id);
        if (e?.main) act(id, "default");
        else if (e) { Apps.focus(e.entry || e.app); close(id); }
    }
    // al invocarla se cierra sola, salvo que pida quedarse
    function act(id, which) { const e = get(id); if (!e) return; Array.from(e.n.actions).find(a => a.identifier === which)?.invoke(); hide(id); }
    function reply(id, text) { const e = get(id); if (e && text) { e.n.sendInlineReply(text); hide(id); } }
    function ago(t, now) {
        const m = Math.floor((now - t) / 60000);
        return m < 1 ? Tr.t("ahora") : m < 60 ? Tr.t("%1 min", m) : m < 1440 ? Tr.t("%1 h", Math.floor(m / 60)) : Tr.t("%1 d", Math.floor(m / 1440));
    }
    Connections { target: Game; function onOnChanged() { if (!Game.on && n.waiting > 0) { const k = n.waiting; n.waiting = 0; Quickshell.execDetached(["notify-send", "-a", "Mosaiku", Tr.t("Mientras jugabas"), k === 1 ? Tr.t("Llegó una notificación") : Tr.t("Llegaron %1 notificaciones", k)]); } } }
}
