import QtQuick
import qs.core

// campo de una línea; intro = accepted
Rectangle {
    id: f
    property alias text: input.text
    property string hint
    property string icon
    property bool secret: false
    property alias input: input
    default property alias extra: tail.data
    signal accepted()
    implicitHeight: 52
    implicitWidth: 260
    radius: Mat.on && !Mat.raw ? Math.min(16, height * 0.32) : height / 2
    color: Col.top
    border.width: input.activeFocus ? 2 : 0
    border.color: Col.p
    Behavior on color { ATint {} }
    function grab() { input.forceActiveFocus(); }
    Dent { line: input.activeFocus ? 2 : 0 }
    MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: f.grab() }
    Ic { id: ic; visible: f.icon !== ""; name: f.icon; color: Col.soft; anchors.verticalCenter: parent.verticalCenter; x: 18; width: visible ? size : 0 }
    TextInput {
        id: input
        anchors { left: ic.right; leftMargin: ic.visible ? 12 : 0; right: tail.left; rightMargin: 8; top: parent.top; bottom: parent.bottom }
        verticalAlignment: TextInput.AlignVCenter
        font.family: Mat.font
        font.pixelSize: 16
        color: Col.on
        selectionColor: Col.pc; selectedTextColor: Col.inkPc
        clip: true
        selectByMouse: true
        activeFocusOnTab: true
        echoMode: f.secret ? TextInput.Password : TextInput.Normal
        Accessible.name: f.hint
        property int len: 0
        function count() { len = text.length; }
        onTextEdited: Snd.key(text, len)
        onTextChanged: Qt.callLater(count)       // después de textEdited, que llega más tarde
        onAccepted: { Snd.play("intro"); f.accepted(); }
        Tx { visible: !input.text; text: f.hint; size: 16; color: Col.line; anchors.fill: parent }
    }
    Row { id: tail; anchors.right: parent.right; anchors.rightMargin: children.length ? 6 : 12; anchors.verticalCenter: parent.verticalCenter; spacing: 4 }
}
