import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import qs.core
import qs.ui
import qs.services
import "LauncherCalc.js" as Calc

// búsqueda con modos por su primer signo: + paquetes, = cuenta, > comando, / portapapeles, ! emoji, # color, @ música
Item {
    id: b
    required property string layerName
    readonly property bool shown: Ui.open === layerName
    readonly property bool up: Cfg.d.launcher.pos[0] === "b"
    // los apartados que la persona no ha quitado en Ajustes; el portapapeles tiene además su propio atajo, que funciona siempre
    readonly property var modes: [["", Tr.t("Apps"), ""], ["+", Tr.t("Paquetes"), "pkg"], ["=", Tr.t("Cuenta"), "calc"], [">", Tr.t("Comando"), "cmd"], ["/", Tr.t("Portapapeles"), "clip"], ["!", Tr.t("Emoji"), "emoji"], ["#", Tr.t("Color"), "color"], ["@", Tr.t("Música"), "music"]].filter(m => !Cfg.d.launcher.off.includes(m[2]) || m[2] === layerName)
    readonly property bool deep: mode === "+" && Pkgs.view !== "list"       // un paquete abierto ocupa toda la caja
    onDeepChanged: if (!deep) field.grab()
    readonly property string text: field.text
    readonly property string mode: text && modes.some(m => m[0] === text[0]) ? text[0] : ""
    readonly property string term: (mode ? text.slice(1) : text).trim()
    property int sel: 0
    readonly property int most: 6
    readonly property int gap: Mat.on ? 0 : 3
    readonly property int line: 56 + gap
    implicitWidth: 660
    implicitHeight: 142 + 20 + most * line - gap
    focus: true

    property bool born: false           // al nacer empieza una sola vez: la primera se lleva Ui.query
    Component.onCompleted: { born = true; start(); }
    Component.onDestruction: Quickshell.execDetached(["sh", "-c", "rm -f \"$1\"/*", "sh", Env.cache + "/clip"])
    onShownChanged: if (shown && born) start()
    function start() {
        if (!Pkgs.busy) Pkgs.home();
        // a medio instalar y falta la contraseña: se va directo a ella
        field.text = layerName === "clip" ? "/" : !Ui.query && Pkgs.phase === "ask" && modes.some(m => m[0] === "+") ? "+" : Ui.query;
        Ui.query = "";
        sel = 0;
        clips.exec(clips.command);
        field.input.cursorPosition = field.text.length;
        field.grab();
    }
    Connections { target: Ui; function onQueryChanged() { if (b.shown && Ui.query !== "" && b.layerName === "launcher") b.start(); } }
    // cambiar de modo conserva lo escrito
    function setMode(m) { field.text = m + (mode ? text.slice(1) : text); field.input.cursorPosition = field.text.length; field.grab(); }
    function stepMode(d) { const i = modes.findIndex(m => m[0] === mode); setMode(modes[(i + d + modes.length) % modes.length][0]); }

    // el apartado elegido, a la vista: puede haber más de los que caben
    function bringChip() {
        Qt.callLater(() => {
            const c = chipRep.itemAt(modes.findIndex(m => m[0] === mode));
            if (!c || chips.width <= 0) return;
            const top = Math.max(0, chipRow.width - chips.width), to = c.x < chips.contentX ? c.x - 30 : c.x + c.width > chips.contentX + chips.width ? c.x + c.width - chips.width + 30 : chips.contentX;
            chipGo.to = Math.max(0, Math.min(top, to));
            chipGo.restart();
        });
    }

    function copy(t) { Snd.play("copia"); Quickshell.execDetached(["wl-copy", "--", t]); }
    // lo que usa la pantalla espera a que esta capa se haya ido
    function later(...cmd) { Quickshell.execDetached(["sh", "-c", "sleep 0.4; exec \"$@\"", "sh", Env.bin, ...cmd]); }
    function shell(cmd, hidden) {
        if (hidden) return Env.launch(cmd);
        Apps.inTerm(cmd + "\nexec \"${SHELL:-sh}\"");
    }
    function none(icon, title, sub) { return [{ icon: icon, title: title, sub: sub ?? "", run: null }]; }

    // ---- portapapeles
    property var clipList: null         // null = aún no se sabe
    property bool clipMissing: false
    property bool wiping: false
    // ---- paquetes
    function pkgRow(p) { return { icon: p.got ? "check_circle" : "deployed_code", title: p.name, ver: p.ver, sub: p.desc, pkg: p, stay: true, run: () => Pkgs.open(p) }; }
    function pkgRows(q) {
        if (!q) return none("deployed_code", Tr.t("Escribe el nombre de un programa"), Tr.t("Busca en los repositorios oficiales y en AUR"));
        if (!Pkgs.ready) return [];
        const o = [];
        if (Pkgs.repo.length) o.push({ head: Tr.t("Repositorios oficiales") }, ...Pkgs.repo.map(pkgRow));
        if (Pkgs.aur.length) o.push({ head: "AUR", aur: true, note: Tr.t("de la comunidad") }, ...Pkgs.aur.map(pkgRow));
        else if (Pkgs.more || Pkgs.note) o.push({ head: "AUR", aur: true, note: Pkgs.more ? Tr.t("buscando…") : Pkgs.note });
        return o.length ? o : none("search_off", Tr.t("Ningún paquete se llama así"));
    }
    readonly property string pkgText: mode === "+" ? term : ""
    onPkgTextChanged: Pkgs.find(pkgText)
    onRowsChanged: if (rows[sel]?.head !== undefined) { const i = rows.findIndex(r => r.head === undefined); if (i >= 0) sel = i; }

    onModeChanged: { wiping = false; bringChip(); }
    onTextChanged: { sel = 0; wiping = false; if (text[0] === "@") wait.restart(); }
    Process {
        id: clips
        command: ["sh", "-c", "command -v cliphist >/dev/null || exit 9; exec cliphist list 2>/dev/null"]
        stdout: StdioCollector { id: clipOut }
        onExited: code => {
            b.clipMissing = code === 9;
            b.clipList = clipOut.text.split("\n").filter(l => l.includes("\t")).map(l => {
                const i = l.indexOf("\t"), t = l.slice(i + 1), img = t.match(/^\[\[ binary data ([\d.]+ \w+) (\w+) (\d+)x(\d+) \]\]$/);
                return { id: l.slice(0, i), line: l, img: img, text: t.replace(/\s+/g, " ").trim() };
            });
        }
    }
    function clipRow(c) {
        const hex = c.text.match(/^#(?:[0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$/i);
        const o = { run: () => { Snd.play("copia"); Quickshell.execDetached(["sh", "-c", "printf %s \"$1\" | cliphist decode | wl-copy", "sh", c.line]); }, del: c };
        if (c.img) return Object.assign(o, { thumb: { id: c.id, line: c.line }, title: Tr.t("Imagen"), sub: c.img[3] + " × " + c.img[4] + " · " + c.img[1] });
        if (hex) return Object.assign(o, { dot: argb(c.text), title: c.text, sub: Tr.t("Color") });
        const url = /^(https?|ftp|file):\/\/\S+$/i.test(c.text);
        return Object.assign(o, { icon: url ? "link" : "content_paste", title: c.text || " ", sub: url ? Tr.t("Enlace") : Tr.t("Texto") });
    }
    function drop(c) {
        clipList = clipList.filter(x => x !== c);
        sel = Math.max(0, Math.min(sel, rows.length - 1));
        Quickshell.execDetached(["sh", "-c", "printf '%s\\n' \"$1\" | cliphist delete", "sh", c.line]);
    }
    function wipe() {
        wiping = false;
        clipList = [];
        Quickshell.execDetached(["cliphist", "wipe"]);
    }

    // ---- emoji: se leen la primera vez que se piden
    property var faces: null
    readonly property bool wantFaces: mode === "!"
    FileView {
        path: b.wantFaces || b.faces ? Quickshell.shellPath("panels/LauncherEmoji.json") : ""
        onLoaded: b.faces = JSON.parse(text())
    }
    function faceRows(q) {
        if (!faces) return [];
        const es = Tr.lang === "es", words = Apps.fold(q).split(/\s+/).filter(w => w), hit = t => words.every(w => t.includes(w));
        const kao = faces.kaomoji.filter(k => !words.length || hit(Apps.fold(k.join(" ")))).map(k => ({ icon: "mood", title: k[0], sub: es ? k[2] : k[1], run: () => copy(k[0]) }));
        const emo = [];
        for (const e of faces.emoji) {
            const name = es ? e[2] : e[1], n = words.length ? Apps.fold(name) : "";
            if (words.length && !hit(n) && !hit(Apps.fold(e.join(" ")))) continue;
            const p = !words.length ? 0 : n === words[0] ? 3 : n.startsWith(words[0]) ? 2 : hit(n) ? 1 : 0;
            emo.push({ p: p, glyph: e[0], title: Tr.cap(name), sub: "", run: () => copy(e[0]) });
        }
        emo.sort((x, y) => y.p - x.p);
        return words.length ? emo.concat(kao) : kao.concat(emo);
    }

    // ---- colores
    function argb(h) {                  // #rrggbbaa de la web -> #aarrggbb de Qt
        return h.length === 9 ? "#" + h.slice(7) + h.slice(1, 7) : h;
    }
    function hex(c) { const h = v => Math.round(v * 255).toString(16).padStart(2, "0"); return "#" + h(c.r) + h(c.g) + h(c.b); }
    function colorRows(q) {
        const o = [], m = q.replace(/^#/, "").match(/^(?:[0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$/i);
        if (m) {
            const h = "#" + m[0].toLowerCase(), c = Qt.color(argb(h)), n = v => Math.round(v * 255), k = Math.max(0, c.hslHue);
            const rgb = "rgb(" + [n(c.r), n(c.g), n(c.b)].join(", ") + ")", hsl = "hsl(" + Math.round(k * 360) + ", " + Math.round(c.hslSaturation * 100) + "%, " + Math.round(c.hslLightness * 100) + "%)";
            for (const t of [h, rgb, hsl]) o.push({ dot: argb(h), title: t, sub: Tr.t("Intro lo copia"), run: () => copy(t) });
        }
        const f = Apps.fold(q), ok = t => m || !f || Apps.fold(t).includes(f), pick = Tr.t("Elegir un color de la pantalla");
        if (ok(pick)) o.push({ icon: "colorize", title: pick, sub: Tr.t("Se copia el código"), run: () => later("pick") });
        if (m) return o;
        for (const [name, c] of [[Tr.t("Color principal"), Col.p], [Tr.t("Contenedor principal"), Col.pc], [Tr.t("Color secundario"), Col.s], [Tr.t("Contenedor secundario"), Col.sc], [Tr.t("Color terciario"), Col.t], [Tr.t("Contenedor terciario"), Col.tc], [Tr.t("Superficie"), Col.bg], [Tr.t("Texto"), Col.on]]) {
            const h = hex(c);
            if (ok(name + " " + h)) o.push({ dot: h, title: name, sub: h + " · " + Tr.t("de la paleta actual"), run: () => copy(h) });
        }
        return o.length ? o : none("palette", Tr.t("Escribe un código de color"), Tr.t("Por ejemplo, %1", "#8ab4f8"));
    }

    // ---- música: lo que suena y, con spotify_player, su buscador
    property var found: null            // { q, data } | { q, error }
    Timer { id: wait; interval: 450; onTriggered: if (b.mode === "@" && b.term && b.term !== b.found?.q && !songs.running) { songs.q = b.term; songs.running = true; } }
    Process {
        id: songs
        property string q
        command: ["sh", "-c", "command -v spotify_player >/dev/null || exit 9; exec timeout 15 spotify_player search \"$1\" 2>/dev/null", "sh", q]
        stdout: StdioCollector { id: songOut }
        onExited: code => {
            let data = null;
            try { data = JSON.parse(songOut.text); } catch (e) {}
            b.found = data ? { q: q, data: data } : { q: q, error: code === 9 ? "missing" : "net" };
            if (b.mode === "@" && b.term !== q) wait.restart();
        }
    }
    function musicRows(q) {
        const o = [], names = l => (l ?? []).map(a => a.name).join(", "), id = x => String(x.id).split(":").pop(), play = (...a) => () => Quickshell.execDetached(["spotify_player", "playback", "start", ...a]);
        if (!q) {
            const p = Media.p;
            for (const x of Media.all) if (x.trackTitle) o.push({ icon: x.isPlaying ? "pause" : "play_arrow", title: x.trackTitle, sub: [x.trackArtist, x.identity].filter(s => s).join(" · "), stay: true, run: () => { if (x.canTogglePlaying) x.togglePlaying(); } });
            if (Media.there && p.canGoNext) o.push({ icon: "skip_next", title: Tr.t("Siguiente"), sub: p.identity, stay: true, run: () => Media.next() });
            if (Media.there && p.canGoPrevious) o.push({ icon: "skip_previous", title: Tr.t("Anterior"), sub: p.identity, stay: true, run: () => Media.prev() });
            return o.length ? o : none("music_off", Tr.t("No suena nada"), Tr.t("Escribe una canción, un artista o un álbum"));
        }
        if (!found || found.q !== q && !found.data) return none("search", Tr.t("Buscando…"), q);
        if (found.error === "missing") return none("music_off", Tr.t("Buscar canciones necesita spotify-player"), Tr.t("Se instala con los extras de música"));
        if (found.error) return none("cloud_off", Tr.t("spotify-player no responde"), Tr.t("Ábrelo, inicia sesión y vuelve a buscar"));
        const d = found.data;
        for (const t of (d.tracks ?? []).slice(0, 8)) o.push({ icon: "music_note", title: t.name, sub: names(t.artists) + (t.album ? " · " + t.album.name : ""), run: play("track", "--id", id(t)) });
        for (const a of (d.artists ?? []).slice(0, 3)) o.push({ icon: "artist", title: a.name, sub: Tr.t("Artista"), run: play("context", "--id", id(a), "artist") });
        for (const a of (d.albums ?? []).slice(0, 4)) o.push({ icon: "album", title: a.name, sub: Tr.t("Álbum") + " · " + names(a.artists), run: play("context", "--id", id(a), "album") });
        for (const l of (d.playlists ?? []).slice(0, 4)) o.push({ icon: "queue_music", title: l.name, sub: Tr.t("Lista"), run: play("context", "--id", id(l), "playlist") });
        return o.length ? o : none("search_off", Tr.t("Nada coincide"), q);
    }

    // ---- apps
    function runRow(q, sub) { return { icon: "terminal", title: mode ? q : Tr.t("Ejecutar %1", q), sub: sub, run: shift => shell(q, shift) }; }
    function appRows(q) {
        const o = [], k = Apps.fold(q);
        if (Calc.looks(q)) { const v = Calc.calc(q); if (v !== null) o.push({ icon: "calculate", title: String(v), sub: q + " · " + Tr.t("Intro copia el resultado"), run: () => copy(String(v)) }); }
        // una dirección: abrirla o convertirla en una app
        if (WebApps.looks(q)) {
            const u = /^https?:/i.test(q) ? q : "https://" + q;
            o.push({ icon: "open_in_browser", title: Tr.t("Abrir %1", WebApps.host(u)), sub: Tr.t("En el navegador"), run: () => Quickshell.execDetached(["xdg-open", u]) });
            o.push({ icon: "web_asset", title: Tr.t("Crear una app web"), sub: Tr.t("%1, con su ventana y su icono", WebApps.host(u)), run: () => { Ui.goSettings("webapps"); WebApps.add(u, ""); } });
        }
        const list = Apps.find(q).map(e => ({ app: e, title: e.name, sub: e.genericName || e.comment || "", run: () => Apps.open(e) }));
        const mine = { icon: "settings", title: Tr.t("Ajustes"), sub: "Mosaiku", run: () => Ui.goSettings("") };
        if (!k) list.push(mine);
        else if (Apps.fold(mine.title + " mosaiku").split(" ").some(w => w.startsWith(k))) list.unshift(mine);
        o.push(...list);
        return o.length ? o : [runRow(q, Tr.t("Ninguna app coincide"))];
    }

    readonly property var rows: {
        const q = term;
        switch (mode) {
        case "+": return pkgRows(q);
        case "=": {
            const v = Calc.calc(q);
            if (v === null) return none("calculate", q ? "…" : Tr.t("Escribe una cuenta"), Tr.t("Vale con + − × ÷ ^ %, paréntesis y sqrt, sin, log…"));
            return [{ icon: "calculate", title: String(v), sub: Tr.t("Intro copia el resultado"), run: () => copy(String(v)) }];
        }
        case ">": return q ? [runRow(q, Tr.t("Se ejecuta en la terminal · con Mayús, sin ventana"))] : none("terminal", Tr.t("Escribe un comando"), Tr.t("Se ejecuta en la terminal · con Mayús, sin ventana"));
        case "/": {
            if (clipMissing) return none("content_paste_off", Tr.t("El historial necesita cliphist"));
            if (!clipList) return [];
            const k = Apps.fold(q), l = clipList.map(clipRow).filter(r => !k || Apps.fold(r.title + " " + (r.thumb ? "" : r.sub)).includes(k));
            return l.length ? l : none("content_paste", clipList.length ? Tr.t("Nada coincide") : Tr.t("Aún no has copiado nada"));
        }
        case "!": { const l = faceRows(q); return l.length || !faces ? l : none("sentiment_neutral", Tr.t("Nada coincide"), Tr.t("Prueba con gato, corazón o risa")); }
        case "#": return colorRows(q);
        case "@": return musicRows(q);
        }
        return appRows(q);
    }
    function go(i, shift) {
        const r = rows[i];
        if (!r?.run) return;
        if (!r.stay) Ui.close();
        r.run(shift);
    }
    function move(d, wrap) {
        const n = rows.length;
        if (!n || !rows.some(r => r.head === undefined)) return;
        let i = wrap ? (sel + d + n) % n : Math.max(0, Math.min(n - 1, sel + d));
        // los títulos de grupo se saltan
        const k = d < 0 && i > 0 || wrap && d < 0 ? -1 : 1;
        for (let t = 0; t < n && rows[i].head !== undefined; t++) i = (i + k + n) % n;
        sel = i;
    }

    Connections {
        target: field.input.Keys
        function onPressed(e) {
            const shift = !!(e.modifiers & Qt.ShiftModifier), ctrl = !!(e.modifiers & Qt.ControlModifier);
            e.accepted = true;
            if (e.key === Qt.Key_Down || ctrl && (e.key === Qt.Key_J || e.key === Qt.Key_N)) b.move(1, true);
            else if (e.key === Qt.Key_Up || ctrl && (e.key === Qt.Key_K || e.key === Qt.Key_P)) b.move(-1, true);
            else if (e.key === Qt.Key_PageDown) b.move(b.most, false);
            else if (e.key === Qt.Key_PageUp) b.move(-b.most, false);
            else if (e.key === Qt.Key_Tab) b.stepMode(1);
            else if (e.key === Qt.Key_Backtab) b.stepMode(-1);
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) b.go(b.sel, shift);
            else if (e.key === Qt.Key_Delete && shift && b.rows[b.sel]?.del) b.drop(b.rows[b.sel].del);
            else e.accepted = false;
        }
    }

    // la caja mide lo que pide la lista; el hueco que sobra también cierra
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: Ui.close() }
    RectangularShadow { anchors.fill: card; radius: card.radius; blur: Mat.on ? 40 : 28; offset.y: Mat.on ? 22 : 6; offset.x: Mat.on ? 10 : 0; color: Mat.on ? Mat.cast : Qt.rgba(0, 0, 0, 0.38) }
    Rectangle { visible: Mat.on; x: card.x + (Mat.raw ? Mat.slab : 0); y: card.y + Mat.slab; width: card.width; height: card.height; radius: card.radius; color: Mat.edge(card.color) }
    Rectangle {
        id: card
        width: parent.width
        height: b.deep ? b.height : list.y + list.height + 20
        y: b.up ? parent.height - height : 0
        radius: Mat.pick(32, 24, 28)
        color: Mat.paint("launcher", Col.low)
        clip: true
        Relief { h: 0 }
        Behavior on height { AMed {} }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

        LauncherPkg { visible: b.deep; anchors { fill: parent; margins: 20 } onClosed_: field.grab() }
        Field {
            id: field
            visible: !b.deep
            x: 20; y: 20
            width: parent.width - 40; height: 60
            icon: b.mode === "/" ? "content_paste" : "search"
            hint: b.mode === "+" ? "" : Tr.t("Busca apps o haz una cuenta")
            IcBtn { visible: field.text !== ""; size: 40; icon: "close"; tip: Tr.t("Vaciar"); activeFocusOnTab: false; onClicked: { field.text = ""; field.grab(); } }
        }
        Flickable {
            id: chips
            visible: !b.wiping && !b.deep
            x: 20; y: Mat.on ? 92 : 94
            width: parent.width - 40 - (b.mode === "/" ? 42 : 0); height: Mat.on ? 40 : 34
            contentWidth: chipRow.width
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            onWidthChanged: b.bringChip()
            NumberAnimation { id: chipGo; target: chips; property: "contentX"; duration: Mo.off ? 0 : 220; easing.type: Easing.OutCubic }
            WheelHandler { acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; onWheel: e => chips.contentX = Math.max(0, Math.min(chips.contentWidth - chips.width, chips.contentX - (e.angleDelta.y + e.angleDelta.x) / 2)) }
            Row {
                id: chipRow
                spacing: 6
                Repeater {
                    id: chipRep
                    model: b.modes
                    Chip { required property var modelData; text: modelData[1]; icon: modelData[0] === "+" && Pkgs.busy ? "downloading" : ""; on: b.mode === modelData[0]; activeFocusOnTab: false; onClicked: b.setMode(modelData[0]) }
                }
            }
        }
        ListView {
            id: list
            visible: !b.deep
            x: 20; y: 142
            width: parent.width - 40
            height: Math.min(b.height - y - 20, b.mode === "+" && b.term ? b.height : Math.max(1, Math.min(b.most, b.rows.length)) * b.line - b.gap)
            clip: true
            spacing: b.gap
            model: b.rows
            currentIndex: b.sel
            highlightMoveDuration: Mo.off ? 0 : 160
            boundsBehavior: Flickable.StopAtBounds
            delegate: LauncherRow {
                width: list.width
                on: index === b.sel && can
                first: index === 0
                last: index === list.count - 1
                onPicked: shift => { b.sel = index; b.go(index, shift); }
                onDropped: b.drop(modelData.del)
            }
            // la rueda va de fila en fila
            property real to: 0
            NumberAnimation { id: glide; target: list; property: "contentY"; to: list.to; duration: Mo.off ? 0 : 180; easing.type: Easing.OutCubic }
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: e => {
                    const top = Math.max(0, list.contentHeight - list.height), now = glide.running ? list.to : list.contentY;
                    if (e.angleDelta.y % 120) {    // panel táctil: sigue al dedo
                        list.contentY = Math.max(0, Math.min(top, now - (e.pixelDelta.y || e.angleDelta.y / 2)));
                        return;
                    }
                    list.to = Math.max(0, Math.min(top, Math.round((now - e.angleDelta.y / 120 * 2 * b.line) / b.line) * b.line));
                    glide.restart();
                }
            }
        }
        Rectangle { visible: !b.deep && list.contentHeight > list.height + 1; anchors.right: parent.right; anchors.rightMargin: 8; y: list.y + list.visibleArea.yPosition * list.height; width: 4; height: Math.max(24, list.visibleArea.heightRatio * list.height); radius: 2; color: Col.thin }
        IcBtn {
            visible: b.mode === "/" && !b.wiping && (b.clipList?.length ?? 0) > 0
            anchors { right: parent.right; rightMargin: 20 }
            y: 94; size: 34
            icon: "delete_sweep"
            tip: Tr.t("Borrar todo el historial")
            activeFocusOnTab: false
            onClicked: { b.wiping = true; field.grab(); }
        }
        Item {
            visible: b.wiping
            x: 20; y: 94
            width: parent.width - 40; height: 34
            Tx { anchors.verticalCenter: parent.verticalCenter; leftPadding: 4; text: Tr.t("¿Borrar todo el historial?"); w: 600 }
            Row {
                anchors.right: parent.right
                spacing: 6
                Btn { implicitHeight: 34; size: 14; kind: "text"; text: Tr.t("Cancelar"); activeFocusOnTab: false; onClicked: b.wiping = false }
                Btn { implicitHeight: 34; size: 14; kind: "danger"; text: Tr.t("Borrar"); activeFocusOnTab: false; onClicked: b.wipe() }
            }
        }
    }
}
