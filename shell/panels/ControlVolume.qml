import QtQuick
import qs.core
import qs.ui
import qs.services

// volumen de la salida o del micrófono; el icono silencia
Slid {
    property bool mic: false
    readonly property var node: mic ? Audio.mic : Audio.sink
    readonly property bool off: mic ? Audio.micMuted : Audio.muted
    enabled: !!node?.audio
    value: node?.audio?.volume ?? 0
    dim: off
    icon: mic ? (off ? "mic_off" : "mic") : Audio.icon
    tip: mic ? Tr.t("Micrófono") : Tr.t("Volumen")
    onMoved: v => { Audio.set(node, v); if (!mic) Snd.play("paso", v); }
    onIconClicked: Audio.flip(node)
}
