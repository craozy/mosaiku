import QtQuick
import qs.core
import qs.ui
import qs.services

// la entrada de un fondo hecho aquí, igual que LiveIntro.qml pero dibujada en el momento. Con `loop`, el que sigue moviéndose ya montado
Item {
    id: v
    property bool loop: false
    property bool shown: false
    property bool unseen: false         // tapado por las ventanas
    property bool over: false
    signal done()
    opacity: shown && !over ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: v.over ? 450 : 200 } }
    onOpacityChanged: if (over && opacity === 0) done()
    function end() { if (over) return; over = true; if (opacity === 0) done(); }
    clip: true
    Component.onCompleted: Qt.callLater(() => v.shown = true)
    // llena la pantalla recortando, como su imagen quieta: en otro monitor acaba justo en lo mismo
    Made {
        id: art
        readonly property real ratio: (recipe.w ?? 16) / (recipe.h ?? 9)
        anchors.centerIn: parent
        width: Math.max(parent.width, parent.height * ratio); height: width / ratio
        recipe: Wall.recipe
        t: v.loop ? end : 0
        NumberAnimation on t { running: !v.loop && !Wall.held; from: 0; to: art.end; duration: art.end * 1000; onFinished: v.end() }
    }
    // despacio y a 30 por segundo: de fondo no se nota y gasta mucho menos
    Beat { running: v.loop && !Game.rest && !v.unseen; onBeat: art.drift += Tick.step }
    Connections { target: Game; function onRestChanged() { if (Game.rest && !v.loop) v.end(); } }
}
