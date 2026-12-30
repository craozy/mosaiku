import QtQuick
import qs.core
import qs.ui
import qs.services

// un paquete dentro del lanzador: su ficha y, al instalarlo, lo que va diciendo y el campo de la contraseña
FocusScope {
    id: v
    signal closed_()                       // vuelta a la lista
    readonly property var p: Pkgs.pick
    readonly property bool info: Pkgs.view === "info"
    readonly property bool aur: (info ? p?.src : Pkgs.from) === "aur"
    readonly property string ph: Pkgs.phase
    readonly property bool asks: ph === "ask"
    function back() { Pkgs.home(); v.closed_(); }
    function grab() { if (info) go.forceActiveFocus(); else if (asks) pw.grab(); else v.forceActiveFocus(); }
    onVisibleChanged: if (visible) Qt.callLater(grab); else pw.text = ""
    onInfoChanged: if (visible) Qt.callLater(grab)
    onAsksChanged: { pw.text = ""; if (visible) Qt.callLater(grab); }
    Component.onDestruction: pw.text = ""
    Keys.onEscapePressed: e => { if (info) back(); else e.accepted = false; }

    // ---- ficha
    Item {
        anchors.fill: parent
        visible: v.info
        Column {
            id: top_
            width: parent.width
            spacing: 14
            Item {
                width: parent.width; height: 44
                IcBtn { id: bk; size: 44; tonal: true; icon: "arrow_back"; tip: Tr.t("Volver"); onClicked: v.back() }
                Tx { anchors { left: bk.right; leftMargin: 12; right: tg.left; rightMargin: 12; verticalCenter: parent.verticalCenter } text: v.p?.name ?? ""; size: 24; w: 700 }
                PkgTag { id: tg; anchors { right: parent.right; verticalCenter: parent.verticalCenter } src: v.p?.src ?? ""; got: v.p?.got ?? false }
            }
            Tx { visible: !Pkgs.showCode; width: parent.width; text: v.p?.desc ?? ""; size: 16; color: Col.soft; wrapMode: Text.WordWrap; maximumLineCount: 3 }
            Row {
                visible: !Pkgs.showCode
                width: parent.width
                spacing: 3
                Repeater {
                    model: !v.p ? [] : v.aur ? [[Tr.t("Versión"), v.p.ver], [Tr.t("Votos"), String(v.p.votes)], [Tr.t("Lo mantiene"), v.p.who || Tr.t("Nadie")]] : [[Tr.t("Versión"), v.p.ver], [Tr.t("Repositorio"), v.p.src], [Tr.t("Descarga"), Pkgs.weight || "…"]]
                    Rectangle {
                        required property var modelData
                        width: (parent.width - 6) / 3; height: 62; radius: Mat.on ? 14 : 12
                        color: Col.high
                        Dent {}
                        Column {
                            anchors { left: parent.left; right: parent.right; margins: 16; verticalCenter: parent.verticalCenter }
                            spacing: 1
                            Tx { width: parent.width; text: modelData[0]; size: 13; color: Col.soft }
                            Tx { width: parent.width; text: modelData[1]; size: 16; w: 600 }
                        }
                    }
                }
            }
            Rectangle {
                visible: v.aur
                width: parent.width; height: 72; radius: Mat.on ? 16 : 20
                color: Mat.on ? Col.high : Col.tc
                Dent {}
                Ic { id: g; x: 16; anchors.verticalCenter: parent.verticalCenter; name: v.p?.old ? "history" : "groups"; size: 26; color: Mat.on ? Col.on : Col.inkTc }
                Tx {
                    anchors { left: g.right; leftMargin: 14; right: see.left; rightMargin: 14; verticalCenter: parent.verticalCenter }
                    text: v.p?.old ? Tr.t("Está marcado como desactualizado. Lo mantiene la comunidad: mira qué hace antes de instalarlo.") : Tr.t("Lo mantiene la comunidad, no Arch. Mira qué hace antes de instalarlo.")
                    size: 14; color: Mat.on ? Col.on : Col.inkTc; wrapMode: Text.WordWrap; maximumLineCount: 3
                }
                Btn { id: see; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } implicitHeight: 44; size: 14; text: Pkgs.showCode ? Tr.t("Ocultar") : Tr.t("Ver PKGBUILD"); onClicked: Pkgs.toggleCode() }
            }
        }
        Out { visible: Pkgs.showCode; anchors { left: parent.left; right: parent.right; top: top_.bottom; topMargin: 14; bottom: acts.top; bottomMargin: 14 } Flickable { anchors { fill: parent; margins: 14 } clip: true; contentHeight: cd.height; contentWidth: width; boundsBehavior: Flickable.StopAtBounds; Mono { id: cd; width: parent.width; text: Pkgs.code || "…" } } }
        Row {
            id: acts
            anchors { right: parent.right; bottom: parent.bottom }
            spacing: 8
            Btn { implicitHeight: 48; kind: "text"; text: Tr.t("Volver"); onClicked: v.back() }
            Btn { id: go; implicitHeight: 48; pad: 24; kind: "filled"; icon: Pkgs.busy ? "" : "download"; text: Pkgs.busy ? Tr.t("Ver la instalación en curso") : v.p?.got ? Tr.t("Reinstalar") : Tr.t("Instalar"); onClicked: Pkgs.install(v.p) }
        }
    }

    // ---- instalando
    Item {
        anchors.fill: parent
        visible: !v.info
        readonly property var st: ({
            ask: ["lock", Tr.t("Instalar %1", Pkgs.name), Tr.t("Falta tu permiso para continuar"), Col.sc, Col.inkSc],
            work: ["downloading", Tr.t("Instalando %1", Pkgs.name), Pkgs.stopping ? Tr.t("Cancelando…") : v.aur ? Tr.t("Desde AUR") : Tr.t("Desde los repositorios oficiales"), Col.pc, Col.inkPc],
            done: ["check", Tr.t("%1 está listo", Pkgs.name), Pkgs.app ? Tr.t("Ya aparece en Apps") : Tr.t("Se usa desde la terminal o lo usan otros programas"), Col.p, Col.inkP],
            fail: ["error", Tr.t("No se pudo instalar"), Pkgs.why, Col.ec, Col.inkEc]
        })[v.ph] ?? ["downloading", Pkgs.name, "", Col.pc, Col.inkPc]
        id: r
        Item {
            id: hd
            width: parent.width; height: 48
            Rectangle { id: bl; width: 48; height: 48; radius: Mat.on ? 14 : v.ph === "ask" || v.ph === "done" ? 24 : 16; color: r.st[3]; Relief {} Behavior on radius { AFast {} } Behavior on color { ATint {} } Ic { anchors.centerIn: parent; name: r.st[0]; size: 26; color: r.st[4] } }
            Column {
                anchors { left: bl.right; leftMargin: 14; right: parent.right; verticalCenter: parent.verticalCenter }
                Tx { width: parent.width; text: r.st[1]; size: 20; w: 700 }
                Tx { width: parent.width; text: r.st[2]; size: 14; color: Col.soft }
            }
        }
        Row {
            id: bars
            anchors { left: parent.left; right: parent.right; top: hd.bottom; topMargin: 14 }
            spacing: 4
            Repeater {
                model: [Tr.t("Descargar"), v.aur ? Tr.t("Compilar") : Tr.t("Comprobar"), Tr.t("Instalar")]
                Column {
                    id: bar
                    required property string modelData
                    required property int index
                    readonly property real f: v.ph === "done" ? 1 : index < Pkgs.stage ? 1 : index > Pkgs.stage ? 0 : Pkgs.part
                    readonly property bool now: v.ph === "work" && index === Pkgs.stage && f < 1
                    width: (parent.width - 8) / 3
                    spacing: 6
                    Rectangle {
                        width: parent.width; height: Mat.on ? 14 : 8; radius: height / 2
                        color: Col.top
                        clip: true
                        Dent { lip: false }
                        Rectangle { width: parent.width * bar.f; height: parent.height; radius: height / 2; color: v.ph === "fail" ? Col.e : Col.p; Behavior on width { AMed {} } }
                        // no se sabe cuánto falta: un tramo que va y viene
                        Rectangle { visible: bar.now && bar.f === 0; width: parent.width * 0.35; height: parent.height; radius: height / 2; color: Col.p; SequentialAnimation on x { running: bar.now && bar.f === 0 && v.visible && !Mo.off; loops: Animation.Infinite; NumberAnimation { from: 0; to: bar.width * 0.65; duration: 900; easing.type: Easing.InOutSine } NumberAnimation { from: bar.width * 0.65; to: 0; duration: 900; easing.type: Easing.InOutSine } } }
                    }
                    Tx { text: bar.modelData; size: 13; w: 600; color: bar.f > 0 || bar.now ? Col.on : Col.soft }
                }
            }
        }
        Out {
            anchors { left: parent.left; right: parent.right; top: bars.bottom; topMargin: 14; bottom: foot.top; bottomMargin: 14 }
            ListView {
                id: log
                anchors { fill: parent; margins: 14 }
                clip: true
                model: Pkgs.lines
                verticalLayoutDirection: ListView.TopToBottom
                boundsBehavior: Flickable.StopAtBounds
                property bool stick: true       // sigue el final mientras nadie suba a leer
                onMovementEnded: stick = atYEnd
                onCountChanged: { if (count < 2) stick = true; if (stick) Qt.callLater(positionViewAtEnd); }
                onHeightChanged: if (stick) Qt.callLater(positionViewAtEnd)
                footer: Item {
                    width: log.width; height: Pkgs.live !== "" ? 24 : 0
                    onHeightChanged: if (log.stick) Qt.callLater(log.positionViewAtEnd)
                    Mono { width: parent.width; visible: Pkgs.live !== ""; text: Pkgs.live; color: Col.pi; wrapMode: Text.NoWrap; elide: Text.ElideRight }
                }
                WheelHandler { onWheel: e => { log.contentY = Math.max(log.originY, Math.min(log.originY + Math.max(0, log.contentHeight - log.height), log.contentY - e.angleDelta.y / 2)); log.stick = log.atYEnd; } }
                delegate: Mono {
                    required property string t
                    width: ListView.view.width
                    text: t
                    color: /^error|^==> ERROR|^sudo:/i.test(t) ? Col.e : /^(::|==>)/.test(t) ? Col.on : Col.soft
                }
            }
        }
        Item {
            id: foot
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: v.asks ? 84 : 48
            Field {
                id: pw
                visible: v.asks
                width: parent.width; height: 60
                icon: "key"
                secret: true
                enabled: Pkgs.shut === 0
                hint: Tr.t("Tu contraseña para instalar")
                border.color: Pkgs.bad || Pkgs.shut ? Col.e : Col.p
                border.width: 2
                onAccepted: { const t = text; text = ""; Pkgs.send(t); }
                Btn { implicitHeight: 44; kind: "filled"; text: Tr.t("Continuar"); enabled: pw.text !== "" && Pkgs.shut === 0; onClicked: { const t = pw.text; pw.text = ""; Pkgs.send(t); } }
            }
            Tx {
                visible: v.asks
                x: 20; y: 66
                width: parent.width - 40 - st2.width
                size: 13
                color: Pkgs.bad || Pkgs.shut ? Col.e : Col.soft
                text: Pkgs.shut ? Tr.t("Tu cuenta está bloqueada por varios intentos fallidos. Espera %1", Math.floor(Pkgs.shut / 60) + ":" + String(Pkgs.shut % 60).padStart(2, "0"))
                    : Pkgs.bad ? Tr.t("No es correcta.") + (Pkgs.left === 1 ? " " + Tr.t("Queda 1 intento antes de que se bloquee tu cuenta") : Pkgs.left ? " " + Tr.t("Quedan %1 intentos", Pkgs.left) : "")
                    : Tr.t("Se usa solo para esto y no se guarda")
            }
            Tx { id: st2; visible: v.asks; anchors { right: parent.right; rightMargin: 20 } y: 66; size: 13; w: 600; color: Col.pi; text: Tr.t("Cancelar"); Accessible.role: Accessible.Button; Accessible.name: text; MouseArea { anchors { fill: parent; margins: -8 } cursorShape: Qt.PointingHandCursor; onClicked: Pkgs.stop() } }
            Tx { visible: !v.asks; anchors { left: parent.left; right: bs.left; rightMargin: 12; verticalCenter: parent.verticalCenter } size: 14; color: Col.soft; wrapMode: Text.WordWrap; maximumLineCount: 2; text: v.ph === "work" ? (Pkgs.canStop ? Tr.t("Puedes cerrar el lanzador: te avisará al acabar") : Tr.t("Ya se está instalando: es mejor no cortarlo")) : v.ph === "fail" && Pkgs.safe ? Tr.t("Tu equipo no ha cambiado") : "" }
            Row {
                id: bs
                visible: !v.asks
                anchors.right: parent.right
                spacing: 8
                Btn { visible: v.ph === "work"; implicitHeight: 48; text: Tr.t("Cancelar"); enabled: Pkgs.canStop && !Pkgs.stopping; onClicked: Pkgs.stop() }
                Btn { visible: v.ph === "fail"; implicitHeight: 48; kind: "text"; text: Tr.t("Copiar salida"); onClicked: Pkgs.copy() }
                Btn { visible: v.ph === "done" || v.ph === "fail"; implicitHeight: 48; kind: v.ph === "done" && !Pkgs.app ? "filled" : "text"; text: v.ph === "done" ? Tr.t("Instalar otro") : Tr.t("Volver"); onClicked: v.back() }
                Btn { visible: v.ph === "fail"; implicitHeight: 48; pad: 22; kind: "filled"; text: Tr.t("Reintentar"); onClicked: Pkgs.install({ name: Pkgs.name, src: Pkgs.from }) }
                Btn { visible: v.ph === "done" && Pkgs.app !== ""; implicitHeight: 48; pad: 22; kind: "filled"; text: Tr.t("Abrir"); onClicked: { const a = Pkgs.app; Pkgs.home(); Ui.close(); Env.launch(a); } }
            }
        }
    }
    component Out: Rectangle { radius: Mat.on ? 16 : 20; color: Mat.on ? Col.high : Qt.darker(Col.bg, Col.light ? 1.04 : 1.3); Dent {} }
    component Mono: Text { font.family: "monospace"; font.pixelSize: 13; lineHeight: 1.35; color: Col.soft; wrapMode: Text.WrapAnywhere; textFormat: Text.PlainText }
}
