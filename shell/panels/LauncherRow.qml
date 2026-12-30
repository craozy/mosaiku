import QtQuick
import qs.core
import qs.ui

// un resultado: { title, sub, icon | app | glyph | dot | thumb, run, stay, del, ver, pkg } o el título de un grupo: { head, note, aur }
Rectangle {
    id: r
    required property var modelData
    required property int index
    property bool on: false
    property bool first: false
    property bool last: false
    signal picked(bool shift)
    signal dropped()
    readonly property bool can: !!modelData.run
    readonly property color ink: on ? (Mat.on ? Col.inkP : Col.inkSc) : Col.on
    readonly property bool face: !!modelData.glyph
    readonly property bool head: modelData.head !== undefined
    height: head ? 30 : 56
    topLeftRadius: Mat.on ? (first ? 18 : 0) : on ? 26 : first ? 20 : 6; topRightRadius: topLeftRadius
    bottomLeftRadius: Mat.on ? (last ? 18 : 0) : on ? 26 : last ? 20 : 6; bottomRightRadius: bottomLeftRadius
    color: head && !Mat.on ? "transparent" : on && !Mat.on ? Col.sc : Col.high
    Behavior on topLeftRadius { AFast {} }
    Behavior on bottomLeftRadius { AFast {} }
    Behavior on color { ATint {} }
    Accessible.role: Accessible.ListItem
    Accessible.name: modelData.title ?? modelData.head
    Slot { first: r.first; last: r.last; on: r.on }
    Row {
        visible: r.head
        x: Mat.on ? 18 : 4; anchors.verticalCenter: parent.verticalCenter
        spacing: 8
        Tx { text: r.modelData.head ?? ""; size: 13; w: 700; color: r.modelData.aur ? Col.ti : Col.pi }
        Tx { text: r.modelData.note ?? ""; size: 13; color: Col.soft }
    }
    Accessible.selected: on
    Rectangle { anchors.fill: parent; topLeftRadius: r.topLeftRadius; topRightRadius: topLeftRadius; bottomLeftRadius: r.bottomLeftRadius; bottomRightRadius: bottomLeftRadius; color: Col.on; opacity: r.can && !r.on && area.containsMouse ? 0.06 : 0 }
    MouseArea { id: area; anchors.fill: parent; enabled: r.can; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: m => r.picked(!!(m.modifiers & Qt.ShiftModifier)) }

    Item {
        id: lead
        visible: !r.head
        x: 16; width: 34; height: parent.height
        Loader { anchors.centerIn: parent; active: !!r.modelData.app; sourceComponent: LauncherIcon { app: r.modelData.app; ink: r.on && Mat.on ? Col.inkP : Col.pi } }
        Ic { anchors.centerIn: parent; visible: !!r.modelData.icon; name: r.modelData.icon ?? ""; size: 24; color: r.can ? r.ink : Col.line }
        Text { anchors.centerIn: parent; visible: r.face; text: r.modelData.glyph ?? ""; font.pixelSize: 26; font.family: "Noto Color Emoji"; textFormat: Text.PlainText }
        Rectangle { anchors.centerIn: parent; visible: !!r.modelData.dot; width: 32; height: 32; radius: r.on ? 11 : 16; color: r.modelData.dot ?? "transparent"; border.width: 1; border.color: Col.thin; Behavior on radius { AFast {} } }
        Loader { anchors.centerIn: parent; active: !!r.modelData.thumb; sourceComponent: LauncherThumb { clip_: r.modelData.thumb } }
    }
    Column {
        anchors { left: lead.right; leftMargin: 14; right: tail.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
        visible: !r.head
        spacing: 1
        Row {
            width: parent.width
            spacing: 8
            Tx { id: nm; width: Math.min(implicitWidth, parent.width); text: r.modelData.title ?? ""; size: 15; w: 500; color: r.can ? r.ink : Col.soft }
            Tx { visible: text !== ""; width: Math.max(0, Math.min(implicitWidth, parent.width - nm.width - 8)); anchors.baseline: nm.baseline; text: r.modelData.ver ?? ""; size: 13; color: r.on ? r.ink : Col.soft }
        }
        Tx { width: parent.width; visible: text !== ""; text: r.modelData.sub ?? ""; size: 13; color: r.on ? r.ink : Col.soft }
    }
    Row {
        id: tail
        visible: !r.head
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        spacing: 2
        IcBtn { visible: !!r.modelData.del && (r.on || area.containsMouse || hovered); size: 34; icon: "delete"; ink: r.on ? r.ink : Col.soft; tip: Tr.t("Borrar"); activeFocusOnTab: false; onClicked: r.dropped() }
        Loader { active: !!r.modelData.pkg; visible: active; anchors.verticalCenter: parent.verticalCenter; sourceComponent: PkgTag { src: r.modelData.pkg.src; got: r.modelData.pkg.got } }
        Item { width: 28; height: 34; Ic { anchors.centerIn: parent; name: "keyboard_return"; color: r.ink; visible: r.on } }
    }
}
