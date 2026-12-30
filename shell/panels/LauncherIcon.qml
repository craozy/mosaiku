import QtQuick
import QtQuick.Effects
import qs.core
import qs.ui
import qs.services

// icono de una app según launcher.icons: tint (a juego con la paleta; en brutal, en blanco y negro), original o letters
Item {
    id: i
    required property var app
    property real size: 34
    property color ink: Col.pi
    readonly property string mode: Cfg.d.launcher.icons
    readonly property string source: mode === "letters" ? "" : Apps.icon(app)
    readonly property bool has: img.status === Image.Ready
    readonly property int seed: { let h = 0; for (const c of app.name) h = (h * 31 + c.charCodeAt(0)) % 997; return h; }
    implicitWidth: size; implicitHeight: size
    Image {
        id: img
        anchors.fill: parent
        source: i.source
        sourceSize: Qt.size(Math.ceil(i.size * 2), Math.ceil(i.size * 2))
        asynchronous: true
        visible: i.mode !== "tint"
        layer.enabled: i.mode === "tint"
    }
    MultiEffect { anchors.fill: parent; visible: i.has && i.mode === "tint"; source: img; brightness: Mat.raw ? 0.1 : i.ink.hslLightness < 0.5 ? 0 : 0.2; colorization: 1; colorizationColor: Mat.raw ? Mat.paper : i.ink }
    MShape { anchors.fill: parent; visible: i.source === "" || img.status === Image.Error; shape: Sh.order[i.seed % Sh.order.length]; color: [Col.pc, Col.sc, Col.tc][i.seed % 3] }
    Tx { anchors.centerIn: parent; visible: i.source === "" || img.status === Image.Error; text: Array.from(i.app.name)[0].toUpperCase(); size: i.size * 0.48; w: 700; color: [Col.inkPc, Col.inkSc, Col.inkTc][i.seed % 3] }
}
