import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.services
import qs.ui

// ¿Se ve bien así? En todas las pantallas a la vez. Sin respuesta, vuelve lo de antes; y si esto no llega a verse, lo hace el vigilante de mosaiku
Variants {
    model: Act.trial ? Quickshell.screens : []
    PanelWindow {
        id: w
        required property var modelData
        screen: modelData
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        implicitWidth: 460; implicitHeight: box.height + 60
        WlrLayershell.namespace: "mosaiku-monitors"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: Hypr.screen === modelData.name || Quickshell.screens.length === 1 ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        RectangularShadow { visible: !Mat.raw; anchors.fill: box; radius: 36; blur: 28; offset.y: 6; color: Qt.rgba(0, 0, 0, 0.4) }
        Rectangle {
            id: box
            anchors.centerIn: parent
            width: 420; height: col.height + 48
            radius: Mat.on ? 24 : 36
            color: Mat.paint("confirm", Col.mid)
            Relief { h: Mat.slab }
            property bool in_: false
            Component.onCompleted: in_ = true
            scale: in_ ? 1 : 0.9
            opacity: in_ ? 1 : 0
            Behavior on scale { AMed {} }
            Behavior on opacity { AFade {} }
            Keys.onEscapePressed: Act.answer(false)
            Keys.onLeftPressed: no.forceActiveFocus()
            Keys.onRightPressed: yes.forceActiveFocus()
            Column {
                id: col
                x: 24; y: 24; width: parent.width - 48
                spacing: 12
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 96; height: 96
                    MShape { anchors.fill: parent; shape: Sh.order[Act.left % Sh.order.length]; color: Col.pc }
                    Tx { anchors.centerIn: parent; text: Act.left; size: 34; w: 800; color: Col.inkPc; font.features: ({ "tnum": 1 }) }
                }
                Tx { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Tr.t("¿Se ve bien así?"); size: 26; w: 700; wrapMode: Text.WordWrap }
                Tx { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Tr.t("Si no respondes, las pantallas vuelven a como estaban."); color: Col.soft; wrapMode: Text.WordWrap }
                Row {
                    width: parent.width; spacing: 6; topPadding: 6
                    Btn { id: no; focus: true; width: (parent.width - 6) / 2; implicitHeight: 48; text: Tr.t("Volver"); onClicked: Act.answer(false) }
                    Btn { id: yes; width: (parent.width - 6) / 2; implicitHeight: 48; kind: "filled"; text: Tr.t("Mantener"); onClicked: Act.answer(true) }
                }
            }
        }
    }
}
