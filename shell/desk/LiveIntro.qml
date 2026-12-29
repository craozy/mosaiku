import QtQuick
import QtMultimedia
import qs.core
import qs.services

// la entrada de un fondo: se ve una vez y acaba en la imagen quieta, que ya espera debajo. En un archivo aparte, como LiveVideo.qml
Item {
    id: v
    property bool shown: false          // ya hay un fotograma que enseñar
    property bool over: false
    signal done()
    opacity: shown && !over ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: v.over ? 450 : 200 } }
    onOpacityChanged: if (over && opacity === 0) done()
    function end() { if (over) return; over = true; if (opacity === 0) done(); }
    MediaPlayer {
        id: player
        source: Walls.url(Wall.intro)
        videoOutput: out
        readonly property bool go: !Wall.held
        onGoChanged: if (go) play()
        Component.onCompleted: go ? play() : pause()
        onMediaStatusChanged: if (mediaStatus === MediaPlayer.EndOfMedia || mediaStatus === MediaPlayer.InvalidMedia) v.end()
        onErrorOccurred: v.end()
    }
    // el primer fotograma de verdad: sin esperarlo se vería un negro
    Connections { target: out.videoSink; function onVideoFrameChanged() { v.shown = true; } }
    VideoOutput { id: out; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectCrop; endOfStreamPolicy: VideoOutput.KeepLastFrame }
    // con un juego o un vídeo a pantalla completa nadie lo ve
    Connections { target: Game; function onRestChanged() { if (Game.rest) v.end(); } }
}
