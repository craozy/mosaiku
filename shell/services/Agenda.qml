pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// temporizadores, recordatorios y tareas: { id, text, due (ms, 0 = sin hora), day "AAAA-MM-DD", done, timer }
Singleton {
    id: g
    property var items: []
    property real now: Date.now()
    readonly property var pending: items.filter(i => !i.done && i.due > 0).sort((a, b) => a.due - b.due)
    readonly property var next: pending[0] ?? null
    function iso(d) { return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0"); }
    readonly property string today: iso(clock.date)
    readonly property alias date: clock.date
    SystemClock { id: clock; precision: Cfg.d.bar?.seconds || g.pending.some(i => i.timer) ? SystemClock.Seconds : SystemClock.Minutes; onDateChanged: { g.now = Date.now(); g.ring(); } }

    function save() { items = items; file.setText(JSON.stringify(items)); }
    function add(text, due, day, timer) { items = [...items, { id: Date.now() + Math.random(), text: text, due: due || 0, day: day || iso(new Date(due || Date.now())), done: false, timer: !!timer }]; save(); }
    function flip(id) { items = items.map(i => i.id === id ? Object.assign({}, i, { done: !i.done }) : i); save(); }
    function drop(id) { items = items.filter(i => i.id !== id); save(); }
    function snooze(id, min) { items = items.map(i => i.id === id ? Object.assign({}, i, { due: Math.max(Date.now(), i.due) + min * 60000, done: false }) : i); save(); }
    function on(day) { return items.filter(i => i.day === day).sort((a, b) => (a.due || 9e15) - (b.due || 9e15)); }
    function ring() {
        const late = items.filter(i => !i.done && i.due > 0 && i.due <= now);
        if (!late.length) return;
        items = items.map(i => late.includes(i) ? Object.assign({}, i, { done: true }) : i);
        save();
        for (const i of late) Quickshell.execDetached(["notify-send", "-a", "Mosaiku", "-u", "critical", "-h", "boolean:suppress-sound:true", "-i", "alarm-symbolic", i.timer ? Tr.t("Se acabó el tiempo") : Tr.t("Recordatorio"), i.text || Tr.t("Temporizador")]);
        // un temporizador se oye siempre, aunque los sonidos de la interfaz estén apagados
        if (!Snd.play("tiempo")) Quickshell.execDetached(["sh", "-c", "for f in /usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga /usr/share/sounds/freedesktop/stereo/complete.oga; do [ -f $f ] && { pw-play $f; exit; }; done"]);
    }
    // «25 té», «18:30 llamar», «mañana 9 gimnasio», «en 10 min salir» -> [texto, ms] o null
    function parse(s, base) {
        const n = new Date(base ?? Date.now());
        let t = s.trim(), day = 0, m;
        if (m = t.match(/^(?:en\s+|in\s+)?(\d+(?:[.,]\d+)?)\s*(h|hora|horas|hours?|m|min|minutos?|minutes?)?(?=\s|$)\s*(.*)$/i)) {
            if (!/^\d{1,2}[:.]\d\d/.test(t)) return [m[3], n.getTime() + parseFloat(m[1].replace(",", ".")) * (/^h/i.test(m[2] ?? "") ? 3600000 : 60000), true];
        }
        if (m = t.match(/^(mañana|manana|tomorrow|tmr)\s+(.*)$/i)) { day = 1; t = m[2]; }
        if (m = t.match(/^(\d{1,2})(?:[:.](\d\d))?\s*(.*)$/)) {
            if (+m[1] > 23 || +(m[2] ?? 0) > 59) return null;
            const d = new Date(n.getFullYear(), n.getMonth(), n.getDate() + day, +m[1], +(m[2] ?? 0));
            if (d <= n) d.setDate(d.getDate() + 1);
            return [m[3], d.getTime(), false];
        }
        return null;
    }
    function left(ms) { const s = Math.max(0, Math.ceil(ms / 1000)), h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60); return h ? h + ":" + String(m).padStart(2, "0") + ":" + String(s % 60).padStart(2, "0") : m + ":" + String(s % 60).padStart(2, "0"); }
    FileView { id: file; path: Env.state + "/agenda.json"; blockLoading: true; printErrors: false; atomicWrites: true; }
    Component.onCompleted: { try { const j = JSON.parse(file.text()); if (Array.isArray(j)) items = j; } catch (e) {} }
}
