import QtQuick
import qs.core
import qs.ui

// elegir un sitio de la pantalla. rows: ["t","c","b"]; el valor es fila + columna ("tr")
Rectangle {
    id: s
    property var rows: ["t", "c", "b"]
    property string value
    readonly property int gap: Mat.on ? 7 : 4
    signal pick(string v)
    function name(v) {
        if (v === "cc") return Tr.t("En el centro");
        return ({ tl: Tr.t("Arriba, a la izquierda"), tc: Tr.t("Arriba, en el centro"), tr: Tr.t("Arriba, a la derecha"), cl: Tr.t("En medio, a la izquierda"), cr: Tr.t("En medio, a la derecha"), bl: Tr.t("Abajo, a la izquierda"), bc: Tr.t("Abajo, en el centro"), br: Tr.t("Abajo, a la derecha") })[v] ?? "";
    }
    implicitWidth: 250; implicitHeight: 156
    radius: Mat.on ? 16 : 20
    color: Mat.on ? Col.top : Col.low
    Dent {}
    border.width: Mat.on ? 0 : 2; border.color: Col.thin
    Grid {
        anchors.fill: parent; anchors.margins: 8
        columns: 3; spacing: s.gap
        Repeater {
            model: [].concat(...s.rows.map(y => ["l", "c", "r"].map(x => y + x)))
            Rectangle {
                id: c
                required property string modelData
                readonly property bool on: s.value === modelData
                width: (s.width - 16 - 2 * s.gap) / 3; height: (s.height - 16 - (Mat.on ? 3 : 0) - s.gap * (s.rows.length - 1)) / s.rows.length
                radius: Mat.on ? 10 : on ? 20 : 12
                Relief {}
                color: on ? Col.p : Mat.on ? Col.sc : Col.high
                Behavior on radius { AFast {} }
                Behavior on color { ATint {} }
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: s.name(modelData)
                Accessible.checked: on
                Keys.onReturnPressed: s.pick(modelData)
                Keys.onSpacePressed: s.pick(modelData)
                Rectangle { anchors.fill: parent; radius: parent.radius; color: c.on ? Col.inkP : Col.on; opacity: ca.containsMouse ? 0.08 : 0 }
                Rectangle { anchors.fill: parent; radius: parent.radius; color: "transparent"; border.width: 3; border.color: Col.t; visible: c.activeFocus }
                Rectangle { anchors.centerIn: parent; width: c.on ? 36 : 26; height: 12; radius: 6; color: c.on ? Col.inkP : Col.line; Behavior on width { AFast {} } }
                MouseArea { id: ca; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: s.pick(c.modelData) }
            }
        }
    }
}
