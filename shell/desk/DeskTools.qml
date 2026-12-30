import QtQuick
import QtQuick.Effects
import qs.core
import qs.ui
import qs.services

// lo que se ve al editar widgets: la barra de abajo con lo del elegido y el botón de añadir
Item {
    id: t
    required property var desk
    readonly property var area: desk.area
    readonly property var o: desk.by[desk.sel] ?? null
    readonly property var kind: o ? Kinds.by[o.k] : null
    x: area.x; y: area.y; width: area.width; height: area.height
    property bool in_: false
    Component.onCompleted: in_ = true
    Keys.onEscapePressed: { if (desk.adding) desk.adding = false; else Ui.edit = false; }

    component Card: Rectangle {
        radius: Mat.on ? 24 : 32
        color: Mat.paint("tools", Col.mid)
        Relief { h: Mat.slab }
        RectangularShadow { visible: !Mat.raw; anchors.fill: parent; radius: parent.radius; blur: 26; offset.y: 5; color: Qt.rgba(0, 0, 0, 0.35); z: -1 }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
    }
    component Opt: TextInput {
        property string hint
        signal save(string v)
        width: 190; height: 40
        leftPadding: 14; rightPadding: 14
        verticalAlignment: TextInput.AlignVCenter
        font.family: Mat.font; font.pixelSize: 15
        color: Col.on
        selectionColor: Col.pc; selectedTextColor: Col.inkPc
        clip: true
        selectByMouse: true
        activeFocusOnTab: true
        Accessible.name: hint
        onTextEdited: wait.restart()
        onEditingFinished: { wait.stop(); save(text.trim()); }
        onAccepted: focus = false
        Timer { id: wait; interval: 600; onTriggered: parent.save(parent.text.trim()) }
        Rectangle { anchors.fill: parent; radius: Mat.on ? 13 : 20; color: Col.top; border.width: parent.activeFocus ? 2 : 0; border.color: Col.p; z: -1; Dent { line: parent.parent.activeFocus ? 2 : 0 } }
        Tx { visible: !parent.text; text: parent.hint; x: 14; width: parent.width - 28; height: parent.height; color: Col.line }
    }

    Card {
        id: bar
        anchors.horizontalCenter: parent.horizontalCenter
        y: !t.in_ ? t.height + 20 : Notifs.low ? 14 : t.height - height - 14
        Behavior on y { AMed {} }
        width: row.width + 24; height: 60
        Behavior on width { AFast {} }
        clip: false
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 8
            Ic { visible: !!t.kind; name: t.kind?.i ?? ""; width: 40; height: 40; color: Col.pi; size: 24 }
            Tx { height: 40; leftPadding: t.kind ? 0 : 12; rightPadding: 8; text: t.kind?.n ?? Tr.t("Arrastra las piezas"); w: 600 }
            Repeater {
                model: t.kind?.opts ?? []
                Loader {
                    id: op
                    required property var modelData
                    readonly property string key: t.desk.sel
                    function put(v) { if (modelData.cfg) Cfg.set(modelData.cfg, v); else t.desk.change(key, { [modelData.f]: v }); }
                    sourceComponent: modelData.seg ? seg : txt
                    Component { id: seg; Seg { options: op.modelData.seg; value: t.o?.[op.modelData.f] ?? op.modelData.seg[0].v; onPick: v => op.put(v) } }
                    Component { id: txt; Opt { hint: op.modelData.hint; onSave: v => op.put(v); readonly property string was: (op.modelData.cfg ? Cfg.get(op.modelData.cfg) : t.o?.[op.modelData.f]) ?? ""; onWasChanged: if (!activeFocus) text = was; Component.onCompleted: text = was } }
                }
            }
            IcBtn { visible: !!t.kind; icon: "delete"; tip: Tr.t("Quitar"); ink: Col.e; onClicked: t.desk.drop(t.desk.sel) }
            Btn { visible: !t.kind; text: Tr.t("Restablecer"); onClicked: Cfg.reset("desk.widgets") }
            Btn { kind: "filled"; text: Tr.t("Listo"); onClicked: Ui.edit = false }
        }
    }

    // todos los tipos
    Card {
        id: menu
        visible: opacity > 0
        opacity: t.desk.adding ? 1 : 0
        scale: t.desk.adding ? 1 : 0.9
        transformOrigin: Item.BottomRight
        Behavior on opacity { AFade {} }
        Behavior on scale { AMed {} }
        anchors { right: parent.right; rightMargin: 20; bottom: fab.top; bottomMargin: 10 }
        width: 3 * 176 + 2 * 6 + 28
        height: Math.min(grid.height + 28, fab.y - 24)
        Flickable {
            anchors { fill: parent; margins: 14 }
            contentHeight: grid.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Grid {
                id: grid
                columns: 3
                spacing: 6
                rowSpacing: Mat.on ? 10 : 6
                Repeater {
                    model: Kinds.all
                    Rectangle {
                        id: b
                        required property var modelData
                        required property int index
                        width: 176; height: 48
                        radius: Mat.raw ? height / 2 : Mat.on ? 14 : ba.pressed ? 14 : 24
                        transform: Translate { x: Mat.raw ? y : 0; y: Mat.on && ba.pressed ? Mat.key : 0 }
                        Relief { down: ba.pressed }
                        color: ba.containsMouse || Mat.on ? Col.sc : Col.high
                        Behavior on radius { AFast {} }
                        Behavior on color { ATint {} }
                        activeFocusOnTab: menu.visible
                        Accessible.role: Accessible.Button
                        Accessible.name: modelData.n
                        Keys.onReturnPressed: t.desk.add(modelData.k)
                        Keys.onSpacePressed: t.desk.add(modelData.k)
                        Rectangle { anchors.fill: parent; radius: parent.radius; color: "transparent"; border.width: 3; border.color: Col.t; visible: b.activeFocus }
                        Ic { x: 14; anchors.verticalCenter: parent.verticalCenter; name: b.modelData.i; color: Col.pi }
                        Tx { x: 46; width: parent.width - 58; anchors.verticalCenter: parent.verticalCenter; text: b.modelData.n; w: 600; size: 14 }
                        MouseArea { id: ba; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: t.desk.add(b.modelData.k) }
                    }
                }
            }
        }
    }
    Rectangle {
        id: fab
        anchors { right: parent.right; rightMargin: 20 }
        y: t.in_ ? t.height - height - 14 : t.height + 20
        Behavior on y { ASlow {} }
        width: 64; height: 64
        radius: Mat.on ? 20 : t.desk.adding ? 32 : fa.pressed ? 12 : 20
        Relief { h: Mat.pod; down: fa.pressed }
        color: t.desk.adding || Mat.on ? Col.p : Col.pc
        Behavior on radius { AFast {} }
        Behavior on color { ATint {} }
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: Tr.t("Añadir widget")
        Keys.onReturnPressed: t.desk.adding = !t.desk.adding
        Keys.onSpacePressed: t.desk.adding = !t.desk.adding
        Rectangle { anchors { fill: parent; margins: -4 } radius: parent.radius + 4; color: "transparent"; border.width: 3; border.color: Col.t; visible: fab.activeFocus }
        Ic { anchors.centerIn: parent; name: "add"; size: 28; color: t.desk.adding || Mat.on ? Col.inkP : Col.inkPc; rotation: t.desk.adding ? 45 : 0; Behavior on rotation { AFast {} } }
        MouseArea { id: fa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: t.desk.adding = !t.desk.adding }
    }
}
