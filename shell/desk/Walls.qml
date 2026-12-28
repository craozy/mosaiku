pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// los fondos que hay: los de la persona, los de Mosaiku y los clásicos. scan() los busca; apply() tiñe todo con uno
Singleton {
    id: w
    property var list: []               // { path, kind: mine | mosaiku | classic, name, sub }
    property bool ready: false
    property bool busy: false
    property string failed: ""
    readonly property alias fetching: get.running
    readonly property var classics: { return JSON.parse(book.text() || "{}").obras ?? {}; }
    FileView { id: book; path: Quickshell.shellPath("../assets/classics.json"); blockLoading: true; printErrors: false }

    function url(p) { return p ? "file://" + p.split("/").map(encodeURIComponent).join("/") : ""; }
    function base(p) { return p.split("/").pop().replace(/\.[^.]+$/, ""); }
    function scan() { if (!look.running) look.running = true; }
    function fetch() { get.running = true; }
    property var after: null            // lo pedido mientras se tiñe: va detrás, todo junto
    function apply(path, o) {
        if (busy) { after = [path, Object.assign({}, after?.[1], o)]; return; }
        busy = true;
        failed = "";
        const args = [Env.bin, "theme", path];
        if (o.light !== undefined) args.push(o.light ? "--light" : "--dark");
        for (const k of ["palette", "scheme", "tone"]) if (o[k]) args.push("--" + k, o[k]);
        put.exec(args);
    }
    Process {
        id: put
        stdout: StdioCollector { onStreamFinished: { try { w.failed = JSON.parse(text.trim().split("\n").pop()).error ?? ""; } catch (e) {} } }
        onExited: code => { w.busy = false; if (code && !w.failed) w.failed = Tr.t("No se pudo cambiar el fondo"); if (w.after) { const a = w.after; w.after = null; w.apply(...a); } }
    }
    Process { id: get; command: [Env.bin, "walls"]; onExited: w.scan() }
    Process {
        id: look
        command: ["sh", "-c", `
            pic() { find -L "$1" -maxdepth "$2" \\( -iname 'screenshots*' -o -iname 'capturas*' -o -name '.*' \\) -prune -o -type f -size +20k \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o -iname '*.gif' -o -iname '*.mp4' -o -iname '*.webm' -o -iname '*.mkv' -o -iname '*.mov' \\) -printf "$3\\t%p\\n" 2>/dev/null; }
            now=$("$1" find-wall 2>/dev/null); [ -n "$now" ] && pic "$(dirname "$now")" 1 mine
            for d in "$(xdg-user-dir PICTURES 2>/dev/null)" ~/Pictures ~/Wallpapers ~/wallpapers; do [ -d "$d" ] && [ "$d" != "$HOME" ] && pic "$d" 3 mine; done
            old=$4; [ -f "$old" ] && printf 'mine\\t%s\\n' "$old"
            pic "$2" 1 data; pic "$3" 1 mosaiku; shift 4; for d; do pic "$d" 2 mine; done; true`, "sh", Env.bin, Env.data + "/wallpapers", Quickshell.shellPath("../assets/wallpapers"), Cfg.d.wall, ...(Cfg.d.wall_dirs ?? [])]
        stdout: StdioCollector {
            onStreamFinished: {
                const by = {}, home = [], ours = [], old = [];
                const rows = text.split("\n").filter(l => l.includes("\t")).map(l => [l.slice(0, l.indexOf("\t")), l.slice(l.indexOf("\t") + 1)]);
                const shipped = rows.filter(r => r[0] === "mosaiku").map(r => w.base(r[1]));
                // los nuestros, primero: así uno que ya es de Mosaiku no sale también como de la persona
                // (sin sort: el de QML desordena los iguales)
                const turn = k => rows.filter(r => r[0] === k);
                for (const [k, p] of [...turn("data"), ...turn("mosaiku"), ...turn("mine")]) {
                    const n = w.base(p), c = w.classics[n];
                    if (by[p] || k === "mosaiku" && by["=" + n] || p.startsWith(Env.data + "/") && k === "mine") continue;
                    by[p] = by["=" + n] = true;
                    if (k === "mine") home.push({ path: p, kind: "mine", name: Tr.cap(n.replace(/[_-]+/g, " ").trim()), sub: p.replace(/\/[^/]*$/, "").replace(Env.home, "~") });
                    else if (c && !shipped.includes(n)) old.push({ path: p, kind: "classic", name: c[Tr.lang], sub: c.autor + ", " + c.fecha });
                    else ours.push({ path: p, kind: "mosaiku", name: Tr.cap(n.replace(/[_-]+/g, " ")), sub: "Mosaiku" });
                }
                const abc = (a, b) => a.name.localeCompare(b.name);
                w.list = [...home.sort(abc).slice(0, 600), ...ours.sort(abc), ...old.sort(abc)];
                w.ready = true;
            }
        }
    }
}
