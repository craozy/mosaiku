import QtQuick
import qs.core
import qs.ui
import qs.services

// lo que suena, con su letra
Layer {
    name: "media"
    place: "at"
    color: Col.mid
    pad: 12
    content: Component {
        PopBody {
            id: b
            title: Tr.t("Sonando")
            readonly property real art: Math.max(120, Math.min(200, (Window.window?.height ?? 1000) - 520))
            Component.onCompleted: { Media.watchers++; Media.readers++; }
            // uno en pausa elegido a mano no se queda para siempre
            Component.onDestruction: { Media.watchers--; Media.readers--; if (Media.pick && !Media.pick.isPlaying) Media.pick = null; }

            Item {
                width: parent.width; height: b.art
                ShapeImage {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: b.art; height: b.art
                    source: Media.art
                    icon: Media.there ? "music_note" : "music_off"
                    shape: Media.playing ? "c12" : "c4"
                    NumberAnimation on turn { running: Media.playing && !Game.rest; from: 0; to: 360; duration: 24000; loops: Animation.Infinite }
                }
            }
            Column {
                width: parent.width
                Tx { width: parent.width; horizontalAlignment: Text.AlignHCenter; size: 17; w: 700; text: Media.title || Tr.t("No suena nada") }
                Tx { width: parent.width; horizontalAlignment: Text.AlignHCenter; visible: text !== ""; color: Col.soft; text: Media.artist }
            }
            Column {
                visible: Media.there && Media.length > 0
                width: parent.width
                Wave { width: parent.width; value: Media.part; live: Media.playing && !Game.rest; canSeek: Media.p?.canSeek ?? false; onSeek: v => Media.seek(v) }
                Item {
                    width: parent.width; height: 20
                    Tx { size: 13; color: Col.soft; font.features: ({ "tnum": 1 }); text: Media.clock(Media.pos) }
                    Tx { anchors.right: parent.right; size: 13; color: Col.soft; font.features: ({ "tnum": 1 }); text: Media.clock(Media.length) }
                }
            }
            Row {
                visible: Media.there
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8
                IcBtn { anchors.verticalCenter: parent.verticalCenter; tonal: true; icon: "skip_previous"; tip: Tr.t("Anterior"); enabled: Media.p?.canGoPrevious ?? false; onClicked: Media.prev() }
                Btn { width: 92; implicitHeight: 48; kind: "filled"; on: Media.playing; icon: Media.playing ? "pause" : "play_arrow"; Accessible.name: Tr.t("Pausar o seguir"); onClicked: Media.toggle() }
                IcBtn { anchors.verticalCenter: parent.verticalCenter; tonal: true; icon: "skip_next"; tip: Tr.t("Siguiente"); enabled: Media.p?.canGoNext ?? false; onClicked: Media.next() }
            }
            Column {
                visible: Media.there && Media.lines.length > 0
                width: parent.width
                component Verse: Tx { property int at: 0; readonly property bool here: at === 0; width: parent.width; wrapMode: Text.Wrap; maximumLineCount: here ? 3 : 2; w: 700; size: here ? 24 : 19; lineHeight: 1.1; color: here ? Col.pi : Col.on; opacity: here ? 1 : 0.4; text: Media.lines[Media.line + at]?.[1] || (here ? "♪" : "") }
                Verse { at: -1; height: Math.max(25, implicitHeight) }
                Verse { height: Math.max(32, implicitHeight) }
                Verse { at: 1; height: Math.max(25, implicitHeight) }
            }
            Tx { visible: Media.there && Media.lines.length === 0; width: parent.width; horizontalAlignment: Text.AlignHCenter; size: 13; color: Col.soft; text: Media.asking ? Tr.t("Buscando la letra…") : Tr.t("Sin letra para esta canción") }
            Flow {
                visible: Media.all.length > 1
                width: parent.width
                spacing: 6
                Repeater {
                    model: Media.all
                    Chip { required property var modelData; icon: modelData.isPlaying ? "graphic_eq" : "pause"; text: modelData.identity || modelData.desktopEntry || Tr.t("Reproductor"); on: Media.p === modelData; onClicked: Media.pick = modelData }
                }
            }
        }
    }
}
