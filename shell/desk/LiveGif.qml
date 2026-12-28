import QtQuick
import qs.services

AnimatedImage {
    readonly property bool shown: status === Image.Ready
    source: Walls.url(Wall.source)
    fillMode: Image.PreserveAspectCrop
    cache: false
    paused: Game.rest
}
