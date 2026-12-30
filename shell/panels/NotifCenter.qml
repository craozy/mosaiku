import QtQuick
import Quickshell
import qs.core
import qs.ui
import qs.services

// el centro de notificaciones, en el lado de la barra donde esté su botón
Layer {
    name: "notifs"
    readonly property string side: ["l", "c"].find(z => (Cfg.d.bar.layout[z] ?? []).some(g => g.includes("notifs"))) ?? "r"
    place: (Cfg.d.bar.pos === "bottom" ? "b" : "t") + side
    color: Col.mid
    content: Component {
        Item {
            id: b
            readonly property bool some: Notifs.count > 0
            property bool wiping: false
            implicitWidth: 388
            implicitHeight: list.y + (some ? list.contentHeight + 14 + hint.implicitHeight : calm.height)
            Component.onCompleted: forceActiveFocus()
            Keys.onDownPressed: list.go(0)

            // una detrás de otra, y al final se borran todas a la vez
            function wipe() {
                if (Mo.off) { Notifs.clear(); return; }
                wiping = true;
                const seen = [];
                for (let i = 0; i < list.count; i++) { const it = list.itemAtIndex(i); if (it && it.y + it.height > list.contentY && it.y < list.contentY + list.height) seen.push(it); }
                seen.forEach((it, i) => it.wipe(i * 60));
                done.interval = seen.length * 60 + 220;
                done.restart();
            }
            Timer { id: done; onTriggered: { b.wiping = false; Notifs.clear(); } }

            Tx { x: 4; height: 40; text: Tr.t("Notificaciones"); size: 26; w: 700; font.letterSpacing: -0.26 }
            IcBtn { anchors.right: parent.right; icon: "close"; tip: Tr.t("Cerrar"); onClicked: Ui.close() }
            Item {
                id: bar
                y: 54
                width: parent.width; height: 40
                Sw { id: dnd; x: 4; anchors.verticalCenter: parent.verticalCenter; on: Notifs.dnd; tip: Tr.t("No molestar"); onToggled: Cfg.set("notifs.dnd", !Notifs.dnd) }
                Tx { anchors { left: dnd.right; leftMargin: 10; verticalCenter: parent.verticalCenter } text: Tr.t("No molestar"); TapHandler { onTapped: dnd.toggled() } }
                Btn { visible: b.some; anchors.right: parent.right; kind: "text"; text: Tr.t("Borrar todas"); enabled: !b.wiping; onClicked: b.wipe() }
            }
            ListView {
                id: list
                y: 108
                width: parent.width
                height: Math.max(0, Math.min(contentHeight, b.height - y - 14 - hint.implicitHeight))
                visible: b.some
                spacing: 3
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                acceptedButtons: Qt.NoButton
                cacheBuffer: 600
                // arriba hasta que alguien la mueva: las imágenes llegan después y empujan
                property bool still: true
                onMovementStarted: still = false
                onMovementEnded: still = atYBeginning
                onContentHeightChanged: if (still) positionViewAtBeginning()
                model: ScriptModel { values: Notifs.list.map(e => e.id) }
                removeDisplaced: Transition { AMed { property: "y" } }
                addDisplaced: Transition { AMed { property: "y" } }
                add: Transition { AFade { property: "opacity"; from: 0; to: 1 } }
                function go(i) {
                    if (i < 0) { dnd.forceActiveFocus(Qt.TabFocusReason); return; }
                    if (i >= count) return;
                    still = i === 0;
                    positionViewAtIndex(i, ListView.Contain);
                    itemAtIndex(i)?.grab();
                }
                delegate: Item {
                    id: row
                    required property int modelData
                    required property int index
                    property var last: null
                    readonly property var e: Notifs.get(modelData) ?? last
                    property bool folding: false
                    onEChanged: last = e
                    width: list.width
                    height: card.implicitHeight
                    function grab() { card.forceActiveFocus(Qt.TabFocusReason); }
                    function wipe(ms) { late.interval = Math.max(1, ms); late.start(); }
                    Timer { id: late; onTriggered: card.fly(1) }
                    // ya fuera, las demás ocupan su sitio
                    NumberAnimation { id: fold; target: row; property: "height"; from: row.height; to: 0; duration: Mo.off ? 0 : 220; easing.type: Easing.OutCubic; onFinished: Notifs.close(row.modelData) }
                    NotifCard {
                        id: card
                        width: parent.width
                        e: row.e
                        first: row.index === 0
                        last: row.index === list.count - 1
                        onFlown: {
                            if (b.wiping) return;
                            if (activeFocus) list.go(row.index + 1 < list.count ? row.index + 1 : row.index - 1);
                            fold.start();
                        }
                        Keys.onDownPressed: list.go(row.index + 1)
                        Keys.onUpPressed: list.go(row.index - 1)
                    }
                }
            }
            Tx { id: hint; visible: b.some; width: parent.width; anchors.bottom: parent.bottom; horizontalAlignment: Text.AlignHCenter; size: 13; color: Col.soft; text: Tr.t("Desliza un aviso a un lado para cerrarlo") }
            Column {
                id: calm
                visible: !b.some
                y: 108
                width: parent.width
                topPadding: 14; bottomPadding: 26
                spacing: 12
                MShape { anchors.horizontalCenter: parent.horizontalCenter; width: 110; height: 110; shape: "sun"; color: Mat.on ? Col.p : Col.pc; thick: 6; Ic { anchors.centerIn: parent; name: Notifs.dnd ? "notifications_off" : "notifications"; size: 44; color: Mat.raw ? Col.inkP : Col.inkPc } }
                Tx { width: parent.width; horizontalAlignment: Text.AlignHCenter; size: 19; w: 700; text: Tr.t("Todo al día") }
            }
        }
    }
}
