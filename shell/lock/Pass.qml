import QtQuick
import qs.core
import qs.ui

// la contraseña como piezas: cada letra es una figura. El texto lo guarda quien lo usa (hay uno por pantalla)
Rectangle {
    id: p
    property string text
    property string hint
    property bool echo: false           // respuestas que no son secretas (códigos, usuario)
    property bool busy: false
    signal edited(string t)
    signal accepted()
    signal pressed(int key)
    readonly property var kinds: ["c6", "clover", "tri", "sun", "c4", "c9", "c7", "c12"]
    implicitWidth: Math.max(300, Math.min(520, (echo ? plain.implicitWidth : row.implicitWidth) + 52))
    implicitHeight: 64
    radius: Mat.on && !Mat.raw ? 20 : 32
    color: Mat.on ? Col.high : Col.mid
    // en relieve, el campo es un surco dentro de su losa
    Rectangle { visible: Mat.on && !Mat.raw; z: -2; anchors.fill: parent; anchors.margins: -8; radius: 26; color: Col.mid; Relief { h: Mat.slab } }
    Dent { line: input.activeFocus ? 2 : 0 }
    border.width: input.activeFocus ? 2 : 0
    border.color: Col.p
    Behavior on implicitWidth { AMed {} }

    function grab() { input.forceActiveFocus(); }
    // una letra pulsada con el foco en un botón también cuenta
    function take(e) { if (!busy && e.text && e.text >= " " && e.text !== "\x7f") { grab(); input.insert(input.length, e.text); p.edited(input.text); e.accepted = true; } }
    function shake() { if (!Mo.off) shk.restart(); }
    onTextChanged: {
        if (input.text !== text) input.text = text;
        while (marks.count > text.length) marks.remove(marks.count - 1);
        while (marks.count < text.length) marks.append({});
    }
    transform: Translate { id: off }
    SequentialAnimation {
        id: shk
        NumberAnimation { target: off; property: "x"; to: -14; duration: 100 }
        NumberAnimation { target: off; property: "x"; to: 12; duration: 100 }
        NumberAnimation { target: off; property: "x"; to: -7; duration: 100 }
        NumberAnimation { target: off; property: "x"; to: 0; duration: 100 }
    }

    MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: p.grab() }
    TextInput {
        id: input
        anchors.fill: parent
        opacity: 0
        focus: true
        activeFocusOnTab: true
        readOnly: p.busy
        maximumLength: 500
        echoMode: p.echo ? TextInput.Normal : TextInput.NoEcho
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
        Accessible.name: p.hint
        Accessible.passwordEdit: !p.echo
        onTextEdited: { Snd.play("tecla"); p.edited(text); }
        onAccepted: p.accepted()
        // sin cursor a la vista, siempre se escribe al final
        Keys.onPressed: e => {
            p.pressed(e.key);
            if ([Qt.Key_Left, Qt.Key_Right, Qt.Key_Home, Qt.Key_End].includes(e.key)) e.accepted = true;
        }
    }
    ListModel { id: marks }
    Item {
        anchors { fill: parent; leftMargin: 22; rightMargin: 22 }
        clip: true
        visible: !p.busy && !p.echo
        Row {
            id: row
            spacing: 7
            anchors.verticalCenter: parent.verticalCenter
            x: Math.min((parent.width - width) / 2, parent.width - width)
            Repeater {
                model: marks
                MShape {
                    required property int index
                    width: 22; height: 22
                    thick: 2
                    shape: p.kinds[Math.max(0, index) % 8]
                    color: index % 3 === 2 ? Col.t : Col.p
                    AFast on scale { from: 0; to: 1 }
                    AFast on turn { from: -90; to: 0 }
                }
            }
        }
    }
    Tx { id: plain; visible: p.echo && !p.busy; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 44); text: p.text; size: 20; w: 600; elide: Text.ElideLeft }
    Tx { visible: !p.text && !p.busy; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 44); text: p.hint; size: 16; color: Col.soft }
    Row {
        visible: p.busy
        anchors.centerIn: parent
        spacing: 12
        Load { width: 28; height: 28 }
        Tx { text: Tr.t("Comprobando…"); size: 16; color: Col.soft; anchors.verticalCenter: parent.verticalCenter }
    }
}
