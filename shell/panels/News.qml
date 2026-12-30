import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.ui

// las novedades de esta versión; al cerrarlas no vuelven a salir hasta la siguiente
Layer {
    id: l
    readonly property string version: ver.text().trim()
    readonly property var all: JSON.parse(book.text() || "{}")
    readonly property bool due: version !== "" && !!all[version] && Cfg.d.guide_done && Cfg.d.news_seen !== version     // hay que enseñarlas
    name: "news"
    color: Col.mid
    pad: 20
    onShownChanged: if (!shown && version) Cfg.set("news_seen", version)
    FileView { id: ver; path: Quickshell.shellPath("../VERSION"); blockLoading: true; printErrors: false }
    FileView { id: book; path: Quickshell.shellPath("news.json"); blockLoading: true; printErrors: false }
    content: Component {
        FocusScope {
            id: b
            property bool old: false
            readonly property var vers: Object.keys(l.all).filter(v => b.old || v === l.version)
            readonly property real room: (Window.window?.height ?? 900) - 24 - 40 - 40 - 48 - 28
            focus: true
            implicitWidth: Math.min(520, (Window.window?.width ?? 1280) - 80)
            implicitHeight: 40 + 14 + fl.height + 14 + 48
            Component.onCompleted: ok.forceActiveFocus()
            Tx { width: parent.width - 48; height: 40; text: Tr.t("Novedades de Mosaiku %1", l.version); size: 26; w: 700 }
            IcBtn { anchors.right: parent.right; icon: "close"; tip: Tr.t("Cerrar"); onClicked: Ui.close() }
            Flickable {
                id: fl
                y: 54
                width: parent.width; height: Math.min(list.height, b.room)
                contentHeight: list.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Column {
                    id: list
                    width: parent.width
                    spacing: 10
                    Repeater {
                        model: b.vers
                        Column {
                            id: v
                            required property string modelData
                            width: list.width
                            spacing: 8
                            Head { visible: b.old; text: v.modelData }
                            LGroup {
                                width: parent.width
                                Repeater {
                                    model: l.all[v.modelData]?.[Tr.lang] ?? []
                                    LItem {
                                        id: it
                                        required property var modelData
                                        required property int index
                                        title: modelData.t
                                        sub: modelData.d
                                        lead: Component { Item { implicitWidth: 44; width: 44; height: 44; MShape { anchors.fill: parent; thick: 3; shape: Sh.order[it.index % 8]; color: [Col.pc, Col.tc, Col.sc][it.index % 3] } Ic { anchors.centerIn: parent; name: it.modelData.i; size: 22; color: [Col.inkPc, Col.inkTc, Col.inkSc][it.index % 3] } } }
                                        opacity: 0
                                        transform: Translate { id: sl; y: 22 }
                                        SequentialAnimation { running: true; PauseAnimation { duration: Mo.off ? 0 : 60 + it.index * 55 } ParallelAnimation { AFade { target: it; property: "opacity"; to: 1 } AMed { target: sl; property: "y"; to: 0 } } }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Row {
                anchors { right: parent.right; bottom: parent.bottom }
                spacing: 8
                Btn { visible: Object.keys(l.all).length > 1; height: 48; kind: "text"; text: b.old ? Tr.t("Solo esta versión") : Tr.t("Ver todos los cambios"); onClicked: b.old = !b.old }
                Btn { id: ok; height: 48; pad: 26; kind: "filled"; text: Tr.t("Entendido"); onClicked: Ui.close() }
            }
        }
    }
}
