import QtQuick
import qs.services

AnimatedImage {
    property bool unseen: false
    readonly property bool shown: status === Image.Ready
    source: Walls.url(Wall.source)
    fillMode: Image.PreserveAspectCrop
    cache: false
    paused: Game.rest || unseen
}
