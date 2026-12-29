import QtQuick
import QtMultimedia
import qs.services

// en un archivo aparte: sin qt6-multimedia solo falta esto, y queda la imagen quieta
Item {
    id: v
    property bool shown: false
    property bool unseen: false
    MediaPlayer {
        id: player
        source: Walls.url(Wall.source)
        loops: MediaPlayer.Infinite
        videoOutput: out
        readonly property bool go: !Game.rest && !v.unseen
        onGoChanged: go ? play() : pause()
        Component.onCompleted: play()      // aunque esté tapado: hace falta su primer fotograma
        onPositionChanged: at => { if (at > 0) v.shown = true; }
        onErrorOccurred: v.shown = false
    }
    VideoOutput { id: out; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectCrop }
}
