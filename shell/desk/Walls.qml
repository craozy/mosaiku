pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// los fondos que hay: los de la persona, los de Mosaiku y los clásicos. scan() los busca; apply() tiñe todo con uno
Singleton {
    id: w
    property var list: []               // { path, kind: mine | mosaiku | classic, name, sub, mat }
    // los que van con el material puesto: los que no son de ninguno valen siempre
    readonly property var here: list.filter(v => fits(v))
    function fits(v) { return !v?.mat || v.mat === Cfg.d.material; }
    // ya vienen con sus colores: no se tiñen a dos tonos
    function own(v) { return v?.mat === "relief" || v?.mat === "brutal" || v?.mat === "flat" && base(v.path).startsWith("expresivo-"); }
    function matOf(p) { return list.find(v => v.path === p)?.mat ?? ""; }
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

    // ---- wallhaven.cc: los que llenan la pantalla, por páginas. Se ven en miniatura y al aplicar se baja el entero
    property var web: []                // { path (miniatura), kind: web, name, sub, id, url }
    property var webGot: ({})           // las que ya tienen miniatura
    property string webAsk: ""
    property string webScreen: ""
    property string webFailed: ""
    property bool webMore: false
    property bool webReady: false
    readonly property alias webBusy: net.running
    readonly property alias bringing: bring.running
    function seek(q, screen) { web = []; webGot = {}; webMore = false; webReady = false; webAsk = q; net.on = screen; net.page = 1; net.go(); }
    function more() { if (webMore && !net.running) { net.page++; net.go(); } }
    Process {
        id: net
        property int page: 1
        property string on
        function go() { w.webFailed = ""; running = false; exec([Env.bin, "wallhaven", "search", w.webAsk, String(page), on]); }
        // la lista llega enseguida; las miniaturas, después y de una en una
        stdout: SplitParser {
            onRead: line => {
                let j;
                try { j = JSON.parse(line); } catch (e) { return; }
                if (j.error) { w.webFailed = j.error; if (net.page > 1) net.page--; w.webReady = true; return; }
                if (j.got) { w.webGot = Object.assign({}, w.webGot, { [j.got]: true }); return; }
                if (j.lost) { w.web = w.web.filter(v => v.id !== j.lost); return; }
                w.webScreen = j.screen;
                w.webMore = j.more;
                w.webGot = Object.assign({}, w.webGot, ...j.list.filter(n => n.got).map(n => ({ [n.id]: true })));
                // de una página a otra se repiten si entra uno nuevo entre medias
                w.web = [...w.web, ...j.list.filter(n => !w.web.some(o => o.id === n.id)).map(n => ({ path: n.path, kind: "web", id: n.id, url: n.url, name: n.res, sub: "wallhaven.cc · " + n.id + " · " + (n.size / 1048576).toFixed(1) + " MB" }))];
                w.webReady = true;
            }
        }
    }
    function applyWeb(v, o) { if (bring.running || busy) return; failed = ""; bring.o = o; bring.exec([Env.bin, "wallhaven", "get", v.id, v.url]); }
    Process {
        id: bring
        property var o
        stdout: StdioCollector { onStreamFinished: { let j = {}; try { j = JSON.parse(text); } catch (e) {} if (j.path) { w.apply(j.path, bring.o); w.scan(); } else w.failed = j.error ?? Tr.t("No se pudo cambiar el fondo"); } }
    }
    // ---- los fondos de un repositorio de GitHub
    readonly property alias adding: repo.running
    signal added(string first)
    function addRepo(url) { if (!repo.running) { failed = ""; repo.exec([Env.bin, "add-walls", url]); } }
    Process {
        id: repo
        stdout: StdioCollector { onStreamFinished: { let j = {}; try { j = JSON.parse(text); } catch (e) {} if (j.ok) { w.scan(); w.added(j.first); } else w.failed = j.error ?? Tr.t("No se pudo descargar ese repositorio"); } }
    }
    // ---- los que se hacen aquí: la imagen quieta y, al lado, la receta con la que se vuelve a montar
    readonly property alias keeping: keep.running
    readonly property string madeDir: Env.data + "/wallpapers/creados"
    signal made(string path)
    function make(recipe, shot, o) { if (keep.running) return; failed = ""; keep.o = o; keep.exec([Env.bin, "keep-wall", shot, JSON.stringify(recipe)]); }
    function drop(path) { toss.exec([Env.bin, "drop-wall", path]); }
    Process {
        id: keep
        property var o
        stdout: StdioCollector { onStreamFinished: { let j = {}; try { j = JSON.parse(text); } catch (e) {} if (j.path) { w.apply(j.path, keep.o); w.made(j.path); w.scan(); } else w.failed = j.error ?? Tr.t("No se pudo guardar el fondo"); } }
    }
    Process { id: toss; onExited: w.scan() }
    // ---- una foto de la persona, con el estilo del material
    readonly property alias adapting: turn_.running
    signal adapted(string path)
    function adapt(path) { if (turn_.running) return; failed = ""; turn_.exec([Env.bin, "adapt-wall", path]); }
    Process {
        id: turn_
        stdout: StdioCollector { onStreamFinished: { let j = {}; try { j = JSON.parse(text); } catch (e) {} if (j.path) { w.scan(); w.adapted(j.path); } else w.failed = j.error ?? Tr.t("No se pudo adaptar esa imagen"); } }
    }
    // ---- las escenas que escribe una IA a partir de una frase. Sigue aunque se cierre el selector
    property var scenes: []             // { id, text, shader }, la última primero
    property string sceneStep: ""
    property string sceneFailed: ""
    property real sceneSince: 0
    property string sceneNew: ""        // la recién hecha, hasta que el selector la enseña
    readonly property alias drawing: draw.running
    signal drawn()
    function draw_(text, base) { if (draw.running || !text.trim()) return; sceneFailed = ""; sceneNew = ""; sceneSince = Date.now(); sceneStep = Tr.t("Escribiendo la escena…"); draw.exec([Env.bin, "scene", "new", text.trim(), ...(base ? [base] : [])]); }
    function stopDrawing() { draw.running = false; }
    function dropScene(id) { forget.exec([Env.bin, "scene", "drop", id]); }
    function scanScenes() { if (!shelf.running) shelf.running = true; }
    Process {
        id: draw
        property string got
        onStarted: got = ""
        stdout: SplitParser {
            onRead: line => {
                let j;
                try { j = JSON.parse(line); } catch (e) { return; }
                if (j.step) w.sceneStep = j.step;
                if (j.error) w.sceneFailed = j.error;
                if (j.done) draw.got = j.done;
            }
        }
        onExited: {
            w.sceneStep = "";
            if (got) { w.scanScenes(); w.drawn(); }
            if (Ui.open !== "wall" && (got || w.sceneFailed)) Quickshell.execDetached(["notify-send", "-a", "Mosaiku", "-i", "preferences-desktop-wallpaper", got ? Tr.t("Tu fondo está listo") : Tr.t("No se pudo crear el fondo"), got ? Tr.t("Está en Fondo, en la pestaña Crear") : w.sceneFailed]);
        }
    }
    Process { id: forget; onExited: w.scanScenes() }
    Process { id: shelf; command: [Env.bin, "scene"]; stdout: StdioCollector { onStreamFinished: { try { w.scenes = JSON.parse(text); } catch (e) {} if (draw.got) { w.sceneNew = draw.got; draw.got = ""; } } } }
    property var after: null            // lo pedido mientras se tiñe: va detrás, todo junto
    function apply(path, o) {
        if (busy) { after = [path, Object.assign({}, after?.[1], o)]; return; }
        busy = true;
        failed = "";
        const args = [Env.bin, "theme", ...(path ? [path] : [])];
        if (o.light !== undefined) args.push(o.light ? "--light" : "--dark");
        for (const k of ["palette", "scheme", "tone", "material"]) if (o[k]) args.push("--" + k, o[k]);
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
            pic() { find -L "$1" -maxdepth "$2" \\( -iname 'screenshots*' -o -iname 'capturas*' -o -iname 'intros' -o -name '.*' \\) -prune -o -type f -size +20k \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o -iname '*.gif' -o -iname '*.mp4' -o -iname '*.webm' -o -iname '*.mkv' -o -iname '*.mov' \\) -printf "$3\\t%p\\n" 2>/dev/null; }
            now=$("$1" find-wall 2>/dev/null); [ -n "$now" ] && pic "$(dirname "$now")" 1 mine
            for d in "$(xdg-user-dir PICTURES 2>/dev/null)" ~/Pictures ~/Wallpapers ~/wallpapers; do [ -d "$d" ] && [ "$d" != "$HOME" ] && pic "$d" 3 mine; done
            old=$4; [ -f "$old" ] && printf 'mine\\t%s\\n' "$old"
            intro() { find -L "$1" -maxdepth 4 -type f -ipath '*/intros/*' \\( -iname '*.mp4' -o -iname '*.webm' -o -iname '*.mkv' -o -iname '*.mov' \\) -printf 'intro\\t%p\\n' 2>/dev/null; }
            [ -n "$now" ] && intro "$(dirname "$now")"
            for d in "$(xdg-user-dir PICTURES 2>/dev/null)" ~/Pictures ~/Wallpapers ~/wallpapers; do [ -d "$d" ] && [ "$d" != "$HOME" ] && intro "$d"; done
            for m in relief brutal; do grep -lE "\"material\": \"$m\"" "$2"/creados/intros/*.json 2>/dev/null | sed "s/^/$m\t/"; done
            pic "$2/creados" 1 made; pic "$2" 1 data; pic "$3" 1 mosaiku; shift 4; for d; do pic "$d" 2 mine; intro "$d"; done; true`, "sh", Env.bin, Env.data + "/wallpapers", Quickshell.shellPath("../assets/wallpapers").replace(/\/[^/]+\/\.\.\//, "/"), Cfg.d.wall, ...(Cfg.d.wall_dirs ?? [])]
        stdout: StdioCollector {
            onStreamFinished: {
                const by = {}, home = [], ours = [], old = [];
                const rows = text.split("\n").filter(l => l.includes("\t")).map(l => [l.slice(0, l.indexOf("\t")), l.slice(l.indexOf("\t") + 1)]);
                // la versión de noche de un fondo no se elige: sale sola en oscuro
                const all = {};
                for (const r of rows) all[r[1]] = true;
                for (let i = rows.length - 1; i >= 0; i--) if (/-noche\.\w+$/.test(rows[i][1]) && all[rows[i][1].replace(/-noche(\.\w+)$/, "$1")]) rows.splice(i, 1);
                const clay = { brujula: Tr.t("Brújula"), colinas: Tr.t("Colinas"), mosaico: Tr.t("Mosaico"), orbitas: Tr.t("Órbitas"), ventanas: Tr.t("Ventanas"), topografia: Tr.t("Archipiélago") };
                const folk = { tesela: Tr.t("Tesela"), mate: "Mate", disco: Tr.t("Disco"), ojos: Tr.t("Ojos"), cerros: Tr.t("Cerros"), planeta: Tr.t("Planeta") };
                const pop = { figuras: Tr.t("Figuras"), petalos: Tr.t("Pétalos"), olas: Tr.t("Olas"), pildoras: Tr.t("Píldoras"), alba: Tr.t("Alba"), orbitas: Tr.t("Órbitas") };
                // los hechos aquí dicen en su receta de qué material son
                const mats = {};
                for (const r of rows) if (r[0] === "relief" || r[0] === "brutal") mats[w.base(r[1])] = r[0];
                const shipped = rows.filter(r => r[0] === "mosaiku").map(r => w.base(r[1]));
                // los nuestros, primero: así uno que ya es de Mosaiku no sale también como de la persona
                // (sin sort: el de QML desordena los iguales)
                const films = {};
                for (const r of rows) if (r[0] === "intro") films[r[1].replace(/\/intros\/([^/]*)\.[^.]*$/i, "/$1")] = true;
                const turn = k => rows.filter(r => r[0] === k);
                for (const [k, p] of turn("made")) {
                    by[p] = true;
                    const n = w.base(p).split("-");
                    if (n[0] === "adaptado") { home.push({ path: p, kind: "mine", made: true, still: true, mat: n[1] === "relieve" ? "relief" : "brutal", name: Tr.cap(n.slice(2, -1).join(" ")), sub: Tr.t("Tu foto, adaptada") }); continue; }
                    home.push({ path: p, kind: "mine", made: true, mat: mats[w.base(p)] ?? "flat", name: Tr.t(Tr.cap(n[0].replace(/_[0-9a-f]{4}$/, "").replace(/_/g, " "))) + " " + (n[2] ?? ""), sub: Tr.t("Hecho con Mosaiku") });
                }
                for (const [k, p] of [...turn("data"), ...turn("mosaiku"), ...turn("mine")]) {
                    const n = w.base(p), c = w.classics[n];
                    if (by[p] || k === "mosaiku" && by["=" + n] || p.startsWith(Env.data + "/") && k === "mine") continue;
                    by[p] = by["=" + n] = true;
                    if (k === "mine") home.push({ path: p, kind: "mine", name: Tr.cap(n.replace(/[_-]+/g, " ").trim()), sub: p.replace(/\/[^/]*$/, "").replace(Env.home, "~") });
                    else if (c && !shipped.includes(n)) old.push({ path: p, kind: "classic", mat: "flat", name: c[Tr.lang], sub: c.autor + ", " + c.fecha });
                    else if (clay[n.replace("relieve-", "")] && n.startsWith("relieve-")) ours.push({ path: p, kind: "mosaiku", mat: "relief", name: clay[n.slice(8)], sub: Tr.t("En relieve, de día y de noche") });
                    else if (folk[n.replace("personaje-", "")] && n.startsWith("personaje-")) ours.push({ path: p, kind: "mosaiku", mat: "brutal", name: folk[n.slice(10)], sub: Tr.t("Con personaje, de día y de noche") });
                    else if (pop[n.replace("expresivo-", "")] && n.startsWith("expresivo-")) ours.push({ path: p, kind: "mosaiku", mat: "flat", name: pop[n.slice(10)], sub: Tr.t("Expresivo, de día y de noche") });
                    else ours.push({ path: p, kind: "mosaiku", mat: "flat", name: Tr.cap(n.replace(/[_-]+/g, " ")), sub: "Mosaiku" });
                }
                const abc = (a, b) => a.name.localeCompare(b.name);
                for (const v of [...home, ...ours, ...old]) v.intro = v.made && !v.still || !!films[v.path.replace(/\.[^./]*$/, "")];
                w.list = [...home.sort(abc).slice(0, 600), ...ours.sort(abc), ...old.sort(abc)];
                w.ready = true;
            }
        }
    }
}
