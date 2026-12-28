import QtQuick
import qs.core

// una página: columna que se desplaza y que sigue al foco y al buscador
Flickable {
    id: f
    default property alias content: col.data
    readonly property bool tight: width < 560
    readonly property real inner: col.width
    contentWidth: width
    contentHeight: col.height + 40
    boundsBehavior: Flickable.StopAtBounds
    acceptedButtons: Qt.NoButton        // arrastrar con el ratón es para los controles
    clip: true
    Column { id: col; x: f.tight ? 14 : 24; y: 6; width: f.width - 2 * x; spacing: 12 }

    function show(item, all) {
        const y = item.mapToItem(col, 0, 0).y, h = item.height;
        if (!all && y + 6 >= contentY && y + h + 6 <= contentY + height) return;
        contentY = Math.max(0, Math.min(contentHeight - height, all || y < contentY ? y - 40 : y + h + 40 - height));
    }
    Behavior on contentY { enabled: go.running; AMed { id: go } }
    readonly property var held: Window.activeFocusItem
    onHeldChanged: {
        for (let i = held; i; i = i.parent) if (i === col) { if (held.height < height) show(held, false); return; }
    }
    function find(item, t) {
        if (item.isRow && item.title === t) return item;
        for (const c of item.children) { const r = find(c, t); if (r) return r; }
        return null;
    }
    // la fila puede tardar en existir (monitores): se busca un rato
    Timer {
        property int tries: 0
        interval: 80; repeat: true
        running: Act.seek !== ""
        onRunningChanged: tries = 0
        onTriggered: {
            const r = f.find(col, Act.seek);
            if (!r && ++tries < 20) return;
            Act.seek = "";
            if (r) { f.show(r, true); r.blink?.(); }
        }
    }

    Rectangle {
        parent: f
        visible: f.contentHeight > f.height + 1
        x: f.width - 8; width: 4; radius: 2
        y: f.height * f.visibleArea.yPosition + 2; height: Math.max(24, f.height * f.visibleArea.heightRatio - 4)
        color: Col.line
        opacity: f.moving || hov.hovered ? 0.8 : 0.3
        Behavior on opacity { AFade {} }
    }
    HoverHandler { id: hov }
}
