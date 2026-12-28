pragma Singleton
import QtQuick
import Quickshell
import qs.core

// modo juego: a mano (Super+Mayús+G) o solo, con un juego a pantalla completa. Para animaciones y espera los avisos
Singleton {
    id: g
    property bool forced: false
    readonly property string cls: Hypr.active?.class ?? ""
    readonly property bool auto_: Cfg.d.game_auto && Hypr.fullscreen && /^(steam_app_|gamescope|.*\.exe$|lutris|heroic|minecraft|org\.libretro|retroarch|dolphin-emu|pcsx2|rpcs3|cs2|dota2|hl2_linux|factorio|love)/i.test(cls)
    readonly property bool on: forced || auto_
    // con algo a pantalla completa nadie ve la barra ni el escritorio: lo animado descansa
    readonly property bool rest: on || Hypr.fullscreen || Mo.off
    function toggle() { forced = !forced; Hypr.lua("hl.dsp.submap(\"" + (forced ? "game" : "reset") + "\")"); }
}
