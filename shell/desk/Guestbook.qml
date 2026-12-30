import QtQuick
import QtQuick.Shapes
import qs.core
import qs.ui

// una hoja para garabatear con el ratón; los trazos se guardan de 0 a 1 para que aguanten otro tamaño
Rectangle {
    id: b
    required property var card
    property var lines: Store.d[card.key] ?? []
    property var pen: []
    readonly property color pencil: Mat.on ? Col.pi : Col.inkTc
    width: card.inner
    implicitHeight: 150
    radius: Mat.on ? 16 : 20
    color: Mat.on ? Col.high : Col.tc
    Dent {}
    clip: true
    function flat(s) { const o = []; for (let i = 0; i < s.length; i += 2) o.push(Qt.point(s[i] * width, s[i + 1] * height)); return o; }
    Tx { anchors.centerIn: parent; visible: !b.lines.length && !b.pen.length; text: Tr.t("Dibuja o firma aquí"); color: b.pencil; opacity: 0.7 }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: b.pencil; strokeWidth: 4; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            PathMultiline { paths: [...b.lines, b.pen].filter(s => s.length > 3).map(s => b.flat(s)) }
        }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.CrossCursor
        preventStealing: true
        function put(m) {
            const p = [Math.max(0, Math.min(1, m.x / width)), Math.max(0, Math.min(1, m.y / height))].map(v => Math.round(v * 1000) / 1000), s = b.pen, n = s.length;
            if (!n || Math.hypot((p[0] - s[n - 2]) * width, (p[1] - s[n - 1]) * height) > 2) b.pen = [...s, ...p];
        }
        onPressed: m => { b.pen = []; put(m); }
        onPositionChanged: m => { if (pressed) put(m); }
        onReleased: {
            const s = b.pen.length > 2 ? b.pen : [...b.pen, b.pen[0] + 0.002, b.pen[1]];
            b.pen = [];
            Store.put(b.card.key, [...b.lines, s].slice(-120));
        }
        onCanceled: b.pen = []
    }
    Row {
        anchors { right: parent.right; top: parent.top; margins: 6 }
        visible: b.lines.length > 0 && (ma.containsMouse || un.hovered || cl.hovered)
        IcBtn { id: un; size: 34; icon: "undo"; ink: b.pencil; tip: Tr.t("Deshacer"); onClicked: Store.put(b.card.key, b.lines.slice(0, -1)) }
        IcBtn { id: cl; size: 34; icon: "delete"; ink: b.pencil; tip: Tr.t("Borrar todo"); onClicked: Store.put(b.card.key, []) }
    }
}
