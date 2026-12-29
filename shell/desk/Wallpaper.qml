import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.ui
import qs.services

// el fondo de una pantalla. Dos imágenes que se turnan: la nueva se monta pieza a pieza encima de la otra
PanelWindow {
    id: w
    required property var modelData
    screen: modelData
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "mosaiku-wall"
    WlrLayershell.layer: WlrLayer.Background
    color: Col.bg

    property int at: 0                          // cuál de las dos se ve
    readonly property Image now: at ? two : one
    readonly property Image next: at ? one : two
    readonly property bool calm: Mo.off || Game.rest || Cfg.d.wall_fx === "none"
    readonly property string want: Wall.url
    onWantChanged: load()
    Component.onCompleted: load()

    function load() {
        if (mosaic.running || fade.running) swap();
        if (!want || want === String(now.source)) return;
        if (now.status !== Image.Ready) now.source = want; else next.source = want;
    }
    function ready() {
        Snd.play("fondo");
        if (calm) return swap();
        if (Cfg.d.wall_fx === "fade") return fade.start();
        const x = Ui.at.x - modelData.x, y = Ui.at.y - modelData.y, here = (x || y) && x >= 0 && y >= 0 && x <= width && y <= height;
        mosaic.origin = here ? Qt.point(x, y) : Qt.point(width / 2, height / 2);
        mosaic.start();
    }
    function swap() {
        mosaic.stop();
        fade.stop();
        const old = now;
        at = 1 - at;
        old.source = "";
    }

    // sin imagen: el color del tema y tres figuras quietas
    Item {
        anchors.fill: parent
        visible: w.now.status !== Image.Ready
        MShape { shape: "c9"; width: parent.height * 0.9; height: width; x: -width * 0.25; y: parent.height * 0.42; color: Col.low }
        MShape { shape: "clover"; width: parent.height * 0.62; height: width; x: parent.width - width * 0.72; y: -height * 0.24; color: Col.low }
        MShape { shape: "sun"; width: parent.height * 0.3; height: width; x: parent.width * 0.62; y: parent.height * 0.58; color: Col.low }
    }
    component Pic: Image {
        readonly property bool mine: w.now === this
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(Math.ceil(w.modelData.width * w.devicePixelRatio), Math.ceil(w.modelData.height * w.devicePixelRatio))
        asynchronous: true
        cache: false
        retainWhileLoading: true
        z: mine ? 0 : 1
        visible: mine || fade.running
        layer.enabled: !mine && mosaic.visible
        onStatusChanged: if (mine && status === Image.Ready) Wall.shown = true; else if (!mine && status === Image.Ready) w.ready(); else if (!mine && status === Image.Error) source = ""
    }
    Pic { id: one }
    Pic { id: two }
    NumberAnimation { id: fade; target: w.next; property: "opacity"; from: 0; to: 1; duration: 450; easing.type: Easing.InOutQuad; onFinished: w.swap(); onStopped: { one.opacity = 1; two.opacity = 1; } }
    Mosaic { id: mosaic; anchors.fill: parent; z: 2; src: w.next; onDone: w.swap() }

    // el que se mueve va encima de su imagen quieta; descansa cuando nadie lo ve
    Loader {
        anchors.fill: parent
        z: 1
        active: Wall.moving && !Mo.off && !mosaic.visible && !fade.running
        source: active ? (/gif$/i.test(Wall.source) ? "LiveGif.qml" : "LiveVideo.qml") : ""
        opacity: item?.shown ? 1 : 0
        Behavior on opacity { AFade {} }
        layer.enabled: Cfg.d.tone === "duo" && status === Loader.Ready
        layer.effect: MultiEffect { colorization: 1; colorizationColor: Qt.hsla(Math.max(0, Col.p.hslHue), Col.p.hslSaturation * 0.35, 0.72, 1) }
    }

    MouseArea {
        anchors.fill: parent
        z: 3
        acceptedButtons: Qt.RightButton
        onClicked: m => { Ui.at = Qt.point(w.modelData.x + m.x, w.modelData.y + m.y); Ui.toggle("deskmenu", w.modelData.name); }
    }
}
