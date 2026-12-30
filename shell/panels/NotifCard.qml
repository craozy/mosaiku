import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.ui
import qs.services

// una notificación. Arrastrada a un lado se va: pasado un tercio del ancho o de un tirón; si no llega, vuelve.
// La tarjeta solo se mueve; quien la pone decide en flown() si la borra o la esconde
Item {
    id: c
    required property var e             // la entrada de Notifs
    property bool pop: false            // emergente
    property bool first: true
    property bool last: true
    property real life: -1              // lo que le queda, de 1 a 0; -1 = se queda
    property int exit: 1                // hacia dónde sale con la X
    property bool away: false           // ya va de salida
    property bool writing: false
    property bool open: false           // texto entero
    readonly property bool hot: over.hovered || drag.active || writing
    readonly property bool useful: e.main || Apps.windows(e.entry || e.app).length > 0
    signal flown()
    implicitWidth: 380
    implicitHeight: main.implicitHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Notification
    Accessible.name: e.app + ". " + e.title + ". " + e.body
    Keys.onReturnPressed: press()
    Keys.onSpacePressed: press()
    Keys.onDeletePressed: fly(exit)
    Keys.onPressed: k => { if (k.key === Qt.Key_Backspace) { fly(exit); k.accepted = true; } }

    function press() { if (useful) Notifs.use(e.id); else open = !open; }
    function fly(dir) {
        if (away) return;
        away = true;
        back.stop();
        out.to = dir * (width * 1.15 + 20);
        out.start();
    }
    function write() { writing = true; answer.grab(); }

    HoverHandler { id: over }
    DragHandler {
        id: drag
        property real since: 0
        target: null
        enabled: !c.away && !c.writing
        xAxis.enabled: true; yAxis.enabled: false
        dragThreshold: 6
        cursorShape: Qt.ClosedHandCursor
        grabPermissions: PointerHandler.CanTakeOverFromAnything
        onActiveTranslationChanged: if (active) main.x = activeTranslation.x
        onActiveChanged: {
            if (active) { back.stop(); since = Date.now(); return; }
            const d = main.x, v = Math.abs(d) / Math.max(1, Date.now() - since);
            if (Math.abs(d) > c.width * 0.32 || v > 0.7 && Math.abs(d) > 30) c.fly(Math.sign(d)); else back.start();
        }
    }
    AFast { id: back; target: main; property: "x"; to: 0 }
    NumberAnimation { id: out; target: main; property: "x"; duration: Mo.off ? 0 : 190; easing.type: Easing.InQuad; onFinished: c.flown() }

    component Ring3: Rectangle { anchors.fill: parent; color: "transparent"; border.width: 3; border.color: Col.t }
    component Act: Rectangle {
        id: a
        property string text
        property bool strong: false
        property bool head: false
        property bool tail: false
        signal clicked()
        readonly property color ink: strong ? Col.inkP : c.pop || Mat.on ? Col.on : Col.inkSc
        height: c.pop ? 40 : 36
        implicitWidth: at.implicitWidth + 32
        topLeftRadius: Mat.raw ? height / 2 : Mat.on ? 12 : strong || head ? height / 2 : 8; bottomLeftRadius: topLeftRadius
        topRightRadius: Mat.raw ? height / 2 : Mat.on ? 12 : strong || tail ? height / 2 : 8; bottomRightRadius: topRightRadius
        color: strong ? Col.p : Mat.on ? Col.sc : c.pop ? Col.high : Col.sc
        transform: Translate { x: Mat.raw ? y : 0; y: Mat.on && aa.pressed ? Mat.key : 0 }
        Relief { down: aa.pressed }
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: text
        Keys.onReturnPressed: a.clicked()
        Keys.onSpacePressed: a.clicked()
        Rectangle { anchors.fill: parent; topLeftRadius: a.topLeftRadius; bottomLeftRadius: topLeftRadius; topRightRadius: a.topRightRadius; bottomRightRadius: topRightRadius; color: a.ink; opacity: aa.pressed ? 0.14 : aa.containsMouse ? 0.08 : 0 }
        Ring3 { radius: a.height / 2; visible: a.activeFocus }
        Tx { id: at; anchors.centerIn: parent; width: Math.min(implicitWidth, a.width - 20); text: a.text; w: 600; size: c.pop ? 15 : 14; color: a.ink }
        MouseArea { id: aa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: a.clicked() }
    }

    Item {
        id: main
        width: c.width
        height: implicitHeight
        implicitHeight: col.implicitHeight + 28 + (c.life >= 0 ? 4 : 0)
        opacity: Math.max(0.35, 1 - Math.abs(x) / width)
        readonly property bool loose: Math.abs(x) > 1
        readonly property real big: Mat.on ? (c.pop ? Mat.raw ? 26 : 22 : 18) : c.pop || loose ? 28 : 20

        RectangularShadow { visible: c.pop; anchors.fill: card; radius: card.radius; blur: 26; offset.y: Mat.on ? 14 : 6; color: Mat.on ? Mat.cast : Qt.rgba(0, 0, 0, 0.36) }
        Rectangle {
            id: card
            anchors.fill: parent
            radius: 28
            color: Mat.on ? (c.pop ? Mat.paint(c.e.app, Col.mid) : Col.sc) : c.pop ? Col.top : Col.high
            Relief { h: c.pop ? Mat.pod : Mat.key }
            Rectangle { visible: Mat.on && c.pop && c.e.urgent; anchors.fill: parent; anchors.margins: Mat.raw ? 2.5 : 0; radius: main.big - anchors.margins; color: "transparent"; border.width: Mat.raw ? 4 : 3; border.color: Mat.red }
            topLeftRadius: c.pop || c.first || main.loose || Mat.on ? main.big : 6; topRightRadius: topLeftRadius
            bottomLeftRadius: c.pop || c.last || main.loose || Mat.on ? main.big : 6; bottomRightRadius: bottomLeftRadius
            border.width: c.pop && !Mat.on ? 2 : 0
            border.color: c.e.urgent ? Col.e : Col.thin
            Behavior on topLeftRadius { AFast {} }
            Behavior on bottomLeftRadius { AFast {} }
            Rectangle { anchors.fill: parent; topLeftRadius: card.topLeftRadius; topRightRadius: card.topRightRadius; bottomLeftRadius: card.bottomLeftRadius; bottomRightRadius: card.bottomRightRadius; color: Col.on; opacity: under.containsMouse && !drag.active ? 0.05 : 0; Behavior on opacity { AFade {} } }
            Ring3 { radius: main.big; visible: c.activeFocus }
        }
        MouseArea { id: under; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.OpenHandCursor; onClicked: c.press() }

        // la imagen de la notificación o el icono de la app; sin ninguno, un símbolo
        Item {
            id: face
            x: 16; y: 14; width: 44; height: 44
            readonly property string shape: Sh.order[Array.from(c.e.app).reduce((s, l) => s + l.charCodeAt(0), 0) % Sh.order.length]
            // un archivo suelto es una foto; un nombre o un archivo de los temas, un icono
            readonly property var given: [c.e.image, c.e.icon].map(i => decodeURI(i).replace(/^image:\/\/icon\/([^?]+).*$/, "$1").replace(/^file:\/\//, "")).filter(i => i)
            readonly property string photo: { const f = given.find(i => i.startsWith("image:") || i.startsWith("/") && !/\/(icons|pixmaps)\//.test(i)); return !f ? "" : f.startsWith("/") ? "file://" + encodeURI(f) : f; }
            readonly property string mark: given.find(i => !i.startsWith("image:") && !(photo && i.startsWith("/"))) ?? ""
            readonly property string logo: mark.startsWith("/") ? "file://" + encodeURI(mark) : mark && !mark.endsWith("-symbolic") && Quickshell.iconPath(mark, true) || Apps.iconFor(c.e.entry || c.e.app)
            readonly property string sign: /alarm|clock/.test(mark) ? "alarm" : /batt/.test(mark) ? "battery_alert" : /mail/.test(mark) ? "mail" : /network|wifi/.test(mark) ? "wifi" : c.e.urgent ? "priority_high" : "notifications"
            ShapeImage { anchors.fill: parent; source: face.photo; shape: face.shape; visible: has }
            MShape { anchors.fill: parent; shape: face.shape; color: c.e.urgent ? Col.ec : Col.tc; visible: photo.status !== Image.Ready; thick: 3 }
            Image { id: logo; anchors.centerIn: parent; width: 26; height: 26; source: face.logo; sourceSize: Qt.size(52, 52); asynchronous: true; visible: photo.status !== Image.Ready && status === Image.Ready }
            Ic { anchors.centerIn: parent; size: 24; name: face.sign; color: c.e.urgent ? Col.inkEc : Col.inkTc; visible: photo.status !== Image.Ready && logo.status !== Image.Ready }
        }
        IcBtn { id: cross; x: parent.width - width - 8; y: 10; size: 36; glyph: 20; icon: "close"; tip: Tr.t("Cerrar el aviso de %1", c.e.app); onClicked: c.fly(c.exit) }
        IcBtn { visible: words.truncated || c.open && words.lineCount > words.few; x: cross.x; y: 48; size: 36; glyph: 20; icon: c.open ? "expand_less" : "expand_more"; tip: c.open ? Tr.t("Ver menos") : Tr.t("Ver más"); onClicked: c.open = !c.open }

        Column {
            id: col
            x: 74; y: 14
            width: parent.width - x - 16
            spacing: 2
            Tx { width: parent.width - 34; size: 13; color: Col.soft; text: c.e.app + " · " + Notifs.ago(c.e.time, Agenda.now) }
            Tx { width: parent.width - 34; visible: text !== ""; w: 700; text: c.e.title; wrapMode: Text.Wrap; maximumLineCount: 2 }
            Tx {
                id: words
                readonly property int few: c.pop ? 3 : 4
                width: parent.width - 34
                visible: text !== ""
                text: c.e.body
                wrapMode: Text.Wrap
                maximumLineCount: c.open ? 40 : few
            }
            Item { visible: wide.visible; width: 1; height: 4 }
            // una imagen apaisada (una captura, una foto) se enseña también entera
            ClippingRectangle {
                id: wide
                visible: photo.status === Image.Ready && photo.ratio > 1.2 && photo.implicitWidth >= 300
                width: parent.width
                height: Math.min(150, width / photo.ratio)
                radius: 16
                color: "transparent"
                Image {
                    id: photo
                    readonly property real ratio: implicitHeight > 0 ? implicitWidth / implicitHeight : 1
                    anchors.fill: parent
                    source: face.photo
                    sourceSize.width: 760
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
            }
            Item { visible: acts.visible || c.writing; width: 1; height: 6 }
            // en fila si caben enteras; si no, una debajo de otra
            Grid {
                id: acts
                readonly property var list: [...(c.e.reply ? [{ id: "", text: Tr.t("Responder") }] : []), ...c.e.acts]
                property real need: 0
                readonly property bool stack: need > width
                readonly property real extra: c.pop && !stack ? (width - need) / list.length : 0
                function measure() { let n = gap * (rep.count - 1); for (let i = 0; i < rep.count; i++) n += rep.itemAt(i)?.implicitWidth ?? 0; need = n; }
                visible: list.length > 0 && !c.writing
                x: c.pop ? 16 - col.x : 0
                width: c.pop ? main.width - 32 : parent.width
                columns: stack ? 1 : 4
                spacing: gap
                readonly property int gap: Mat.on ? 8 : 3
                Repeater {
                    id: rep
                    model: acts.list
                    onItemAdded: acts.measure()
                    onItemRemoved: acts.measure()
                    Act {
                        required property var modelData
                        required property int index
                        text: modelData.text
                        width: acts.stack ? acts.width : implicitWidth + acts.extra
                        strong: index === 0; head: acts.stack || index === 0; tail: acts.stack || index === acts.list.length - 1
                        onClicked: if (modelData.id === "") c.write(); else Notifs.act(c.e.id, modelData.id)
                    }
                }
            }
            // el campo y el botón de enviar, uno al lado del otro y de la misma altura
            Item {
                visible: c.writing
                x: acts.x
                width: acts.width; height: 44
            Field {
                id: answer
                width: parent.width - send.width - 8
                implicitHeight: 44
                hint: c.e.hint || Tr.t("Escribe una respuesta")
                color: c.pop || Mat.on ? Col.high : Col.top
                onAccepted: Notifs.reply(c.e.id, answer.text.trim())
                Keys.onEscapePressed: { c.writing = false; answer.text = ""; }
            }
                IcBtn { id: send; anchors.right: parent.right; size: 44; width: 56; on: true; enabled: answer.text.trim() !== ""; icon: "send"; tip: Tr.t("Enviar"); onClicked: answer.accepted() }
            }
        }
        // lo que falta para que se vaya
        Rectangle { visible: c.life >= 0; x: 28; anchors.bottom: parent.bottom; anchors.bottomMargin: 7; height: 3; radius: 1.5; width: (parent.width - 56) * Math.max(0, c.life); color: Col.p }
    }
}
