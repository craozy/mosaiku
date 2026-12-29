import QtQuick
import Quickshell.Io
import qs.core
import qs.ui
import qs.services

// quién usa el micrófono, la cámara o la pantalla ahora mismo
Layer {
    name: "privacy"
    place: "at"
    color: Col.mid
    pad: 12
    content: Component {
        PopBody {
            id: b
            wide: 388
            title: Tr.t("Privacidad")
            readonly property var cams: Extra.cams
            readonly property var ears: Audio.listeners.map(n => Audio.label(n)).filter((x, i, a) => x && a.indexOf(x) === i)
            // el portal de Hyprland publica la pantalla como una fuente de vídeo mientras alguien la recibe
            readonly property bool cast: Audio.nodes.some(n => !n.audio && n.name.startsWith("xdg-desktop-portal"))
            Component.onCompleted: Extra.camWatch++
            Component.onDestruction: Extra.camWatch--
            LGroup {
                width: parent.width
                LItem {
                    icon: Audio.micMuted ? "mic_off" : "mic"
                    on: b.ears.length > 0
                    title: b.ears.length ? Tr.t("Micrófono en uso") : Tr.t("Micrófono libre")
                    sub: b.ears.join(", ")
                    Btn { visible: !!Audio.mic; implicitHeight: 34; pad: 14; kind: Audio.micMuted || !b.ears.length ? "outline" : "filled"; text: Audio.micMuted ? Tr.t("Quitar silencio") : Tr.t("Silenciar"); onClicked: Audio.flip(Audio.mic) }
                }
                LItem { icon: b.cams.length ? "videocam" : "videocam_off"; on: b.cams.length > 0; title: b.cams.length ? Tr.t("Cámara en uso") : Tr.t("Cámara libre"); sub: b.cams.join(", ") }
                LItem { icon: b.cast ? "screen_share" : "stop_screen_share"; on: b.cast; title: b.cast ? Tr.t("Compartiendo la pantalla") : Tr.t("Pantalla sin compartir") }
                LItem {
                    visible: Extra.recSince > 0
                    icon: "screen_record"; on: true
                    title: Tr.t("Grabando la pantalla"); sub: Extra.recText
                    Btn { implicitHeight: 34; pad: 14; kind: "danger"; text: Tr.t("Parar"); onClicked: Env.run("rec") }
                }
            }
        }
    }
}
