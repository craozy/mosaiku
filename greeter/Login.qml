import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd
import qs.core

// quién entra, con qué sesión y la conversación con greetd. La contraseña se borra al enviarla
Scope {
    id: g
    readonly property bool fake: Env.preview
    property string pw
    property string note
    property string kind: "info"
    property string icon
    property bool busy: false
    property string prompt              // lo que pregunta el sistema cuando no es la contraseña de siempre
    property bool echo: false
    property bool naming: false         // escribiendo el nombre de otra persona
    property bool ready: false          // greetd dijo que sí: el mosaico tapa y arranca la sesión
    signal failed()

    property var users: []              // { id, name, face, shell }
    property string user
    readonly property var who: users.find(u => u.id === user) ?? ({ id: user, name: user, face: "", shell: "" })
    property var found: []
    readonly property var sessions: [...found, { id: "console", name: Tr.t("Consola"), exec: "", desktop: "" }]
    property string session
    readonly property var chosen: sessions.find(s => s.id === session) ?? sessions[0]

    property string next                // enviada antes de que la pidan
    property bool told: false           // llegó un aviso tras la contraseña: hay que dar tiempo a leerlo
    property bool asked: false

    function say(text, k, i) { kind = k ?? "info"; if (text) icon = i ?? ""; note = text; }
    function type(t) { if (busy) return; pw = t; if (kind === "bad" && t) say(""); }
    function pick(id) {
        if (!fake && Greetd.state !== GreetdState.Inactive) { Greetd.cancelSession(); calm.restart(); }
        naming = false; prompt = ""; echo = false; pw = ""; next = "";
        say("");
        user = id;
    }
    function other() { pick(user); naming = true; echo = true; prompt = Tr.t("Nombre de usuario"); }
    function send() {
        if (busy) return;
        const s = pw;
        pw = "";
        say("");
        if (naming) { if (s.trim()) pick(s.trim()); return; }
        if (!user) { other(); return; }
        if (fake) { ready = true; return; }
        if (!Greetd.available) { say(Tr.t("El servicio de acceso no responde"), "bad", "error"); failed(); return; }
        busy = true;
        if (asked) { asked = false; prompt = ""; echo = false; Greetd.respond(s); return; }
        next = s;
        told = false;
        if (!calm.running) Greetd.createSession(user);
    }
    // al cancelar, greetd contesta «hecho»: abrir otra sesión antes de leerlo haría pasar esa respuesta por un sí
    Timer { id: calm; interval: 400; onTriggered: { if (g.busy && !g.asked) Greetd.createSession(g.user); } }

    Connections {
        target: Greetd
        enabled: !g.fake
        function onAuthMessage(message, error, needs, visible) {
            if (!needs) {
                if (message.trim()) { g.told = true; g.say(message.trim(), error ? "bad" : "info", error ? "error" : "info"); }
                return;
            }
            if (g.next && !visible) { const s = g.next; g.next = ""; g.told = false; Greetd.respond(s); return; }
            g.busy = false;
            g.asked = true;
            g.echo = visible;
            g.prompt = /^\s*(password|contraseña|clave)[^:]*:?\s*$/i.test(message) ? "" : message.trim().replace(/:$/, "");
        }
        function onAuthFailure() { g.over(Tr.t("Usuario o contraseña incorrectos")); }
        function onError(e) { g.over(Tr.t("No se pudo entrar: %1", e)); }
        function onReadyToLaunch() { wait.interval = g.told ? 2500 : 1; wait.restart(); }
    }
    function over(text) {
        ready = false; next = ""; pw = ""; asked = false; prompt = ""; echo = false;
        say(text, "bad", "error");
        calm.stop();
        busy = false;
        calm.start();
        failed();
    }
    Timer { id: wait; onTriggered: { g.save(); g.ready = true; } }

    function launch() {
        if (fake) { Qt.quit(); return; }
        if (Greetd.state !== GreetdState.ReadyToLaunch) return;
        const s = chosen, wl = s.exec !== "";
        const cmd = wl ? s.exec.split(/\s+/) : [who.shell || "/bin/sh", "-l"];
        const env = wl ? ["XDG_SESSION_TYPE=wayland", "XDG_SESSION_DESKTOP=" + s.id, "DESKTOP_SESSION=" + s.id, ...(s.desktop ? ["XDG_CURRENT_DESKTOP=" + s.desktop] : [])] : ["XDG_SESSION_TYPE=tty"];
        Greetd.launch(cmd, env);
    }

    // ---- lo de la última vez, en la carpeta de estado (es del usuario de greetd)
    readonly property string run: Env.greeter + "/run"
    property var last: ({})
    function save() { if (!fake) mem.setText(JSON.stringify({ user: user, session: chosen.id, lang: last.lang ?? "" }) + "\n"); }
    function setLang(l) {
        last = Object.assign({}, last, { lang: l });
        Col.j = Object.assign({}, Col.j, { lang: l });
        save();
    }
    FileView {
        id: mem
        path: g.run + "/last.json"
        blockLoading: true; blockWrites: true; atomicWrites: true; printErrors: false
    }
    Component.onCompleted: {
        try { last = JSON.parse(mem.text()) ?? {}; } catch (e) {}
        if (last.lang) Col.j = Object.assign({}, Col.j, { lang: last.lang });
        session = last.session ?? "";
    }
    // se ve: que el guion de sesión no lo tome por un fallo, tampoco si se apaga desde aquí
    Timer { interval: 400; running: !g.fake; onTriggered: Quickshell.execDetached(["sh", "-c", "touch \"$1/ok\"; echo 0 > \"$1/fails\"", "sh", g.run]) }

    // ---- personas y sesiones de este equipo
    Process {
        running: true
        command: ["sh", "-c", "getent passwd | while IFS=: read -r n _ u _ f h s; do [ \"$u\" -ge 1000 ] && [ \"$u\" -lt 60000 ] || continue; case $s in */nologin|*/false|'') continue;; esac; i=/var/lib/AccountsService/icons/$n; [ -r \"$i\" ] || i=; printf '%s\\t%s\\t%s\\t%s\\n' \"$n\" \"${f%%,*}\" \"$s\" \"$i\"; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                g.users = text.split("\n").filter(l => l).map(l => { const p = l.split("\t"); return { id: p[0], name: p[1] || p[0], shell: p[2], face: p[3] ? "file://" + p[3] : "" }; });
                if (g.user) return;
                g.user = g.last.user && (g.fake || !g.users.length || g.users.some(u => u.id === g.last.user)) ? g.last.user : (g.fake ? Env.user : g.users[0]?.id ?? "");
                if (!g.user) g.other();
            }
        }
    }
    Process {
        running: true
        command: ["sh", "-c", "for f in /usr/local/share/wayland-sessions/*.desktop /usr/share/wayland-sessions/*.desktop; do [ -r \"$f\" ] || continue; t=$(sed -n 's/^TryExec=//p' \"$f\" | head -1); [ -z \"$t\" ] || command -v \"$t\" >/dev/null || continue; printf '\\n@@%s\\n' \"$(basename \"$f\" .desktop)\"; cat \"$f\"; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const seen = {}, o = [];
                for (const part of text.split("\n@@").slice(1)) {
                    const L = part.split("\n"), id = L[0], d = {};
                    let on = false;
                    for (const l of L.slice(1)) {
                        if (l.startsWith("[")) on = l.trim() === "[Desktop Entry]";
                        else if (on) { const i = l.indexOf("="); if (i > 0) d[l.slice(0, i).trim()] = l.slice(i + 1).trim(); }
                    }
                    if (seen[id] || !d.Exec || d.Hidden === "true" || d.NoDisplay === "true") continue;
                    seen[id] = 1;
                    o.push({ id: id, name: (d["Name[" + Tr.lang + "]"] || d.Name || id).replace(/\s*\(uwsm-managed\)/, " · uwsm"), exec: d.Exec.replace(/\s*%[a-zA-Z]/g, ""), desktop: (d.DesktopNames ?? "").replace(/;+$/, "").replace(/;/g, ":") });
                }
                g.found = o.sort((a, b) => a.name.localeCompare(b.name));
                if (!g.sessions.some(s => s.id === g.session)) g.session = g.sessions[0].id;
            }
        }
    }
}
