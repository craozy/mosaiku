import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.ui
import qs.services

// las notificaciones emergentes, en la pantalla con el foco. La ventana solo existe mientras hay alguna,
// recibe el ratón solo en las tarjetas y el teclado solo al escribir una respuesta
Scope {
    id: s
    readonly property bool top_: Notifs.place[0] !== "b"
    readonly property string side: Notifs.place[1]
    property var shown: []              // ids a la vista: las vivas y las que están saliendo
    property string screen: ""
    property bool alive: false

    function sync() {
        const live = Notifs.pops;
        if (!shown.length && live.length) screen = Hypr.screen;
        shown = [...live, ...shown.filter(i => !live.includes(i))];
        if (shown.length) alive = true;
    }
    function drop(id) { shown = shown.filter(i => i !== id); if (!shown.length) end.restart(); }
    Connections {
        target: Notifs
        function onPopsChanged() { s.sync(); }
    }
    // al abrir el centro, lo que esté fuera pasa a verse allí
    Connections { target: Ui; function onOpenChanged() { if (Ui.open === "notifs") for (const id of Notifs.pops) Notifs.hide(id); } }
    Timer { id: end; interval: 60; onTriggered: if (!s.shown.length) s.alive = false }

    LazyLoader {
        active: s.alive
        PanelWindow {
            id: w
            readonly property real wide: Math.min(380, (screen?.width ?? 1920) - 28)
            readonly property real edge: Notifs.notch ? 6 + Ui.notchDrop : 14
            property var slots: []
            property bool hold: false
            property bool typing: false
            screen: Quickshell.screens.find(x => x.name === s.screen) ?? Quickshell.screens[0]
            color: "transparent"
            anchors { top: true; bottom: true; left: s.side === "l"; right: s.side === "r" }
            implicitWidth: wide + (s.side === "c" ? 60 : 44)
            exclusionMode: ExclusionMode.Normal     // sin esto apartaría las ventanas
            WlrLayershell.namespace: "mosaiku-pops"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: typing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region {
                Region { item: w.slots[0] ?? null }
                Region { item: w.slots[1] ?? null }
                Region { item: w.slots[2] ?? null }
                Region { item: w.slots[3] ?? null }
            }
            onHeightChanged: Qt.callLater(w.place)
            onEdgeChanged: Qt.callLater(w.place)

            // la más nueva, pegada al borde. La que no cabe espera a que haya sitio
            function place() {
                const got = [];
                let y = edge;
                for (let i = 0; i < rep.count; i++) {
                    const it = rep.itemAt(i);
                    if (!it || it.leaving) continue;
                    it.fits = !got.length || y + it.height <= height - 8;
                    it.want = s.top_ ? y : height - y - it.height;
                    y += it.height + 8;
                    if (it.fits) got.push(it);
                    it.set = true;
                }
                slots = got;
                look();
            }
            function look() {
                let h = false, t = false;
                for (let i = 0; i < rep.count; i++) { const it = rep.itemAt(i); if (it && !it.leaving) { h = h || it.hot; t = t || it.typing; } }
                hold = h;
                typing = t;
            }

            Repeater {
                id: rep
                model: ScriptModel { values: s.shown }
                onCountChanged: Qt.callLater(w.place)
                Item {
                    id: slot
                    required property int modelData
                    required property int index
                    property var last: null
                    readonly property var e: Notifs.get(modelData) ?? last
                    readonly property bool leaving: !Notifs.pops.includes(modelData)
                    readonly property bool hot: card.hot
                    readonly property bool typing: card.writing
                    readonly property real span: e.urgent || e.life === 0 ? 0 : e.life > 0 ? e.life : Cfg.d.notifs.timeout * 1000
                    property real rest: 1
                    property bool fits: true
                    property bool set: false
                    property real want: 0
                    property real off: 1        // 1 = fuera, 0 = en su sitio
                    width: w.wide
                    height: card.implicitHeight
                    x: s.side === "l" ? 14 : s.side === "r" ? w.width - width - 14 : (w.width - width) / 2
                    y: want
                    visible: set
                    opacity: fits ? 1 : 0
                    Behavior on opacity { AFade {} }
                    Behavior on y { enabled: slot.set && slot.off < 1; AMed {} }
                    onEChanged: { last = e; rest = 1; }
                    onHeightChanged: Qt.callLater(w.place)
                    onIndexChanged: Qt.callLater(w.place)
                    onHotChanged: w.look()
                    onTypingChanged: w.look()
                    Component.onCompleted: { enter.start(); Qt.callLater(w.place); }
                    onLeavingChanged: {
                        Qt.callLater(w.place);
                        if (!leaving) { leave.stop(); enter.restart(); }
                        else if (card.away) Qt.callLater(s.drop, modelData);
                        else { enter.stop(); leave.start(); }
                    }
                    AMed { id: enter; target: slot; property: "off"; to: 0 }
                    NumberAnimation { id: leave; target: slot; property: "off"; to: 1; duration: Mo.off ? 0 : 200; easing.type: Easing.InQuad; onFinished: s.drop(slot.modelData) }
                    // el tiempo no corre con el ratón encima de cualquiera de ellas
                    FrameAnimation {
                        running: slot.span > 0 && slot.fits && !slot.leaving && !card.away && !w.hold
                        onTriggered: { slot.rest -= Math.min(0.25, frameTime) * 1000 / slot.span; if (slot.rest <= 0) Notifs.hide(slot.modelData); }
                    }
                    NotifCard {
                        id: card
                        pop: true
                        width: parent.width
                        e: slot.e
                        life: slot.span > 0 ? slot.rest : -1
                        exit: s.side === "l" ? -1 : 1
                        transform: Translate {
                            x: s.side === "l" ? -slot.off * (slot.width + 24) : s.side === "r" ? slot.off * (slot.width + 24) : 0
                            y: s.side !== "c" ? 0 : (s.top_ ? -1 : 1) * slot.off * (slot.height + 24)
                        }
                        onFlown: Notifs.hide(slot.modelData)
                    }
                }
            }
        }
    }
}
