import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.services
import qs.ui

Page {
    id: pg
    // ---- apps
    property var apps: ({})
    Ask { args: ["apps"]; onGot: j => pg.apps = j }
    component AppPick: Opt {
        id: ap
        property string kind
        readonly property var list: (pg.apps[kind] ?? []).map(a => ({ v: a.id, t: a.name }))
        readonly property string now: Cfg.d.apps[kind] ?? ""
        Pick {
            tip: ap.title
            options: [{ v: "", t: Tr.t("Automática") }, ...ap.list, ...(ap.now && !ap.list.some(a => a.v === ap.now) ? [{ v: ap.now, t: ap.now }] : [])]
            value: ap.now
            onPick: v => Cfg.set("apps." + ap.kind, v)
        }
        Btn { text: Tr.t("Abrir"); kind: "text"; pad: 10; onClicked: Env.run("open", ap.kind) }
    }
    Head { text: Tr.t("Apps de cada día") }
    LGroup {
        width: parent.width
        AppPick { kind: "browser"; icon: "language"; title: Tr.t("Navegador"); sub: Tr.t("El que abre su atajo") }
        AppPick { kind: "terminal"; icon: "terminal"; title: Tr.t("Terminal") }
        AppPick { kind: "files"; icon: "folder"; title: Tr.t("Archivos") }
        AppPick { kind: "editor"; icon: "edit_note"; title: Tr.t("Editor de texto") }
    }
    Head { text: Tr.t("Juegos") }
    LGroup {
        width: parent.width
        OptSw { key: "game_auto"; icon: "stadia_controller"; title: Tr.t("Modo juego automático"); sub: Tr.t("Con un juego a pantalla completa") }
        OptSw { icon: "sports_esports"; title: Tr.t("Modo juego ahora"); sub: Tr.t("Para lo animado, deja las teclas al juego y espera los avisos"); on: Game.on; onFlipped: Game.toggle() }
    }

    // ---- micrófono
    property bool noiseReady: true
    property string noiseError: ""
    property var takes: null
    Ask { args: ["noise", "status"]; onGot: j => pg.noiseReady = j.ready }
    Process {
        id: rec
        command: [Env.bin, "noise-test"]
        stdout: StdioCollector { onStreamFinished: { let j = { error: Tr.t("No se pudo grabar") }; try { j = JSON.parse(text); } catch (e) {} pg.noiseError = j.error ?? ""; pg.takes = j.error ? null : j; } }
    }
    Process { id: play; property string which; function hear(w) { running = false; which = w; command = ["pw-play", pg.takes[w]]; running = true; } }
    Head { text: Tr.t("Micrófono sin ruido") }
    LGroup {
        width: parent.width
        OptSw {
            icon: "noise_control_on"; title: Tr.t("Limpiar mi voz")
            sub: pg.noiseReady ? Tr.t("Ventilador, oficina y teclado. Elige «Micrófono sin ruido» en la app que uses") : Tr.t("Falta el paquete noise-suppression-for-voice")
            on: Cfg.d.noise.on
            enabled: pg.noiseReady || on
            opacity: enabled ? 1 : 0.7
            onFlipped: v => Env.run("noise", v ? "on" : "off")
        }
        Opt {
            id: vad
            visible: Cfg.d.noise.on
            title: Tr.t("Cuánto filtra"); sub: Tr.t("Si te corta palabras, bájalo")
            Slid { width: vad.roomy ? 280 : vad.inner; wheel: false; tip: vad.title; value: Cfg.d.noise.vad / 100; onDone: v => { Cfg.set("noise.vad", Math.round(v * 100)); Act.later("noise", "apply"); } }
        }
        Opt {
            visible: Cfg.d.noise.on
            title: Tr.t("Probar mi voz")
            sub: pg.noiseError || (rec.running ? Tr.t("Habla: se graban cinco segundos…") : pg.takes ? Tr.t("Compara las dos grabaciones") : Tr.t("Graba cinco segundos con filtro y sin él"))
            Btn { visible: !!pg.takes && !rec.running; text: Tr.t("Sin filtro"); on: play.running && play.which === "raw"; onClicked: play.hear("raw") }
            Btn { visible: !!pg.takes && !rec.running; text: Tr.t("Con filtro"); on: play.running && play.which === "clean"; onClicked: play.hear("clean") }
            Btn { icon: pg.takes ? "replay" : "mic"; text: pg.takes ? "" : Tr.t("Grabar"); enabled: !rec.running; onClicked: { pg.takes = null; rec.running = true; } }
        }
    }

    // ---- cámara
    property var cam: null
    property var pics: []
    Ask { args: ["camera", "status"]; onGot: j => pg.cam = j }
    readonly property string camWhy: !cam ? Tr.t("Comprobando…") : !cam.camera ? Tr.t("No hay ninguna cámara conectada") : !cam.obs ? Tr.t("Falta OBS Studio") : !cam.plugin ? Tr.t("Falta el complemento obs-backgroundremoval") : !cam.module ? Tr.t("Falta el módulo de cámara virtual (v4l2loopback)") : ""
    Process {
        running: Cfg.d.camera.effect === "image"
        command: ["sh", "-c", "find \"$(xdg-user-dir PICTURES 2>/dev/null || echo ~/Pictures)\" \"$1\" \"$2\" -maxdepth 2 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) 2>/dev/null | head -400", "sh", Env.data + "/wallpapers", Env.data + "/app/assets/wallpapers"]
        stdout: StdioCollector { onStreamFinished: pg.pics = [...new Set(text.split("\n").filter(l => l))].map(p => ({ v: p, t: p.split("/").pop(), s: p.split("/").slice(0, -1).join("/").replace(Env.home, "~") })) }
    }
    // OBS lee la escena al abrirse: con otro efecto, se cierra y se vuelve a abrir
    function camAgain() { if (Cfg.d.camera.on) Quickshell.execDetached(["sh", "-c", "sleep .4; \"$0\" camera off; \"$0\" camera on", Env.bin]); }
    Head { text: Tr.t("Cámara") }
    LGroup {
        width: parent.width
        OptSw {
            icon: "blur_on"; title: Tr.t("Efectos de cámara")
            sub: pg.camWhy || Tr.t("Elige la cámara «Mosaiku» en la app que uses. Abre OBS minimizado")
            on: Cfg.d.camera.on
            enabled: pg.camWhy === "" || on
            opacity: enabled ? 1 : 0.7
            onFlipped: v => Env.run("camera", v ? "on" : "off")
        }
        OptSeg { visible: pg.camWhy === "" || Cfg.d.camera.on; key: "camera.effect"; title: Tr.t("Detrás de mí"); options: [{ v: "blur", t: Tr.t("Desenfocar") }, { v: "image", t: Tr.t("Una imagen") }]; onPicked: pg.camAgain() }
        Opt {
            visible: (pg.camWhy === "" || Cfg.d.camera.on) && Cfg.d.camera.effect === "image"
            title: Tr.t("Imagen de fondo")
            sub: Cfg.d.camera.image ? "" : Tr.t("De tu carpeta de imágenes o de los fondos")
            Pick { tip: Tr.t("Imagen de fondo"); max: 300; options: pg.pics; value: Cfg.d.camera.image; text: Cfg.d.camera.image.split("/").pop() || Tr.t("Elegir"); onPick: v => { Cfg.set("camera.image", v); pg.camAgain(); } }
        }
    }
}
