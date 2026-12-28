import QtQuick
import QtQuick.Shapes
import qs.core
import qs.ui

// un trazo del editor, en píxeles de la imagen: { t, c, ink, w, pts | x1 y1 x2 y2 | x y size s g }
Item {
    id: o
    required property var op
    property string src                 // la captura, para pixelar y difuminar
    property size full
    readonly property string t: op?.t ?? ""
    readonly property bool rect: ["box", "pix", "blur"].includes(t)
    readonly property bool free: t === "text" || t === "stk"
    x: free ? op.x : rect ? Math.min(op.x1, op.x2) : 0
    y: free ? op.y : rect ? Math.min(op.y1, op.y2) : 0
    width: t === "text" ? words.implicitWidth : t === "stk" ? op.size : rect ? Math.abs(op.x2 - op.x1) : 0
    height: t === "text" ? words.implicitHeight : t === "stk" ? op.size : rect ? Math.abs(op.y2 - op.y1) : 0

    readonly property string path: {
        if (!op) return "";
        if (t === "pen" || t === "marker") {
            const p = op.pts;
            if (p.length < 2) return "M" + p[0].join(" ") + "l0.1 0";
            let d = "M" + p[0].join(" ");
            for (let i = 1; i < p.length - 1; i++) d += "Q" + p[i].join(" ") + " " + (p[i][0] + p[i + 1][0]) / 2 + " " + (p[i][1] + p[i + 1][1]) / 2;
            return d + "L" + p[p.length - 1].join(" ");
        }
        const { x1, y1, x2, y2 } = op;
        if (t === "line") return "M" + x1 + " " + y1 + "L" + x2 + " " + y2;
        if (t === "arrow") {
            const g = Math.atan2(y2 - y1, x2 - x1), h = Math.min(op.w * 4.2, Math.hypot(x2 - x1, y2 - y1)), side = a => (x2 - h * Math.cos(g + a)) + " " + (y2 - h * Math.sin(g + a));
            return "M" + x1 + " " + y1 + "L" + x2 + " " + y2 + "M" + side(0.5) + "L" + x2 + " " + y2 + "L" + side(-0.5);
        }
        if (t === "ring") {
            const w = Math.max(1, Math.abs(x2 - x1)), h = Math.max(1, Math.abs(y2 - y1)), l = Math.min(x1, x2), m = (y1 + y2) / 2, a = "a" + w / 2 + " " + h / 2 + " 0 1 0 ";
            return "M" + l + " " + m + a + w + " 0" + a + -w + " 0";
        }
        return "";
    }
    Loader {
        active: o.path !== ""
        // el marcador pasa por una capa: si no, donde el trazo se cruza se ve doble
        sourceComponent: Shape {
            width: o.full.width; height: o.full.height
            preferredRendererType: Shape.CurveRenderer
            opacity: o.t === "marker" ? 0.5 : 1
            layer.enabled: o.t === "marker"
            ShapePath {
                strokeColor: o.op.c; strokeWidth: o.op.w; fillColor: "transparent"
                capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                PathSvg { path: o.path }
            }
        }
    }
    Rectangle { visible: o.t === "box"; anchors.fill: parent; radius: Math.min(width / 2, height / 2, o.op?.w * 1.4 || 0); color: "transparent"; border.width: Math.round(o.op?.w ?? 0); border.color: o.op?.c ?? "transparent" }
    // la imagen leída en pequeño y vuelta a estirar: los píxeles de verdad no están en el resultado
    Loader {
        active: o.t === "pix" || o.t === "blur"
        anchors.fill: parent
        sourceComponent: Item {
            clip: true
            Image {
                x: -o.x; y: -o.y
                width: o.full.width; height: o.full.height
                source: o.src
                sourceSize.width: Math.max(2, Math.round(o.full.width / o.op.w))
                sourceSize.height: Math.max(2, Math.round(o.full.height / o.op.w))
                smooth: o.t === "blur"
                cache: false
            }
        }
    }
    Tx { id: words; visible: o.t === "text"; text: o.t === "text" ? o.op.s : ""; size: o.t === "text" ? o.op.size : 15; w: 700; color: o.op?.c ?? "transparent"; elide: Text.ElideNone }
    Loader {
        active: o.t === "stk"
        anchors.fill: parent
        sourceComponent: Item {
            MShape { anchors.fill: parent; shape: o.op.shape; color: o.op.c }
            Ic { anchors.centerIn: parent; name: o.op.g; size: o.op.size * 0.52; fill: true; color: o.op.ink }
        }
    }
}
