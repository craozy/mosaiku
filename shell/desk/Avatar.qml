import QtQuick
import Quickshell.Io
import qs.core
import qs.ui

// la cara y el nombre de la persona; pulsar abre su actividad
Column {
    id: a
    required property var card
    property string face: ""
    property string full: ""
    width: card.inner
    spacing: 6
    Process {
        running: true
        command: ["sh", "-c", "getent passwd \"$(id -u)\" | cut -d: -f5 | cut -d, -f1; for f in ~/.face ~/.face.icon /var/lib/AccountsService/icons/\"$(id -un)\"; do [ -f \"$f\" ] && { echo \"$f\"; break; }; done"]
        stdout: StdioCollector { onStreamFinished: { const l = text.split("\n"); a.full = l[0]; a.face = l[1] ? "file://" + l[1] : ""; } }
    }
    Item {
        width: 96; height: 96
        anchors.horizontalCenter: parent.horizontalCenter
        Dial { visible: Mat.on; anchors.fill: parent; Rectangle { anchors.fill: parent; radius: width / 2; color: Col.p; visible: !a.face } }
        ShapeImage { anchors.fill: parent; anchors.margins: Mat.on ? 10 : 0; visible: !Mat.on || !!a.face; source: a.face; shape: Mat.on ? "circle" : "c9"; icon: "" }
        Tx { anchors.centerIn: parent; visible: !a.face; text: (a.full || Env.user).charAt(0).toUpperCase(); size: 40; w: 700; color: Mat.on ? Col.inkP : Col.inkTc }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: a.card.open("activity") }
    }
    Tx { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: a.full || Env.user; w: 700 }
}
