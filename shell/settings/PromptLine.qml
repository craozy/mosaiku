import QtQuick
import QtQuick.Shapes
import qs.core

// un prompt de zsh dibujado como en la terminal (config/zsh/mosaiku.zsh): kind = ruta | minimo | lineas | bloques | capsulas
Column {
    id: p
    property string kind: "ruta"
    property var pal: []                // los 16 colores de la terminal
    property color fg: Col.on
    property string family: "monospace"
    property real px: 13
    property string cmd: ""             // lo escrito detrás
    property bool ok: true              // cómo acabó la orden anterior
    property Component tail: null       // lo que va al final (el cursor)
    readonly property real h: Math.round(px * 1.4)
    function c(i) { return pal[i] ?? fg; }
    readonly property color ink: Col.light ? c(15) : c(0)
    readonly property color mark: ok ? c(2) : c(1)

    component T: Text { font.family: p.family; font.pixelSize: p.px; color: p.fg; height: p.h; verticalAlignment: Text.AlignVCenter; textFormat: Text.PlainText }
    component Tail: Row { T { text: p.cmd } Loader { sourceComponent: p.tail; height: p.h } }
    component Block: Rectangle { id: b; property string text; property real side: p.px * 0.6; height: p.h; width: bt.width + side * 2; T { id: bt; x: b.side; text: b.text; color: p.ink } }
    // la punta que une dos bloques: del color del que acaba sobre el del que empieza
    component Tip: Rectangle {
        id: t
        property color of
        width: p.h * 0.5; height: p.h
        Shape { anchors.fill: parent; preferredRendererType: Shape.CurveRenderer; ShapePath { strokeWidth: -1; fillColor: t.of; startX: 0; startY: 0; PathLine { x: t.width; y: t.height / 2 } PathLine { x: 0; y: t.height } } }
    }

    Row {
        visible: p.kind === "ruta" || p.kind === "lineas"
        T { visible: p.kind === "lineas"; text: "╭─ "; color: p.c(8) }
        T { text: "~"; color: p.c(12); font.bold: true }
        T { text: "/"; color: p.c(4) }
        T { text: "Pr"; color: p.c(8) }
        T { text: "/"; color: p.c(4) }
        T { text: "mosaiku"; color: p.c(12); font.bold: true }
        T { text: " on " }
        T { text: "main"; color: p.c(2) }
        T { text: " !2"; color: p.c(3) }
        T { visible: p.kind === "ruta"; text: " $ "; color: p.mark }
        Tail { visible: p.kind === "ruta" }
    }
    Row {
        visible: p.kind === "lineas"
        T { text: "╰─ "; color: p.c(8) }
        T { text: "❯ "; color: p.mark }
        Tail {}
    }
    Row {
        visible: p.kind === "minimo"
        T { text: "mosaiku"; color: p.c(12); font.bold: true }
        T { text: " main"; color: p.c(8) }
        T { text: "*"; color: p.c(3) }
        T { text: " ❯ "; color: p.mark }
        Tail {}
    }
    Row {
        visible: p.kind === "bloques"
        Block { text: "~/Pr/mosaiku"; color: p.c(4) }
        Tip { of: p.c(4); color: p.c(2) }
        Block { text: "main !2"; color: p.c(2); side: p.px * 0.5 }
        Tip { of: p.c(2); color: "transparent" }
        T { text: p.ok ? " " : " 1 "; color: p.c(1) }
        Tail {}
    }
    Row {
        visible: p.kind === "capsulas"
        spacing: p.px * 0.6
        Block { text: "~/Pr/mosaiku"; color: p.c(4); radius: height / 2 }
        Block { text: "main !2"; color: p.c(2); radius: height / 2 }
        Block { visible: !p.ok; text: "1"; color: p.c(1); radius: height / 2 }
        Tail {}
    }
}
