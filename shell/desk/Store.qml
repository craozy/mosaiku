pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// lo que se escribe o dibuja en los widgets: clave del widget -> contenido
Singleton {
    id: st
    property var d: ({})
    function put(k, v) { d = Object.assign({}, d, { [k]: v }); save.restart(); }
    Timer { id: save; interval: 500; onTriggered: file.setText(JSON.stringify(st.d)) }
    FileView { id: file; path: Env.state + "/desk.json"; blockLoading: true; printErrors: false; atomicWrites: true }
    Component.onCompleted: { try { const j = JSON.parse(file.text()); if (j && typeof j === "object" && !Array.isArray(j)) d = j; } catch (e) {} }
    Component.onDestruction: if (save.running) file.setText(JSON.stringify(d))
}
