import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import qs.core

// la conversación con PAM. Solo hay una salida, passed(), y solo la da un éxito de PAM.
// La contraseña vive en `pw` mientras se escribe y se borra al enviarla, acierte o no
Scope {
    id: a
    property bool fake: false           // vista previa: no se comprueba nada
    property string pw
    property string prompt              // lo que pide PAM cuando no es la contraseña de siempre
    property bool echo: false
    property bool busy: false
    property string note
    property string kind: "info"
    property string icon
    property bool finger: false         // el lector está esperando un dedo
    property bool free: false           // PAM ya dijo que sí sin preguntar nada (cuenta sin contraseña): falta que lo pida la persona
    signal passed()
    signal failed()

    property string next                // enviada antes de que PAM la pidiera
    property bool asked: false
    property bool heard: false

    function say(text, k, i) { kind = k ?? "info"; if (text) icon = i ?? ""; note = text; }
    function type(t) { if (busy) return; pw = t; if (kind === "bad" && t) say(""); }
    function send() {
        if (fake) { pw = ""; a.passed(); return; }
        if (free) { a.passed(); return; }
        if (busy || !pw) return;
        const s = pw;
        pw = "";
        say("");
        busy = true;
        if (main.responseRequired) answer(s);
        else { next = s; again.stop(); talk(); }
    }
    function talk() {
        if (main.active || main.start()) return;
        busy = false; next = "";
        say(Tr.t("No se pudo comprobar. Vuelve a intentarlo"), "bad", "error");
        again.interval = 5000;
        again.restart();
    }
    function answer(s) { next = ""; asked = true; main.respond(s); }

    // qué admite el inicio de sesión de este equipo
    component Conf: FileView { blockLoading: true; printErrors: false; readonly property bool reads: /^[^#\n]*pam_fprintd/m.test(text() ?? "") }
    Conf { id: c1; path: "/etc/pam.d/login" }
    Conf { id: c2; path: "/etc/pam.d/system-local-login" }
    Conf { id: c3; path: "/etc/pam.d/system-login" }
    Conf { id: c4; path: "/etc/pam.d/system-auth" }
    // con la huella delante, "login" no pide la contraseña hasta que el lector se cansa: se separan si se puede
    readonly property bool split: (c1.reads || c2.reads || c3.reads) && !c4.reads && (c4.text() ?? "") !== ""

    PamContext {
        id: main
        config: a.split || !c1.text() ? "system-auth" : "login"
        onPamMessage: {
            if (responseRequired) {
                if (a.next) { a.answer(a.next); return; }
                a.busy = false;
                a.echo = responseVisible;
                a.prompt = /^\s*(password|contraseña|clave)[^:]*:?\s*$/i.test(message) ? "" : message.trim().replace(/:$/, "");
            } else if (message) {
                a.heard = true;
                a.finger = !messageIsError && /finger|huella|dedo/i.test(message);
                a.say(message.trim(), messageIsError ? "bad" : "info", a.finger ? "fingerprint" : messageIsError ? "error" : "info");
            }
        }
        onCompleted: r => {
            const waited = a.asked || a.heard;
            a.busy = false; a.next = ""; a.pw = ""; a.prompt = ""; a.echo = false; a.asked = false; a.heard = false; a.finger = false;
            if (r === PamResult.Success) {
                if (waited) a.passed(); else a.free = true;
                return;
            }
            if (r === PamResult.Error) a.say(Tr.t("No se pudo comprobar. Vuelve a intentarlo"), "bad", "error");
            else if (r === PamResult.MaxTries) a.say(Tr.t("Demasiados intentos. Espera un poco"), "bad", "error");
            else if (a.kind !== "bad" || !a.note) a.say(Tr.t("Contraseña incorrecta"), "bad", "error");
            a.failed();
            again.interval = waited && r === PamResult.Failed ? 20 : 3000;
            again.restart();
        }
    }
    Timer { id: again; running: !a.fake; interval: 1; onTriggered: a.talk() }

    PamContext {
        id: dedo
        property int tries: 0
        property real since: 0
        configDirectory: "pam"
        config: "huella"
        onPamMessage: {
            a.finger = true;
            if (messageIsError) a.say(Tr.t("No se reconoce la huella"), "bad", "fingerprint");
            else if (!a.note) a.say(Tr.t("También puedes usar la huella"), "info", "fingerprint");
        }
        onCompleted: r => {
            if (r === PamResult.Success) { a.passed(); return; }
            a.finger = false;
            if (a.icon === "fingerprint") a.say("");
            // un error al instante es que no hay lector o ninguna huella guardada; tras un rato, que nadie puso el dedo
            if (r === PamResult.Error && Date.now() - since < 5000) return;
            if (r !== PamResult.Error) { a.say(Tr.t("No se reconoce la huella"), "bad", "fingerprint"); a.failed(); if (++tries >= 5) return; }
            more.restart();
        }
    }
    Timer { id: more; interval: 600; running: !a.fake && a.split; onTriggered: { dedo.since = Date.now(); dedo.start(); } }
}
