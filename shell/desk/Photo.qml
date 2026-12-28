import QtQuick
import Quickshell.Io
import qs.core
import qs.ui

// una foto o una carpeta de fotos: pulsar pasa a la siguiente. Sin elegir nada, la carpeta de imágenes de la persona
Item {
    id: f
    required property var card
    property var list: null             // null: aún no se sabe
    property int at: 0
    readonly property string path: list?.[at % Math.max(1, list.length)] ?? ""
    width: card.inner
    implicitHeight: 200
    function url(p) { return p ? "file://" + p.split("/").map(encodeURIComponent).join("/") : ""; }
    Process {
        id: look
        running: true
        command: ["sh", "-c", "p=$1; [ -n \"$p\" ] || for p in \"$(xdg-user-dir PICTURES 2>/dev/null)\" ~/Pictures ~/Imágenes; do [ -d \"$p\" ] && [ \"$p\" != \"$HOME\" ] && break; done; case $p in '~'*) p=$HOME${p#'~'};; esac; [ -e \"$p\" ] && find -L \"$p\" -maxdepth 2 -type f -size +8k \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) -printf '%T@ %p\\n' 2>/dev/null | sort -rn | head -200 | cut -d' ' -f2-", "sh", f.card.o.file ?? ""]
        stdout: StdioCollector { onStreamFinished: { f.list = text.split("\n").filter(l => l); f.at = 0; } }
    }
    readonly property string from: card.o.file ?? ""
    onFromChanged: again.restart()
    Timer { id: again; interval: 400; onTriggered: { look.running = false; look.running = true; } }
    ShapeImage { anchors.fill: parent; source: f.url(f.path); shape: "c4"; visible: f.path !== "" }
    Rectangle {
        anchors.fill: parent
        visible: f.list !== null && !f.path
        radius: 32
        color: Col.mid
        Column {
            anchors.centerIn: parent
            spacing: 8
            Ic { anchors.horizontalCenter: parent.horizontalCenter; name: "add_photo_alternate"; size: 40; color: Col.p }
            Tx { width: f.width - 40; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 2; color: Col.soft; text: f.from ? Tr.t("No hay fotos en %1", f.from) : Tr.t("Elige una foto en «Editar widgets»") }
        }
    }
    MouseArea { anchors.fill: parent; enabled: (f.list?.length ?? 0) > 1; cursorShape: Qt.PointingHandCursor; onClicked: f.at++ }
}
