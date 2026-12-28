import QtQuick
import qs.core
import qs.ui

// el cuerpo de una ventana de la barra: título, X y una columna que se desplaza si no cabe.
// Las flechas arriba y abajo recorren lo que se puede pulsar
Flickable {
    id: b
    property string title
    property real wide: 348
    property alias tools: extra.data    // botones junto a la X
    property alias gap: col.spacing
    default property alias kids: col.data
    // cuatro puntos de aire por lado: el aro del foco no se corta
    implicitWidth: wide + 8
    implicitHeight: col.implicitHeight + 8
    contentHeight: implicitHeight
    clip: contentHeight > height + 1
    boundsBehavior: Flickable.StopAtBounds
    acceptedButtons: Qt.NoButton
    property Item start: b              // qué recibe el teclado al abrirse
    Component.onCompleted: start.forceActiveFocus()

    function step(fwd) { const n = (Window.activeFocusItem ?? b).nextItemInFocusChain(fwd); if (n) n.forceActiveFocus(Qt.TabFocusReason); }
    Keys.onDownPressed: step(true)
    Keys.onUpPressed: step(false)
    // lo enfocado con el teclado, siempre a la vista
    readonly property Item seen: Window.activeFocusItem
    onSeenChanged: {
        let up = seen;
        while (up && up !== col) up = up.parent;
        if (!up || seen === col || contentHeight <= height) return;
        const t = seen.mapToItem(contentItem, 0, 0).y;
        if (t < contentY) contentY = Math.max(0, t - 8);
        else if (t + seen.height > contentY + height) contentY = Math.min(contentHeight - height, t + seen.height - height + 8);
    }

    Column {
        id: col
        x: 4; y: 4
        width: b.width - 8
        spacing: 14
        Item {
            visible: b.title !== ""
            width: parent.width
            height: 40
            Tx { anchors { left: parent.left; leftMargin: 4; right: extra.left; rightMargin: 8; verticalCenter: parent.verticalCenter } text: b.title; size: 26; w: 700; font.letterSpacing: -0.26 }
            Row { id: extra; anchors.right: shut.left; anchors.verticalCenter: parent.verticalCenter; spacing: 4 }
            IcBtn { id: shut; anchors.right: parent.right; icon: "close"; tip: Tr.t("Cerrar"); onClicked: Ui.close() }
        }
    }
}
