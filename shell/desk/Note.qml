import QtQuick
import qs.core
import qs.ui
import qs.services

// notas: las tareas de hoy (las mismas del calendario) o un texto libre que se guarda solo
Column {
    id: n
    required property var card
    readonly property bool free: card.o.m === "text"
    readonly property var list: Agenda.items.filter(i => !i.timer && (i.day === Agenda.today || i.day < Agenda.today && !i.done && !i.due)).slice(-7)
    width: card.inner
    spacing: 8
    Tx { width: parent.width; text: n.free ? Tr.t("Notas") : Tr.t("Hoy"); size: 14; w: 600; color: Col.soft }
    Column {
        visible: !n.free
        width: parent.width
        spacing: Mat.on ? 0 : 3
        Repeater {
            model: n.list
            Rectangle {
                id: r
                required property var modelData
                required property int index
                width: n.width; height: 44
                Slot { first: r.index === 0; last: false }
                topLeftRadius: index ? (Mat.on ? 0 : 6) : Mat.on ? 18 : 20; topRightRadius: topLeftRadius
                bottomLeftRadius: Mat.on ? 0 : 6; bottomRightRadius: bottomLeftRadius
                color: ra.containsMouse ? Col.top : Col.high
                Behavior on color { ATint {} }
                Accessible.role: Accessible.CheckBox
                Accessible.name: modelData.text
                Accessible.checked: modelData.done
                Ic { x: 12; anchors.verticalCenter: parent.verticalCenter; name: r.modelData.done ? "check_circle" : "radio_button_unchecked"; color: r.modelData.done ? Col.pi : Col.on }
                Glide { x: 48; width: parent.width - 48 - (hr.visible ? hr.width + 20 : 12); height: parent.height; run: ra.containsMouse; text: r.modelData.text; opacity: r.modelData.done ? 0.6 : 1; label.font.strikeout: r.modelData.done }
                Tx { id: hr; visible: r.modelData.due > 0; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: visible ? Tr.date(new Date(r.modelData.due), "HH:mm") : ""; size: 13; color: Col.soft }
                MouseArea { id: ra; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Agenda.flip(r.modelData.id) }
            }
        }
        Rectangle {
            width: n.width; height: 44
            Slot { first: !n.list.length }
            Rectangle { visible: Mat.on && add.activeFocus; anchors.fill: parent; anchors.margins: 4; radius: 14; color: "transparent"; border.width: 2; border.color: Col.p }
            topLeftRadius: n.list.length ? (Mat.on ? 0 : 6) : Mat.on ? 18 : 20; topRightRadius: topLeftRadius
            bottomLeftRadius: 20; bottomRightRadius: 20
            color: Col.high
            border.width: add.activeFocus ? 2 : 0
            border.color: Col.p
            Ic { x: 12; anchors.verticalCenter: parent.verticalCenter; name: "add"; color: Col.soft }
            TextInput {
                id: add
                anchors { fill: parent; leftMargin: 48; rightMargin: 14 }
                verticalAlignment: TextInput.AlignVCenter
                font.family: Mat.font; font.pixelSize: 15
                color: Col.on
                selectionColor: Col.pc; selectedTextColor: Col.inkPc
                clip: true
                selectByMouse: true
                Accessible.name: ph.text
                onActiveFocusChanged: n.card.typed(activeFocus)
                onAccepted: {
                    const t = text.trim();
                    if (!t) return;
                    // «18:30 llamar» lleva hora; «comprar café», no
                    const p = /^\d{1,2}[:.]\d\d\s/.test(t) ? Agenda.parse(t) : null;
                    if (p) Agenda.add(p[0], p[1]); else Agenda.add(t, 0, Agenda.today);
                    text = "";
                }
                Tx { id: ph; anchors.fill: parent; visible: !add.text; text: Tr.t("Añadir tarea"); color: Col.line }
            }
        }
    }
    Rectangle {
        visible: n.free
        width: parent.width
        height: Math.max(130, Math.min(340, pad.contentHeight + 24))
        radius: Mat.on ? 16 : 20
        Dent { line: pad.activeFocus ? 2 : 0 }
        color: Col.high
        border.width: pad.activeFocus ? 2 : 0
        border.color: Col.p
        Flickable {
            id: fl
            anchors { fill: parent; margins: 12 }
            contentHeight: pad.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            TextEdit {
                id: pad
                width: fl.width; height: Math.max(fl.height, contentHeight)
                wrapMode: TextEdit.Wrap
                textFormat: TextEdit.PlainText
                font.family: Mat.font; font.pixelSize: 15
                color: Col.on
                selectionColor: Col.pc; selectedTextColor: Col.inkPc
                selectByMouse: true
                Accessible.name: ph2.text
                Component.onCompleted: text = Store.d[n.card.key] ?? ""
                onTextChanged: if (activeFocus) Store.put(n.card.key, text)
                onActiveFocusChanged: n.card.typed(activeFocus)
                onCursorRectangleChanged: { const r = cursorRectangle; if (r.y < fl.contentY) fl.contentY = r.y; else if (r.y + r.height > fl.contentY + fl.height) fl.contentY = r.y + r.height - fl.height; }
                Tx { id: ph2; visible: !pad.text; text: Tr.t("Escribe aquí; se guarda solo"); color: Col.line; width: parent.width; height: 20 }
            }
        }
    }
}
