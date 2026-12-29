pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// las aplicaciones web: { id, name, url, icon }. Las hace y las abre «mosaiku webapp»
Singleton {
    id: w
    property var list: []
    property bool zen: true             // está instalado
    property bool ready: true           // y el que está abierto ya sabe abrirlas
    property bool loaded: false
    property string failed: ""
    property var fresh: null            // la última que se hizo
    readonly property alias making: mk.running
    signal made(var app)
    function scan() { if (!ls.running) ls.running = true; }
    // «correo.com», «https://…/ruta»: lo que alguien escribiría como dirección
    function looks(t) { return /^(https?:\/\/\S+|([a-z0-9-]+\.)+[a-z]{2,}(:\d+)?(\/\S*)?)$/i.test(t.trim()); }
    function host(u) { return u.replace(/^https?:\/\/(www\.)?/i, "").replace(/[\/?#].*$/, ""); }
    function add(url, name) { if (mk.running) return; failed = ""; fresh = null; mk.exec([Env.bin, "webapp", "add", url.trim(), ...(name?.trim() ? [name.trim()] : [])]); }
    function open(id) { Env.run("webapp", "open", id); }
    function remove(id) { list = list.filter(a => a.id !== id); if (fresh?.id === id) fresh = null; act.exec([Env.bin, "webapp", "remove", id]); }
    function rename(id, name) { if (name.trim()) act.exec([Env.bin, "webapp", "rename", id, name.trim()]); }
    Process { id: ls; command: [Env.bin, "webapp", "list"]; stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); w.list = j.apps; w.zen = j.zen; w.ready = j.ready; w.loaded = true; } catch (e) {} } } }
    Process {
        id: mk
        stdout: StdioCollector { onStreamFinished: { let j = {}; try { j = JSON.parse(text); } catch (e) { j = { error: Tr.t("No se pudo crear") }; } if (j.error) w.failed = j.error; else { w.fresh = j; w.made(j); } w.scan(); } }
    }
    function dress(id) { if (!dr.running) { dr.which = id; dr.exec([Env.bin, "webapp", "icon", id]); } }
    readonly property string dressing: dr.running ? dr.which : ""
    Process { id: dr; property string which; onExited: w.scan() }
    Process { id: act; onExited: w.scan() }
}
