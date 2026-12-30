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
    property bool here: false           // la ventana en uso es suya
    property bool focused: false
    property bool urgent: false
    property int badge: 0
    readonly property bool set_: app === "set"
    Accessible.role: Accessible.Button
    Accessible.name: name
    Rectangle {
        anchors.fill: parent
        id: plate
        readonly property color cap: d.urgent ? Col.t : d.here ? Col.p : d.lit ? "#fff8ef" : Mat.face
        radius: Mat.on ? width * 0.29 : width * (d.lit ? 0.28 : d.running ? 0.32 : 0.5)
        color: Mat.on ? cap : d.urgent ? Col.ec : d.lit ? Col.top : Col.high
        border.width: d.focused ? 3 : 0
        border.color: Col.t
        Behavior on radius { AFast {} }
        Behavior on color { ATint {} }
        Relief { h: 4 }
        Rectangle { visible: Mat.on && d.focused; anchors.fill: parent; radius: parent.radius; color: "transparent"; border.width: 3; border.color: Col.t }
    }
    readonly property color ink: d.urgent ? Col.inkT : d.here ? Col.inkP : Mat.deep
    Loader {
        anchors.centerIn: parent
        active: !!d.entry
        sourceComponent: Component { LauncherIcon { app: d.entry; size: Math.round(d.width * 0.6); ink: Mat.on ? d.ink : Col.pi } }
    }
    Ic { anchors.centerIn: parent; visible: !d.entry; name: d.set_ ? "settings" : "web_asset"; size: d.width / 2; color: Mat.on ? d.ink : d.set_ ? Col.pi : Col.on }
    Rectangle {
        visible: d.badge > 0
        anchors { right: parent.right; rightMargin: -2; top: parent.top; topMargin: -2 }
        width: Math.max(18, bt.implicitWidth + 10); height: 18; radius: 9
        color: Mat.on ? Col.t : Col.e
        Tx { id: bt; anchors.centerIn: parent; text: d.badge > 99 ? "99+" : d.badge; size: 12; w: 700; color: Mat.on ? Col.inkT : Col.inkE }
    }
}
