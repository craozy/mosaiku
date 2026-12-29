import QtQuick
import qs.core
import qs.services
import qs.ui

// aplicaciones web: páginas con ventana, icono y sitio en el dock
Page {
    id: pg
    property string sure: ""            // la que se va a quitar
    readonly property var ideas: [["WhatsApp", "web.whatsapp.com"], ["YouTube Music", "music.youtube.com"], ["Gmail", "mail.google.com"], ["Google Calendar", "calendar.google.com"], ["GitHub", "github.com"], ["Notion", "www.notion.so"], ["Figma", "www.figma.com"], ["Spotify", "open.spotify.com"], ["Telegram", "web.telegram.org"], ["Excalidraw", "excalidraw.com"]]
    Component.onCompleted: { WebApps.failed = ""; WebApps.scan(); }
    Connections { target: WebApps; function onMade() { url.text = ""; name.text = ""; } }
    Tx { width: parent.width; text: Tr.t("Convierte una página en una aplicación: con su ventana, su icono en el lanzador y su sitio en el dock. Se abre en tu mismo Zen, con tus sesiones y complementos."); color: Col.soft; wrapMode: Text.WordWrap; maximumLineCount: 3 }
    Note { visible: WebApps.loaded && !WebApps.zen; bad: true; icon: "info"; text: Tr.t("Falta Zen Browser: sin él, las apps web se abren en tu navegador como una página normal") }
    Note { visible: WebApps.loaded && WebApps.zen && !WebApps.ready; icon: "restart_alt"; text: Tr.t("Cierra Zen y vuelve a abrirlo una vez: el que está abierto todavía no sabe abrir apps web") }
    LGroup {
        width: parent.width
        Opt {
            id: a
            title: Tr.t("Dirección")
            sub: Tr.t("La página que quieres abrir")
            Field { id: url; implicitHeight: 44; width: a.roomy ? 340 : a.inner; icon: "language"; hint: Tr.t("ejemplo.com"); input.enabled: !WebApps.making; onAccepted: go.act() }
        }
        Opt {
            id: n
            title: Tr.t("Nombre")
            sub: Tr.t("Vacío, el que diga la página")
            Field { id: name; implicitHeight: 44; width: n.roomy ? 220 : n.inner - 120; hint: Tr.t("Automático"); input.maximumLength: 40; input.enabled: !WebApps.making; onAccepted: go.act() }
            Btn { id: go; anchors.verticalCenter: parent.verticalCenter; height: 44; kind: "filled"; text: WebApps.making ? Tr.t("Creando…") : Tr.t("Crear"); enabled: !WebApps.making && WebApps.looks(url.text); function act() { if (enabled) WebApps.add(url.text, name.text); } onClicked: act() }
        }
    }
    Note { visible: WebApps.failed !== ""; bad: true; icon: "error"; text: WebApps.failed }
    Flow {
        width: parent.width
        spacing: 6
        Repeater {
            model: pg.ideas.filter(i => !WebApps.list.some(w => WebApps.host(w.url) === i[1].replace(/^www\./, "")))
            Chip { required property var modelData; icon: "add"; text: modelData[0]; enabled: !WebApps.making; onClicked: WebApps.add(modelData[1], modelData[0]) }
        }
    }
    Head { visible: WebApps.list.length > 0; text: Tr.t("Tus apps web") }
    LGroup {
        width: parent.width
        visible: WebApps.list.length > 0
        Repeater {
            model: WebApps.list
            LItem {
                id: it
                required property var modelData
                property bool edit: false
                title: edit ? "" : modelData.name
                sub: edit ? "" : WebApps.host(modelData.url)
                lead: Component { Item { width: 36; height: 36; Image { anchors.fill: parent; source: "file://" + it.modelData.icon; sourceSize: Qt.size(72, 72); asynchronous: true; mipmap: true } } }
                Field {
                    id: ed
                    visible: it.edit
                    implicitHeight: 40; width: 220
                    input.maximumLength: 40
                    onAccepted: { WebApps.rename(it.modelData.id, text); it.edit = false; }
                    onVisibleChanged: if (visible) { text = it.modelData.name; grab(); }
                }
                Load { visible: WebApps.dressing === it.modelData.id; implicitWidth: 28; implicitHeight: 28; anchors.verticalCenter: parent?.verticalCenter }
                IcBtn { visible: !it.edit && pg.sure !== it.modelData.id && it.modelData.px < 128 && WebApps.dressing !== it.modelData.id; icon: "image_search"; tip: Tr.t("Buscar su icono otra vez"); onClicked: WebApps.dress(it.modelData.id) }
                IcBtn { visible: !it.edit && pg.sure !== it.modelData.id; icon: "edit"; tip: Tr.t("Cambiar el nombre"); onClicked: it.edit = true }
                IcBtn { visible: !it.edit && pg.sure !== it.modelData.id; icon: "delete"; tip: Tr.t("Quitar"); onClicked: pg.sure = it.modelData.id }
                Btn { visible: pg.sure === it.modelData.id; implicitHeight: 40; kind: "text"; text: Tr.t("Cancelar"); onClicked: pg.sure = "" }
                Btn { visible: pg.sure === it.modelData.id; implicitHeight: 40; kind: "danger"; text: Tr.t("Quitar"); onClicked: { pg.sure = ""; WebApps.remove(it.modelData.id); } }
                Btn { visible: !it.edit && pg.sure !== it.modelData.id; implicitHeight: 40; text: Tr.t("Abrir"); onClicked: WebApps.open(it.modelData.id) }
                Btn { visible: it.edit; implicitHeight: 40; kind: "filled"; text: Tr.t("Guardar"); onClicked: ed.accepted() }
            }
        }
    }
}
