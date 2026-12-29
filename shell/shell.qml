import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core
import qs.services
import qs.bar
import qs.panels
import qs.settings
import qs.lock
import qs.desk

ShellRoot {
    id: root
    // las actualizaciones reemplazan los archivos y reinician: no hay que recargar a medio copiar
    Component.onCompleted: { Quickshell.watchFiles = false; hello.start(); if (Env.intro && Mo.off) Wall.release(); }
    // la primera vez, la guía; tras actualizar, las novedades
    Timer { id: hello; interval: 1200; onTriggered: if (!Cfg.d.guide_done) Ui.show("guide", Hypr.screen); else if (news.due) Ui.show("news", Hypr.screen) }

    Intro { id: intro }
    Variants { model: Quickshell.screens; Wallpaper {} }
    Variants { model: Quickshell.screens; Desk {} }
    Variants {
        // si el monitor elegido no está conectado, en todos: nunca sin barra
        model: { const on = Quickshell.screens.filter(s => s.name === Cfg.d.bar.screens); return on.length ? on : Quickshell.screens; }
        Bar {}
    }
    Variants { model: Quickshell.screens; Dock {} }
    WallPicker {}
    Guide {}
    News { id: news }
    Launcher {}
    ControlPanel {}
    PowerMenu {}
    Polkit {}
    NotifPops {}
    NotifCenter {}
    OsdView {}
    Calendar {}
    Timers {}
    Battery {}
    Activity {}
    MediaPop {}
    Privacy {}
    Updates {}
    TrayMenu {}
    BarMenu {}
    DeskMenu {}
    Settings {}
    MonitorConfirm {}
    Capture {}
    Overview {}
    Shots { id: shots }
    Idle {}
    Noises {}

    readonly property var profiles: Profiles.list       // que estén vivos desde el principio: los que van a su hora no esperan a que se abra nada

    // desde un atajo no hay módulo pulsado: se abre donde está el suyo, en el centro de la barra
    function pop(name) { const s = Quickshell.screens.find(s => s.name === Hypr.screen) ?? Quickshell.screens[0]; Ui.at = Qt.point(s.x + s.width / 2, 0); Ui.toggle(name, s.name); }

    // «mosaiku …» y los atajos entran por aquí; siempre un texto, aunque vaya vacío
    IpcHandler {
        target: "mosaiku"
        function ping(): string { return "pong"; }
        function launcher(q: string): void { if (Ui.open === "launcher" && !q) Ui.close(); else { Ui.query = q; Ui.show("launcher", Hypr.screen); } }
        function clip(a: string): void { Ui.toggle("clip", Hypr.screen); }
        function panel(t: string): void { if (t) Ui.tab = t; if (t) Ui.show("panel", Hypr.screen); else Ui.toggle("panel", Hypr.screen); }
        function powermenu(a: string): void { Ui.toggle("power", Hypr.screen); }
        function notifs(a: string): void { Ui.toggle("notifs", Hypr.screen); }
        function calendar(a: string): void { root.pop("calendar"); }
        function timer(a: string): void { root.pop("timer"); }
        function activity(a: string): void { root.pop("activity"); }
        function media(a: string): void { root.pop("media"); }
        function profile(n: string): void { const p = Profiles.find(n); if (p) Profiles.apply(p); else Ui.goSettings("profiles"); }
        function unlocked(a: string): void { Wall.release(); }
        function wall(a: string): void { Ui.toggle("wall", Hypr.screen); }
        function overview(a: string): void { Ui.toggle("overview", Hypr.screen); }
        function dock(a: string): void { if (Cfg.d.dock.on) Ui.toggle("dock", Hypr.screen); }
        function capture(a: string): void { Ui.toggle("capture", Hypr.screen); }
        function shot(f: string): void { if (f.endsWith(".png")) Snd.play("captura"); shots.shot(f); }
        function shotEdit(f: string): void { Snd.play("captura"); shots.edit(f); }
        function welcome(a: string): void { Ui.show("guide", Hypr.screen); }
        function news(a: string): void { Ui.show("news", Hypr.screen); }
        function settings(page: string): void { if (page || !Ui.settings) Ui.goSettings(page); else Ui.settings = false; }
        function widgets(a: string): void { Ui.close(); Ui.edit = !Ui.edit; }
        function awake(v: string): void { Extra.awake = v === "on" || v !== "off" && !Extra.awake; }
        function game(v: string): void { if (v !== "on" && v !== "off" || (v === "on") !== Game.forced) Game.toggle(); }
        function osd(k: string): void { if (k === "vol") Snd.play("paso", Audio.vol); Osd.show(k); }
        function sound(id: string): void { Snd.play(id); }
        function osdBright(v: string): void { Osd.show("bright", "", Number(v) / 100); }
        function recording(t: string): void { Extra.recSince = t ? Number(t) * 1000 : 0; }
    }
}
