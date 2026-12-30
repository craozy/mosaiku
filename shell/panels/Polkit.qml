import QtQuick
import Quickshell
import Quickshell.Services.Polkit
import qs.core
import qs.ui
import qs.services

// agente de contraseñas: cuando un programa pide permiso de administrador. Cerrar el diálogo es negarlo
Scope {
    id: pk
    // Quickshell 0.3.2 olvida la petición en curso si llega otra: se guardan aquí y se atiende primero la última
    property var stack: []
    readonly property var flow: stack[stack.length - 1] ?? null
    property bool ok: false

    PolkitAgent { id: agent; onAuthenticationRequestStarted: { pk.ok = false; bye.stop(); pk.stack = [...pk.stack, agent.flow]; Ui.show("polkit", Hypr.screen); } }
    Connections {
        target: pk.flow
        function onAuthenticationSucceeded() { pk.end(true); }
        function onAuthenticationRequestCancelled() { pk.end(false); }
    }
    function end(good) {
        ok = good && stack.length === 1;
        stack = stack.slice(0, -1);
        if (ok) bye.restart();
        else if (!flow && Ui.open === "polkit") Ui.close();
    }
    Timer { id: bye; interval: 500; onTriggered: if (Ui.open === "polkit") Ui.close() }
    Connections {
        target: Ui
        function onOpenChanged() {
            if (Ui.open === "polkit" || !pk.stack.length) return;
            const all = pk.stack.reverse();
            pk.stack = [];
            for (const f of all) f.cancelAuthenticationRequest();
        }
    }

    Layer {
        name: "polkit"
        dim: true
        pad: 24
        content: Component {
            Item {
                implicitWidth: 372
                implicitHeight: c.implicitHeight
                Column {
                    id: c
                    readonly property var flow: pk.flow
                    readonly property bool asks: flow?.isResponseRequired ?? false
                    property string msg
                    property string act
                    property bool bad: false
                    width: parent.width
                    spacing: 14
                    // lo que se lee se queda mientras el diálogo se va
                    onFlowChanged: { field.text = ""; bad = false; if (flow) { msg = flow.message; act = flow.actionId; } field.grab(); }
                    onAsksChanged: if (asks) field.grab()
                    Component.onDestruction: field.text = ""
                    Connections { target: c.flow; function onAuthenticationFailed() { field.text = ""; c.bad = true; shake.restart(); } }
                    function send() {
                        if (!asks || !field.text && !flow.responseVisible) return;
                        const t = field.text;
                        field.text = "";
                        bad = false;
                        flow.submit(t);
                    }

                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 96; height: 96
                        MShape {
                            anchors.fill: parent
                            shape: pk.ok ? "c12" : "sun"
                            color: pk.ok ? Col.p : c.bad ? Col.ec : Col.pc
                            thick: 5
                            Behavior on color { ATint {} }
                            NumberAnimation on turn { running: !c.asks && !pk.ok && !Mo.off; from: 0; to: 360; duration: 4600; loops: Animation.Infinite }
                        }
                        Ic { anchors.centerIn: parent; name: pk.ok ? "check" : "lock"; size: 40; color: pk.ok ? Col.inkP : c.bad ? Col.inkEc : Col.inkPc }
                    }
                    Tx { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Tr.t("Hace falta tu contraseña"); size: 22; w: 700 }
                    Tx { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: c.msg; color: Col.soft; wrapMode: Text.WordWrap; maximumLineCount: 5 }
                    Row {
                        readonly property var who: Array.from(c.flow?.identities ?? []).filter(i => !i.isGroup)
                        visible: who.length > 1
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 6
                        Repeater { model: parent.who; Chip { required property var modelData; text: modelData.displayName || modelData.string; icon: "person"; on: c.flow?.selectedIdentity === modelData; onClicked: { field.text = ""; c.flow.selectedIdentity = modelData; } } }
                    }
                    Field {
                        id: field
                        width: parent.width
                        icon: "key"
                        secret: !(c.flow?.responseVisible ?? false)
                        hint: { const t = (c.flow?.inputPrompt ?? "").replace(/:\s*$/, ""); return !t || /passw|contrase/i.test(t) ? Tr.t("Contraseña") : t; }
                        onAccepted: c.send()
                        transform: Translate { id: off }
                        SequentialAnimation {
                            id: shake
                            loops: Mo.off ? 0 : 2
                            NumberAnimation { target: off; property: "x"; to: -9; duration: 55 }
                            NumberAnimation { target: off; property: "x"; to: 9; duration: 90 }
                            NumberAnimation { target: off; property: "x"; to: 0; duration: 55 }
                        }
                    }
                    Tx {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        readonly property string more: c.flow?.supplementaryMessage ?? ""
                        text: c.bad ? Tr.t("No es correcta. Prueba otra vez") : more || c.act
                        size: 13; wrapMode: Text.Wrap; maximumLineCount: 3
                        color: c.bad || more && c.flow?.supplementaryIsError ? Col.e : Col.soft
                    }
                    Seg { width: parent.width; fill: true; value: "ok"; options: [{ v: "no", t: Tr.t("Cancelar") }, { v: "ok", t: Tr.t("Autorizar") }]; onPick: v => v === "no" ? Ui.close() : c.send() }
                }
            }
        }
    }
}
