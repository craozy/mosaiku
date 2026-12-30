import QtQuick
import qs.core
import qs.ui
import qs.services
import qs.panels

// espacios, «Apps»: los iconos de lo que hay abierto en cada uno. Los vacíos son un punto; más de tres, se cuentan
Row {
    id: ws
    required property var m             // el módulo de la barra
    readonly property int most: m.tight > 2 ? 1 : m.tight ? 2 : 3
    height: 40
    spacing: 4
    // las apps de un espacio, de izquierda a derecha como están en pantalla; en la muestra, unas cualquiera
    function inside(n) {
        if (m.inert) return n === 1 ? Apps.all.slice(0, 2).map(e => e.id) : n === 2 ? Apps.all.slice(2, 3).map(e => e.id) : [];
        const id = Hypr.base(m.screen) + n;
        return [...Hypr.windows].filter(v => v.workspace.id === id).sort((a, b) => a.at[0] - b.at[0] || a.at[1] - b.at[1] || (a.address < b.address ? -1 : 1)).map(v => v.class).filter((c, i, l) => l.indexOf(c) === i);
    }
    Repeater {
        model: ws.m.shown
        Rectangle {
            id: c
            required property int index
            readonly property int n: index + 1
            readonly property bool here: (ws.m.inert ? 1 : ws.m.cur) === n
            readonly property bool hot: !ws.m.inert && Hypr.urgent(ws.m.screen, n)
            // como texto: la lista de ventanas se rehace a cada rato y los iconos no deben volver a nacer si nada cambió
            readonly property string key: ws.inside(n).join("\n")
            readonly property var apps: key ? key.split("\n") : []
            anchors.verticalCenter: parent.verticalCenter
            height: 36
            width: row.implicitWidth + (here ? 24 : apps.length ? 16 : 14)
            radius: Mat.raw ? 20 : here && !Mat.on ? 18 : 12
            Relief { h: 2; on: c.here }
            Dent { on: !c.here && c.apps.length > 0 }
            color: here ? (Mat.on ? Col.p : Col.pc) : hot ? Col.ec : apps.length ? Col.high : "transparent"
            Behavior on width { AFast {} }
            Behavior on radius { AFast {} }
            Behavior on color { ATint {} }
            Row {
                id: row
                anchors.centerIn: parent
                spacing: 4
                Rectangle { visible: !c.apps.length; anchors.verticalCenter: parent.verticalCenter; width: c.here ? 16 : 8; height: 8; radius: 4; color: c.here ? (Mat.on ? Col.inkP : Col.inkPc) : Col.thin; Behavior on width { AFast {} } }
                Repeater {
                    model: c.apps.slice(0, ws.most)
                    Item {
                        id: ap
                        required property string modelData
                        readonly property bool ours: /quickshell/i.test(modelData)      // la ventana de Ajustes
                        readonly property var entry: ours ? null : Apps.byId(modelData)
                        width: 20; height: 36
                        opacity: c.here ? 1 : 0.68
                        scale: c.here ? 1.05 : 0.88
                        Behavior on opacity { AFade {} }
                        Behavior on scale { AFast {} }
                        Loader { anchors.centerIn: parent; active: !!ap.entry; sourceComponent: Component { LauncherIcon { app: ap.entry; size: 20; ink: Mat.on && c.here ? Col.inkP : Col.pi } } }
                        Ic { anchors.centerIn: parent; visible: !ap.entry; name: ap.ours ? "settings" : "web_asset"; size: 19; color: c.here ? (Mat.on ? Col.inkP : Col.inkPc) : Col.soft }
                    }
                }
                Tx { visible: c.apps.length > ws.most; anchors.verticalCenter: parent.verticalCenter; text: "+" + (c.apps.length - ws.most); size: 12; w: 700; color: c.here ? (Mat.on ? Col.inkP : Col.inkPc) : c.hot ? Col.inkEc : Col.soft }
            }
            Accessible.role: Accessible.Button
            Accessible.name: Tr.t("Espacio %1", n)
            MouseArea { anchors.fill: parent; enabled: !ws.m.inert; cursorShape: Qt.PointingHandCursor; onClicked: ws.m.go(c.n) }
        }
    }
    WheelHandler { enabled: !ws.m.inert; onWheel: e => ws.m.step(e) }
}
