import QtQuick
import qs.core

// indicador de carga: una figura que va cambiando
MShape {
    id: l
    property int at: 0
    implicitWidth: 40; implicitHeight: 40
    color: Col.p
    shape: Sh.order[at % Sh.order.length]
    Timer { interval: 650; repeat: true; running: l.visible && !Mo.off; onTriggered: l.at++ }
    NumberAnimation on turn { running: l.visible && !Mo.off; from: 0; to: 360; duration: 4600; loops: Animation.Infinite }
}
