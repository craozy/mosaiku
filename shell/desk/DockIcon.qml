import QtQuick
import qs.core
import qs.ui
import qs.panels

// una pieza del dock
Item {
    id: d
    property string app
    property var entry: null
    property string name
    property bool running: false
    property bool lit: false
    property bool focused: false
    property bool urgent: false
    property int badge: 0
    readonly property bool set_: app === "set"
    Accessible.role: Accessible.Button
    Accessible.name: name
    Rectangle {
        anchors.fill: parent
        radius: width * (d.lit ? 0.28 : d.running ? 0.32 : 0.5)
        color: d.urgent ? Col.ec : d.lit ? Col.top : Col.high
        border.width: d.focused ? 3 : 0
        border.color: Col.t
        Behavior on radius { AFast {} }
        Behavior on color { ATint {} }
    }
    Loader {
        anchors.centerIn: parent
        active: !!d.entry
        sourceComponent: Component { LauncherIcon { app: d.entry; size: Math.round(d.width * 0.6) } }
    }
    Ic { anchors.centerIn: parent; visible: !d.entry; name: d.set_ ? "settings" : "web_asset"; size: d.width / 2; color: d.set_ ? Col.p : Col.on }
    Rectangle {
        visible: d.badge > 0
        anchors { right: parent.right; rightMargin: -2; top: parent.top; topMargin: -2 }
        width: Math.max(18, bt.implicitWidth + 10); height: 18; radius: 9
        color: Col.e
        Tx { id: bt; anchors.centerIn: parent; text: d.badge > 99 ? "99+" : d.badge; size: 12; w: 700; color: Col.inkE }
    }
}
