pragma Singleton
import QtQuick
import Quickshell
import qs.core

// el aviso de volumen y brillo
Singleton {
    id: o
    property string kind: ""            // vol | mic | bright
    property string screen: ""
    property real value: 0
    function show(k, s, v) { if (Ui.open === "panel") return; kind = k; screen = s || Hypr.screen; if (v !== undefined) value = v; hide.restart(); }
    Timer { id: hide; interval: 1800; onTriggered: o.kind = "" }
}
