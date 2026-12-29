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
    // su vídeo de entrada: al empezar la sesión y al elegir otro fondo, no al cambiar solo los colores
    property bool intro: false
    property string last: ""
    function canIntro(when) { return Wall.intro !== "" && !Mo.off && !Game.rest && (Cfg.d.wall_intro === "all" || Cfg.d.wall_intro === when); }
    readonly property string want: Wall.url
    onWantChanged: load()
    Component.onCompleted: { last = Wall.source; intro = Env.fresh && canIntro("start"); load(); }

    function load() {
        if (mosaic.running || fade.running || film.next) swap();
        if (!want || want === String(now.source)) return;
        if (now.status !== Image.Ready) now.source = want; else next.source = want;
    }
    function ready() {
        Snd.play("fondo");
        const other = Wall.source !== last;
        last = Wall.source;
        intro = false;
        if (other && canIntro("pick")) { film.next = true; intro = true; return; }
        if (calm) return swap();
        if (Cfg.d.wall_fx === "fade") return fade.start();
        const x = Ui.at.x - modelData.x, y = Ui.at.y - modelData.y, here = (x || y) && x >= 0 && y >= 0 && x <= width && y <= height;
        mosaic.origin = here ? Qt.point(x, y) : Qt.point(width / 2, height / 2);
        mosaic.start();
    }
    function swap() {
        mosaic.stop();
        fade.stop();
        film.next = false;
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
        active: (Wall.moving || Wall.alive && !w.intro) && !Mo.off && !mosaic.visible && !fade.running
        source: active ? (Wall.alive ? "LiveMade.qml" : /gif$/i.test(Wall.source) ? "LiveGif.qml" : "LiveVideo.qml") : ""
        onLoaded: { if (Wall.alive) item.loop = true; item.unseen = Qt.binding(() => Hypr.buried(w.modelData.name)); }
        opacity: item?.shown ? 1 : 0
        Behavior on opacity { AFade {} }
        layer.enabled: Cfg.d.tone === "duo" && status === Loader.Ready
        layer.effect: MultiEffect { colorization: 1; colorizationColor: Qt.hsla(Math.max(0, Col.p.hslHue), Col.p.hslSaturation * 0.35, 0.72, 1) }
    }

    // la entrada tapa los dos: en cuanto se ve, la imagen nueva pasa a estar debajo y es lo que queda al acabar
    Loader {
        id: film
        property bool next: false
        anchors.fill: parent
        z: 2
        active: w.intro
        source: active ? (Wall.made ? "LiveMade.qml" : "LiveIntro.qml") : ""
        layer.enabled: Cfg.d.tone === "duo" && status === Loader.Ready
        layer.effect: MultiEffect { colorization: 1; colorizationColor: Qt.hsla(Math.max(0, Col.p.hslHue), Col.p.hslSaturation * 0.35, 0.72, 1) }
        onStatusChanged: if (status === Loader.Error) { if (next) w.swap(); w.intro = false; }       // sin qt6-multimedia
        Connections {
            target: film.item
            function onOpacityChanged() { if (film.next && film.item.opacity === 1) w.swap(); }
            function onDone() { if (film.next) w.swap(); w.intro = false; }
        }
    }
    MouseArea {
        anchors.fill: parent
        z: 3
        acceptedButtons: Qt.RightButton
        onClicked: m => { Ui.at = Qt.point(w.modelData.x + m.x, w.modelData.y + m.y); Ui.toggle("deskmenu", w.modelData.name); }
    }
}
