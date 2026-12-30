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
    property string label               // con texto, la pieza es una píldora
    readonly property real box: Math.min(width, height)
    readonly property bool set_: app === "set"
    Accessible.role: Accessible.Button
    Accessible.name: name
    Rectangle {
        anchors.fill: parent
        id: plate
        readonly property color cap: d.urgent ? Col.t : Mat.raw ? (d.here ? Mat.paper : d.set_ ? "#5a5464" : Mat.bright(d.app)) : d.here ? Col.p : d.lit ? "#fff8ef" : Mat.face
        radius: Mat.raw ? height / 2 : Mat.on ? width * 0.29 : width * (d.lit ? 0.28 : d.running ? 0.32 : 0.5)
        color: Mat.on ? cap : d.urgent ? Col.ec : d.lit ? Col.top : Col.high
        border.width: d.focused ? 3 : 0
        border.color: Col.t
        Behavior on radius { AFast {} }
        Behavior on color { ATint {} }
        Relief { h: 4; on: !Mat.raw }
        Rectangle { visible: Mat.on && d.focused; anchors.fill: parent; radius: parent.radius; color: "transparent"; border.width: 3; border.color: Col.t }
    }
    readonly property color ink: d.urgent ? Col.inkT : Mat.raw ? (d.set_ && !d.here ? Mat.paper : Mat.ink) : d.here ? Col.inkP : Mat.deep
    Loader {
        anchors.verticalCenter: parent.verticalCenter
        x: (d.box - width) / 2 + (d.label ? 4 : 0)
        active: !!d.entry
        sourceComponent: Component { LauncherIcon { app: d.entry; size: Math.round(d.box * 0.6); ink: Mat.on ? d.ink : Col.pi } }
    }
    Ic { id: gl; anchors.verticalCenter: parent.verticalCenter; x: (d.box - width) / 2 + (d.label ? 4 : 0); visible: !d.entry; name: d.set_ ? "settings" : "web_asset"; size: d.box / 2; color: Mat.on ? d.ink : d.set_ ? Col.pi : Col.on }
    Tx { visible: d.label !== ""; x: d.box; width: parent.width - x - 10; height: parent.height; text: d.label; w: 700; color: d.ink }
    Rectangle {
        visible: d.badge > 0
        anchors { right: parent.right; rightMargin: -2; top: parent.top; topMargin: -2 }
        width: Math.max(18, bt.implicitWidth + 10); height: 18; radius: 9
        color: Mat.raw ? "#c3ee5f" : Mat.on ? Col.t : Col.e
        Rim {}
        Tx { id: bt; anchors.centerIn: parent; text: d.badge > 99 ? "99+" : d.badge; size: 12; w: 700; color: Mat.on ? Col.inkT : Col.inkE }
    }
}
