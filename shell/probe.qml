import QtQuick
import Quickshell
import Quickshell.Wayland
import "desk"

// prueba una escena nueva en un proceso aparte, antes de que llegue al escritorio: tres momentos, a tres archivos. No se ve
PanelWindow {
    id: w
    readonly property string out: Quickshell.env("MOSAIKU_PROBE")
    readonly property var shots: [[1.6, 0], [4.6, 0], [4.6, 7]]
    property int at: 0
    anchors { left: true; bottom: true }
    implicitWidth: 1; implicitHeight: 1
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "mosaiku-probe"
    WlrLayershell.layer: WlrLayer.Background
    Item {
        width: 1; height: 1; clip: true
        Made {
            id: art
            x: 1
            width: 640; height: 360; pixels: Qt.size(640, 360)
            t: w.shots[w.at][0]; drift: w.shots[w.at][1]
            recipe: ({ shader: w.out + ".qsb", seed: 4821, size: 35, colors: ["#15132b", "#2f2b66", "#6d5bb0", "#ef8a74", "#ffc58a", "#fff1d6"] })
        }
    }
    Timer {
        id: next
        running: true; interval: 150
        onTriggered: {
            const go = art.grabToImage(g => {
                if (!g.saveToFile(w.out + w.at + ".bmp")) Qt.exit(1);
                else if (w.at === 2) Qt.quit();
                else { w.at++; next.restart(); }
            }, Qt.size(640, 360));
            if (!go) Qt.exit(1);
        }
    }
}
