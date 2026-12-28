import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.ui
import qs.services

// la barra de una pantalla, en sus cuatro formas: groups, zones, whole y notch
PanelWindow {
    id: w
    required property var modelData
    readonly property var b: Cfg.d.bar
    readonly property string name: modelData.name
    readonly property bool top_: b.pos !== "bottom"
    readonly property string shape: b.shape
    readonly property bool notch: shape === "notch"
    readonly property real gap: Cfg.d.gap
    readonly property real k: Ui.barK
    // la esquina exterior es concéntrica con la de las ventanas; con ventanas rectas, el notch también es recto
    readonly property bool curvy: Cfg.d.round > 0
    readonly property real er: curvy ? (Cfg.d.round + gap) / k : 0
    readonly property real ir: curvy ? Math.max(12, Math.min(24, Cfg.d.round)) : 0
    readonly property real fr: curvy ? 22 : 0
    screen: modelData
    color: "transparent"
    anchors { left: true; right: true; top: top_; bottom: !top_ }
    WlrLayershell.namespace: "mosaiku-bar"
    WlrLayershell.layer: WlrLayer.Top
    exclusiveZone: Ui.barZone
    implicitHeight: notch ? Math.ceil(340 * k) : Ui.barZone
    // solo recibe el ratón lo que se ve
    mask: Region {
        Seen { of: w.notch ? left : line }
        Seen { of: right; on: w.notch }
        Seen { of: mid; on: w.notch }
    }
    // Region.item no cuenta la escala: el sitio de cada pieza, ya encogido
    component Seen: Region {
        property Item of
        property bool on: true
        x: of && on ? Math.floor((of === line ? line.x : line.x + of.x) * w.k) : 0
        y: of && on ? Math.floor((of === line ? line.y : line.y + of.y) * w.k) : 0
        width: of && on ? Math.ceil(of.width * w.k) + 1 : 0
        height: of && on ? Math.ceil(of.height * w.k) + 1 : 0
    }

    Component.onCompleted: Ui.barBorn(name)
    readonly property var lay: {
        const l = b.layout, ok = g => (Array.isArray(g) ? g : []).filter(x => Array.isArray(x) && x.length);
        return { l: ok(l.l), c: ok(l.c), r: ok(l.r) };
    }
    // si no cabe todo, se compacta por pasos en vez de pisarse
    property int tight: 0
    readonly property real spare: width / k - (notch ? 100 : 44) - zl.want - zr.want - Math.max(notch ? 120 : 0, zc.want) - rec.width
    // aparece o se va algo: se vuelve a probar holgado
    readonly property string mix: [Media.there, Batt.there, Tray.items.length, Audio.listeners.length, Extra.updates.length > 0, Extra.recSince > 0].join()
    onMixChanged: { tight = 0; fit.restart(); }
    onSpareChanged: fit.restart()
    onWidthChanged: { tight = 0; fit.restart(); }
    onLayChanged: { tight = 0; fit.restart(); }
    Connections { target: Cfg; function onDChanged() { w.tight = 0; fit.restart(); } }
    Timer { id: fit; interval: 30; onTriggered: if (w.spare < 0 && w.tight < 7) { w.tight++; restart(); } }

    component Rec: Rectangle {
        visible: Extra.recSince > 0
        width: Extra.recSince > 0 ? rr.implicitWidth + 28 : 0
        height: 40; radius: 13; color: Col.ec
        anchors.verticalCenter: parent?.verticalCenter
        Row { id: rr; anchors.centerIn: parent; spacing: 7; Ic { id: ri; name: "stop_circle"; size: 20; color: Col.inkEc; SequentialAnimation on opacity { running: Extra.recSince > 0 && !Mo.off; loops: Animation.Infinite; NumberAnimation { to: 0.4; duration: 700 } NumberAnimation { to: 1; duration: 700 } } } Tx { text: Extra.recText; size: 14; w: 700; color: Col.inkEc; font.features: ({ "tnum": 1 }); anchors.verticalCenter: parent.verticalCenter } }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Env.run("rec") }
    }

    // todo se dibuja a su tamaño de serie y se encoge o crece de una vez
    Item {
        id: root
        width: w.width / w.k
        height: w.height / w.k
        scale: w.k
        transformOrigin: Item.TopLeft
        Item {
            id: line
            x: w.notch ? 0 : 12
            width: parent.width - x * 2
            height: w.notch ? 50 : 48
            y: w.notch ? (w.top_ ? 0 : root.height - height) : w.top_ ? 10 : 0
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: e => { Ui.at = Qt.point(w.modelData.x + (line.x + e.position.x) * w.k, 0); Ui.toggle("barmenu", w.name); } }
            Rectangle { anchors.fill: parent; radius: 24; color: Col.mid; visible: w.shape === "whole" }

            // izquierda
            Rectangle {
                id: left
                visible: zl.width > 1
                height: parent.height
                width: zl.width + (w.notch ? 12 : 0)
                color: w.notch || w.shape === "zones" ? Col.mid : "transparent"
                radius: w.notch ? 0 : 24
                bottomRightRadius: w.notch && w.top_ ? w.ir : radius
                topRightRadius: w.notch && !w.top_ ? w.ir : radius
                Zone { id: zl; x: w.notch ? 4 : 0; y: w.notch ? 1 : 0; groups: w.lay.l; screen: w.name; bare: w.shape !== "groups"; tight: w.tight }
                Fillet { visible: w.notch; r: w.fr; x: parent.width; y: w.top_ ? 0 : parent.height - r; corner: w.top_ ? 0 : 3 }
                Fillet { visible: w.notch; r: w.er; x: 0; y: w.top_ ? parent.height : -r; corner: w.top_ ? 0 : 3 }
            }
            // derecha
            Rectangle {
                id: right
                visible: zr.width > 1
                anchors.right: parent.right
                height: parent.height
                width: zr.width + (w.notch ? 12 : 0)
                color: left.color
                radius: left.radius
                bottomLeftRadius: w.notch && w.top_ ? w.ir : radius
                topLeftRadius: w.notch && !w.top_ ? w.ir : radius
                Zone { id: zr; anchors.right: parent.right; anchors.rightMargin: w.notch ? 4 : 0; y: w.notch ? 1 : 0; groups: w.lay.r; screen: w.name; bare: w.shape !== "groups"; tight: w.tight }
                Fillet { visible: w.notch; r: w.fr; x: -r; y: w.top_ ? 0 : parent.height - r; corner: w.top_ ? 1 : 2 }
                Fillet { visible: w.notch; r: w.er; x: parent.width - r; y: w.top_ ? parent.height : -r; corner: w.top_ ? 1 : 2 }
            }
            // centro; en el notch, se abre
            Rectangle {
                id: mid
                readonly property bool open: w.notch && (hov.hovered && w.b.hover && !Game.on || Ui.notchOpen) && Ui.open === "" && !Ui.edit
                readonly property real drop: open ? more.implicitHeight + 16 : 0
                onDropChanged: { if (drop) Ui.notchOn = w.name; if (Ui.notchOn === w.name) Ui.notchDrop = drop * w.k; }
                visible: zc.width > 1 || Extra.recSince > 0 || w.notch
                // centrado; si un lado es muy largo, se aparta lo justo
                readonly property real lo: left.visible ? left.width + (w.notch ? 44 : 8) : 0
                readonly property real hi: line.width - (right.visible ? right.width + (w.notch ? 44 : 8) : 0) - width
                x: Math.max(lo, Math.min(hi, (line.width - width) / 2))
                y: w.notch && !w.top_ ? parent.height - height : 0
                readonly property real base: Math.max(w.notch ? 120 : 0, zc.width + (rec.width > 0 ? rec.width + 6 : 0) + (w.notch ? 16 : 0))
                width: open ? Math.max(base, 392) : base
                height: open ? 50 + more.implicitHeight + 16 : parent.height
                color: left.color
                radius: w.notch ? 0 : 24
                readonly property real br: !w.curvy ? 0 : open ? 38 : 28
                bottomLeftRadius: w.notch ? (w.top_ ? br : 0) : radius; bottomRightRadius: bottomLeftRadius
                topLeftRadius: w.notch ? (w.top_ ? 0 : br) : radius; topRightRadius: topLeftRadius
                Behavior on width { enabled: w.notch; AMed {} }
                Behavior on height { enabled: w.notch; AMed {} }
                HoverHandler { id: hov }
                TapHandler { enabled: w.notch; onTapped: Ui.notchOpen = !Ui.notchOpen }
                Row {
                    id: cr
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: w.notch ? (w.top_ ? 1 : parent.height - 49) : 0
                    height: 48
                    spacing: rec.width > 0 ? 6 : 0
                    Zone { id: zc; groups: w.lay.c; screen: w.name; bare: w.shape !== "groups"; tight: w.tight }
                    Rec { id: rec }
                }
                Fillet { visible: w.notch; r: w.fr; x: -r; y: w.top_ ? 0 : parent.height - r; corner: w.top_ ? 1 : 2 }
                Fillet { visible: w.notch; r: w.fr; x: parent.width; y: w.top_ ? 0 : parent.height - r; corner: w.top_ ? 0 : 3 }
                Loader {
                    id: more
                    active: w.notch
                    width: 360
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: w.top_ ? 54 : 14
                    opacity: mid.open ? 1 : 0
                    visible: opacity > 0.01
                    Behavior on opacity { AFade {} }
                    sourceComponent: NotchMore {}
                }
            }
        }
    }
}
