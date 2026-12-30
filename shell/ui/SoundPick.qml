import QtQuick
import qs.core

// los cuatro materiales de los sonidos; elegir uno lo guarda, enciende los sonidos y da una muestra
Grid {
    id: g
    columns: width < 640 ? 2 : 4
    spacing: 8
    function take(v) { Cfg.set("sounds.pack", v); if (!Cfg.d.sounds.on) Cfg.set("sounds.on", true); Snd.demo(); }
    Repeater {
        model: Snd.packs
        Rectangle {
            id: c
            required property var modelData
            readonly property bool on: Cfg.d.sounds.on && Snd.pack === modelData.v
            width: (g.width - g.spacing * (g.columns - 1)) / g.columns
            height: 168
            radius: Mat.on ? 20 : on ? 32 : 18
            color: on ? Col.p : Mat.on ? Col.sc : Col.high
            Relief {}
            Behavior on radius { AFast {} }
            Behavior on color { ATint {} }
            activeFocusOnTab: true
            Accessible.role: Accessible.RadioButton
            Accessible.name: modelData.t + ". " + modelData.sub
            Accessible.checked: on
            Keys.onReturnPressed: g.take(modelData.v)
            Keys.onSpacePressed: g.take(modelData.v)
            Rectangle { anchors.fill: parent; radius: parent.radius; color: c.on ? Col.inkP : Col.on; opacity: ar.pressed ? 0.14 : ar.containsMouse ? 0.08 : 0 }
            Rectangle { anchors.fill: parent; anchors.margins: -3; radius: parent.radius + 3; color: "transparent"; border.width: 3; border.color: Col.t; visible: c.activeFocus }
            Column {
                id: col
                x: 16; y: 16; width: parent.width - 32
                spacing: 2
                Item {
                    width: 64; height: 72
                    MShape { width: 64; height: 64; shape: c.modelData.shape; color: c.on ? Col.inkP : Col.pc; turn: c.on ? 90 : 0; Behavior on turn { ASlow {} } }
                    Ic { x: 18; y: 18; size: 28; name: c.modelData.i; color: c.on ? Col.p : Col.inkPc }
                }
                Tx { width: parent.width; text: c.modelData.t; size: 18; w: 700; color: c.on ? Col.inkP : Col.on }
                Tx { width: parent.width; text: c.modelData.sub; size: 13; color: c.on ? Col.inkP : Col.soft; wrapMode: Text.WordWrap; maximumLineCount: 2 }
            }
            MouseArea { id: ar; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: g.take(c.modelData.v) }
        }
    }
}
