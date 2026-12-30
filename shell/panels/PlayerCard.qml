import QtQuick
import qs.core
import qs.ui
import qs.services

// tarjeta de música: carátula, onda que se pulsa y botones
Rectangle {
    id: c
    property bool flat: false
    implicitHeight: 124
    radius: Mat.on ? 18 : 24
    color: flat || Mat.on ? Col.high : Col.pc
    Dent {}
    readonly property color ink: flat || Mat.on ? Col.on : Col.inkPc
    Component.onCompleted: Media.watchers++
    Component.onDestruction: Media.watchers--
    ShapeImage { id: art; x: 14; anchors.verticalCenter: parent.verticalCenter; width: 92; height: 92; source: Media.art; shape: Media.playing ? "c12" : "square" }
    Column {
        anchors { left: art.right; leftMargin: 14; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
        spacing: 3
        Tx { width: parent.width; text: Media.title || Tr.t("No suena nada"); size: 16; w: 700; color: c.ink }
        Tx { width: parent.width; text: Media.artist; size: 13; color: c.ink; opacity: 0.8 }
        Wave { width: parent.width; value: Media.part; live: Media.playing && !Game.rest; canSeek: Media.p?.canSeek ?? false; onSeek: v => Media.seek(v) }
        Row {
            spacing: 6
            IcBtn { size: 36; icon: "skip_previous"; ink: c.ink; tip: Tr.t("Anterior"); onClicked: Media.prev() }
            IcBtn { size: 36; width: 56; on: true; icon: Media.playing ? "pause" : "play_arrow"; tip: Tr.t("Pausar o seguir"); onClicked: Media.toggle() }
            IcBtn { size: 36; icon: "skip_next"; ink: c.ink; tip: Tr.t("Siguiente"); onClicked: Media.next() }
        }
    }
}
