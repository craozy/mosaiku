import QtQuick
import qs.core

// deslizador grueso con hueco y asa; value 0..1. moved() mientras se arrastra, done() al soltar
Item {
    id: s
    property real value: 0
    property string icon
    property string tip
    property bool showValue: true
    property string valueText: Math.round(shown * 100) + "%"
    property bool dim: false
    property real step: 0.05
    property bool wheel: true           // false dentro de una página que se desplaza
    signal moved(real v)
    signal done(real v)
    signal iconClicked()
    readonly property real shown: area.pressed ? area.v : Math.max(0, Math.min(1, value))
    implicitHeight: 44
    implicitWidth: 240
    activeFocusOnTab: true
    Accessible.role: Accessible.Slider
    Accessible.name: tip
    function bump(d) { const v = Math.max(0, Math.min(1, shown + d)); s.moved(v); s.done(v); }
    Keys.onLeftPressed: bump(-step)
    Keys.onRightPressed: bump(step)
    IcBtn { id: ic; visible: s.icon !== ""; icon: s.icon; tip: s.tip; width: visible ? 40 : 0; anchors.verticalCenter: parent.verticalCenter; onClicked: s.iconClicked() }
    Item {
        id: track
        anchors { left: ic.right; leftMargin: ic.visible ? 8 : 0; right: num.left; rightMargin: num.visible ? 8 : 0; top: parent.top; bottom: parent.bottom }
        property real hx: 2 + (width - 4) * s.shown
        Behavior on hx { enabled: !area.pressed; AMed {} }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: !Mat.on
            width: Math.max(0, track.hx - 7); height: 24
            topLeftRadius: 12; bottomLeftRadius: 12; topRightRadius: 4; bottomRightRadius: 4
            color: s.dim ? Col.line : Col.p
            Behavior on color { ATint {} }
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: !Mat.on
            x: track.hx + 7; width: Math.max(0, track.width - x); height: 24
            topLeftRadius: 4; bottomLeftRadius: 4; topRightRadius: 12; bottomRightRadius: 12
            color: Col.sc
        }
        // en relieve: un surco que se llena y una perilla de grafito
        Rectangle {
            visible: Mat.on
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width; height: Mat.raw ? 20 : 16; radius: height / 2
            color: Col.top
            Dent {}
            Rectangle { height: parent.height; width: Math.max(height, track.hx); radius: parent.radius; color: s.dim ? Col.line : Col.p; Relief { h: 0 } }
        }
        Rectangle {
            visible: Mat.on
            width: 28; height: 28; radius: 14
            x: Math.max(0, Math.min(parent.width - width, track.hx - width / 2)); y: (parent.height - height) / 2 - (Mat.raw ? 0 : 1)
            color: Mat.knob
            Relief { h: area.pressed ? 1 : Mat.key }
        }
        Rectangle { visible: !Mat.on; x: track.hx - width / 2; anchors.verticalCenter: parent.verticalCenter; width: area.pressed ? 2 : 4; height: 44; radius: 2; color: s.dim ? Col.line : Col.p; Behavior on width { AFast {} } }
        Rectangle { anchors.fill: parent; anchors.topMargin: 6; anchors.bottomMargin: 6; radius: 14; color: "transparent"; border.width: 2; border.color: Col.t; visible: s.activeFocus }
        MouseArea {
            id: area
            property real v: 0
            anchors.fill: parent
            preventStealing: true
            cursorShape: Qt.PointingHandCursor
            function at(x) { v = Math.max(0, Math.min(1, (x - 2) / (width - 4))); s.moved(v); }
            onPressed: m => at(m.x)
            onPositionChanged: m => { if (pressed) at(m.x); }
            onReleased: s.done(v)
            onWheel: w => { if (s.wheel) s.bump(w.angleDelta.y > 0 ? s.step : -s.step); else w.accepted = false; }
        }
    }
    Tx { id: num; visible: s.showValue; width: visible ? 46 : 0; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: s.valueText; w: 600; horizontalAlignment: Text.AlignRight; font.features: ({ "tnum": 1 }) }
}
