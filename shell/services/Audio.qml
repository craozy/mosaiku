pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.core

Singleton {
    id: a
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var mic: Pipewire.defaultAudioSource
    readonly property bool ready: Pipewire.ready && !!sink?.audio
    readonly property real vol: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? true
    readonly property real micVol: mic?.audio?.volume ?? 0
    readonly property bool micMuted: mic?.audio?.muted ?? true
    readonly property var nodes: Pipewire.nodes.values
    readonly property var sinks: nodes.filter(n => n.audio && n.isSink && !n.isStream)
    readonly property var mics: nodes.filter(n => n.audio && !n.isSink && !n.isStream && !n.name.endsWith(".monitor"))
    readonly property var streams: nodes.filter(n => n.audio && n.isStream && n.isSink && n.name !== "mosaiku-sonidos")
    // apps que escuchan el micrófono ahora mismo
    readonly property var listeners: nodes.filter(n => n.audio && n.isStream && !n.isSink && !(n.properties["node.name"] ?? "").startsWith("capture.mosaiku") && (n.properties["application.name"] ?? "") !== "cava" && !(n.properties["stream.monitor"] === "true") && !/cava|quickshell/i.test(label(n)))
    readonly property string icon: muted || vol < 0.005 ? "volume_off" : vol < 0.5 ? "volume_down" : "volume_up"

    PwObjectTracker { objects: [...a.sinks, ...a.mics, ...a.streams] }

    function label(n) {
        if (!n) return "";
        if (n.isStream) return n.properties["application.name"] || n.properties["media.name"] || n.name;
        return n.description || n.nickname || n.name;
    }
    function set(n, v) { if (n?.audio) { n.audio.muted = false; n.audio.volume = Math.max(0, Math.min(1, v)); } }
    function flip(n) { if (n?.audio) n.audio.muted = !n.audio.muted; }
    function useSink(n) { Pipewire.preferredDefaultAudioSink = n; }
    function useMic(n) { Pipewire.preferredDefaultAudioSource = n; }
}
